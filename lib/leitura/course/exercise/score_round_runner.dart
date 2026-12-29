import 'dart:async';
import 'dart:math' show max;
import 'dart:ui' show Color;

import 'package:flutter/animation.dart' show Curves;
import 'package:score_bridge/score_bridge.dart';

import 'package:zywny_audio/metronome.dart';
import 'package:zywny_audio/score_audio_scheduler.dart';
import 'package:zywny_audio/sound_engine.dart';

import 'package:zywny_midi/midi_input_service.dart';

import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_comum/practice/meters.dart';
import 'package:zywny_comum/practice/practice_colors.dart';
import 'package:zywny_comum/practice/practice_controller.dart';
import 'package:zywny_comum/render/score_renderer.dart';
import 'package:zywny_comum/trail/trail_path.dart';

import 'package:zywny_course_format/course_model.dart';

import '../score/lesson_score.dart';
import '../ui/student_part_colors.dart';
import 'exercise_round.dart';
import 'miss_replay.dart';
import 'pass_check.dart';

/// As opções do Verovio para desenhar [round], além das do layout [layout]. A
/// transposição leva a partitura ao tom da rodada (EX05: o MIDI sai transposto
/// junto); a semente de ids (T18, LP10) faz os ids baterem com os do medidor.
Map<String, Object> roundRenderOptions(
  ScoreRound round,
  Map<String, Object> layout,
) => {
  ...layout,
  'transpose': ?round.transpose,
  if (round.stableIds) 'xmlIdSeed': 1,
};

/// Intervalo de passagem única para [measures] (compassos **escritos**,
/// base 1, inclusivos) em [timeline]: primeira ocorrência de cada um, com
/// os saltos do caminho como vãos (J01/J08). `null` é a partitura toda. Com
/// [untilNextDownbeat] (a prática acumulativa, EX22), o fim é o primeiro
/// ataque do compasso seguinte ao último, e não o fim dele. Com [startAtNotes]
/// (rodada sem acompanhamento), o começo vai para o compasso do primeiro
/// desses ids dentro do primeiro compasso lógico: o que vem antes (a
/// introdução que gruda na anacruse) não soa, e a contagem tem de acabar
/// onde o aluno entra.
({
  ({double startMs, double endMs}) range,
  List<({double startMs, double endMs})> jumps,
})
exerciseRange(
  ScoreTimeline timeline,
  MeasureRange? measures, {
  bool untilNextDownbeat = false,
  Set<String> startAtNotes = const {},
}) {
  if (measures == null) {
    return (
      range: (
        startMs: timeline.measures.first.startMs.toDouble(),
        endMs: timeline.measures.last.endMs.toDouble(),
      ),
      jumps: const [],
    );
  }
  final path = TrailPath.fromTimeline(timeline);
  final count = path.measureCount;
  if (measures.from < 1 || measures.to < measures.from || measures.to > count) {
    throw StateError(
      'compassos ${measures.from}-${measures.to} fora da partitura '
      '(a peça tem $count compassos)',
    );
  }
  final first = measures.from - 1;
  final last = measures.to - 1;
  // O tempo forte do seguinte é o primeiro ataque dele (EX22); na última
  // não há seguinte, e a parte vai até o fim do compasso.
  final endMs = untilNextDownbeat && last + 1 < count
      ? path.logical[last + 1].startMs
      : path.logical[last].endMs;
  var startMs = path.logical[first].startMs;
  if (startAtNotes.isNotEmpty) {
    for (final part in path.logical[first].measures) {
      final info = timeline.measures[part.occurrence];
      if (info.noteIds.any(startAtNotes.contains)) {
        startMs = max(startMs, part.startMs);
        break;
      }
    }
  }
  final range = (startMs: startMs, endMs: endMs);
  final jumps = <({double startMs, double endMs})>[];
  for (final jump in path.jumps) {
    if (jump > first && jump <= last) {
      jumps.add((
        startMs: path.logical[jump - 1].endMs,
        endMs: path.logical[jump].startMs,
      ));
    }
  }
  return (range: range, jumps: jumps);
}

/// O intervalo de passagem única da [round] (EX22: a parte da prática
/// acumulativa acaba no tempo forte do seguinte, quando é o caso).
({
  ({double startMs, double endMs}) range,
  List<({double startMs, double endMs})> jumps,
})
_rangeOf(ScoreTimeline timeline, ScoreRound round) => exerciseRange(
  timeline,
  round.measures,
  untilNextDownbeat: round.untilNextDownbeat,
  // Sem acompanhamento (o treino de ritmo), a rodada começa no compasso em
  // que o aluno toca a primeira nota.
  startAtNotes: round.silentNotes.isEmpty
      ? const {}
      : {for (final run in round.studentRuns) ...run},
);

/// O executor, sem tela, de uma [ScoreRound]: renderiza a partitura, monta o
/// treino de **passagem única** (a mesma que a trilha usa, J04) sobre a
/// partitura inteira e entrega o [RoundResult] quando o aluno termina.
///
/// Não conhece `BuildContext` nem widgets: recebe o teclado, o som e o
/// renderizador por parâmetro. A tela do exercício (I09) desenha o
/// [document] com o [controller] e escuta o [practice]; este arquivo só
/// conduz a rodada.
///
/// Ciclo de vida: [load] (renderiza e monta tudo) → [start] (devolve o
/// resultado, ou `null` se [cancel]ou) → [dispose].
/// Tempo real: quanto dura o destaque de cada nota na pauta, do instante em
/// que acende até apagar (em fade). Vale para a marca do player (azul, "a
/// nota é agora") e para a nota tocada (verde, ou âmbar fora do tempo): a
/// resposta visual é a mesma em toda nota, tocando no tempo exato ou não.
const kRoundHighlightFade = Duration(seconds: 1);

/// Põe [player] para acompanhar a rodada de [runner] a partir de [startMs],
/// pelo relógio do áudio. É o que a `ExerciseScreen` faz no play (e o teste
/// do destaque, `test/highlight_timing_test.dart`, usa o mesmo caminho).
///
/// No tempo real a marca do player some em [kRoundHighlightFade]. Com
/// contagem inicial, nada fica aceso até o primeiro tempo: o player vai para
/// [startMs] já, e só toca quando a contagem acaba, conferida a cada 16 ms.
/// O play depois da contagem **não** faz `seek` de novo: o `seek` apaga os
/// destaques, inclusive o verde da nota que o aluno tocou em cima do 1.º
/// tempo (a contagem acaba, e o timer só a vê até 16 ms depois).
///
/// Devolve o timer da espera (a tela o cancela ao sair), ou `null`.
AppTimer? followRound(
  ScorePlayer player,
  ScoreRoundRunner runner,
  double startMs, {
  bool Function()? stillValid,
}) {
  player.cueFade = runner.round.mode == PlayMode.realtime
      ? kRoundHighlightFade
      : null;
  final start = Duration(microseconds: (startMs * 1000).round());
  final scheduler = runner.scheduler;
  if (!scheduler.isCountingIn) {
    player
      ..seek(start)
      ..play();
    return null;
  }
  // Na contagem, o player fica no começo sem consumir as notas do primeiro
  // tempo (`pending`): o seek comum as acendia parado, o `clearHighlights`
  // apagava, e o `play` seguia sem elas (nunca acendiam). Assim acendem no
  // `play`, junto com o som, sem um seek ali que apagasse a cor de quem já
  // tocou dentro da janela.
  player.seek(start, pending: true);
  runner.controller.clearHighlights();
  return runner.clock.periodic(const Duration(milliseconds: 16), (timer) {
    if (scheduler.isCountingIn) return;
    timer.cancel();
    if (stillValid != null && !stillValid()) return;
    player.play();
  });
}

/// O andamento do arquivo: o primeiro `tempo` do timemap, ou 120 sem ele. É a
/// referência do `bpm` da rodada e da cápsula do modo `hold` (ND07), que contam
/// a semínima pelo mesmo andamento.
double fileTempoOf(ScoreTimeline timeline) {
  for (final entry in timeline.entries) {
    final tempo = entry.tempo;
    if (tempo != null) return tempo;
  }
  return 120.0;
}

/// O modo da prática da rodada: o tempo real, ou a espera (o `hold` também é espera).
PracticeMode _practiceModeOf(ScoreRound played) =>
    played.mode == PlayMode.realtime
    ? PracticeMode.realtime
    : PracticeMode.wait;

class ScoreRoundRunner {
  ScoreRoundRunner({
    required this.midiInput,
    required this.engine,
    required this.renderer,
    required this.clock,
    this.inputLatencyMs = 0,
    this.rhythmToleranceMs = kDefaultRhythmToleranceMs,
    this.repeatNoticeDuration = kRepeatNoticeDuration,
    this.correctColor = kPracticeCorrectColor,
    this.wrongColor = kPracticeWrongColor,
    this.pendingColor = kPracticePendingColor,
    this.studentColor = kStudentPartColor,
    this.autoTick = true,
    this.onWaitTarget,
    this.onRewind,
    this.metronomeOn,
    this.pass = const PassCriteria(),
  });

  final MidiInputService midiInput;
  final SoundEngine engine;
  final ScoreRenderer renderer;

  /// O relógio do app (CT05b): a prática e o agendador da rodada o recebem; o
  /// tempo da música segue o do motor ([engine]).
  final AppClock clock;

  /// Os mesmos campos que o `_startTrailStage` lê de `SettingsCubit`.
  final double inputLatencyMs;
  final double rhythmToleranceMs;

  /// Quanto tempo o aviso da volta na hora fica na tela (configurações).
  final Duration repeatNoticeDuration;
  final Color correctColor;
  final Color wrongColor;
  final Color pendingColor;

  /// A cor da parte do aluno na leitura pela música (configurações, "Notas do
  /// aluno"); o padrão é `kStudentPartColor`.
  final Color studentColor;

  /// `false` nos testes: quem anda o relógio chama `scheduler.pump()`.
  final bool autoTick;

  /// Metrônomo da rodada com tempo (a barra do exercício). `null`: ligado só
  /// com tempo real.
  final bool? metronomeOn;

  /// O `pass` do exercício: os medidores que ele pede são medidos no fim da
  /// rodada (EX08). Sem medidor pedido, `RoundResult.meters` sai vazio.
  final PassCriteria pass;

  /// Modo espera: instante (ms musicais) da nota pendente, ou `null` — a
  /// tela repassa ao `ScorePlayer.waitTarget` para virar a página.
  final void Function(double? onMs)? onWaitTarget;

  /// A volta na hora (LP24, só na rodada com [ScoreRound.rewindOnError]): o
  /// compasso [measureIndex] (a ocorrência de `ScoreTimeline.measures`) voltou ao
  /// começo, em [startMs] (ms musicais). O agendador e a avaliação já voltaram; a
  /// tela leva o `ScorePlayer` para lá, sem contagem, e avisa o aluno
  /// ([measureLabelOf] dá o número que ele vê). No modo espera o
  /// [onWaitTarget] já recebeu o passo novo antes deste aviso.
  final void Function(int measureIndex, double startMs)? onRewind;

  /// A nota errada desenhada na pauta, como no treino dos hinos. Fica mais
  /// tempo na tela que lá: no exercício o aluno precisa ver o que tocou,
  /// mesmo soltando a tecla logo.
  final GhostCubit ghosts = GhostCubit(
    minVisible: const Duration(milliseconds: 1500),
    fade: const Duration(milliseconds: 300),
  );

  ScoreRound? _round;
  VsbDocument? _document;
  ScoreCubit? _controller;
  StandInCubit? _standIns;
  ScoreBandCubit? _bands;
  // As faixas que a partitura leva: as do aluno (`_paintParts`) e a do compasso
  // que a escada de repetição está refazendo (`_onRepeat`).
  List<ScoreBand> _studentBands = const [];
  ScoreBand? _repeatBand;
  int? _repeatMeasure;
  PerformanceTrack? _track;
  ScoreTimeline? _timeline;
  ScoreAudioScheduler? _scheduler;
  PracticeCubit? _practice;
  Completer<RoundResult?>? _done;
  bool _disposed = false;

  ScoreRound get round => _round!;

  /// A partitura renderizada (para a tela desenhar).
  VsbDocument get document => _document!;
  ScoreCubit get controller => _controller!;

  /// As pausas de compasso no lugar dos compassos escondidos
  /// ([ScoreRound.hiddenMeasures], T17); `null` numa rodada sem compasso
  /// escondido ou depois de [revealHidden].
  StandInCubit? get standIns => _standIns;

  /// As faixas atrás da partitura: as dos trechos do aluno (LP11, a leitura pela
  /// música) e a do compasso que a escada de repetição refaz (LP25). Sem faixa
  /// nenhuma, o controlador fica vazio e a partitura não pinta nada.
  ScoreBandCubit? get bands => _bands;

  PerformanceTrack get track => _track!;
  ScoreTimeline get timeline => _timeline!;
  ScoreAudioScheduler get scheduler => _scheduler!;
  PracticeCubit get practice => _practice!;

  bool get isLoaded => _practice != null;

  /// Renderiza [round] e monta o treino, sem começar a tocar. [widthPx] é a
  /// largura da caixa da partitura em pixels do dispositivo e [heightPx] a
  /// altura, na mesma medida: a música que não cabe nela segue em outras
  /// páginas (`lessonScoreLayout`).
  Future<void> load(
    ScoreRound round, {
    double widthPx = kDefaultPaperWidthPx,
    double? heightPx,
    Map<String, Object?>? layoutOverrides,
  }) async {
    _release();
    final document = await _renderRound(
      round,
      widthPx,
      heightPx,
      layoutOverrides,
    );
    if (_disposed) return;
    final timeline = ScoreTimeline(document);
    if (timeline.measures.isEmpty) {
      throw StateError('a partitura da rodada não tem compassos');
    }
    _mount(document, timeline, _withAppNotes(round, document));
  }

  /// Monta o treino de [played] sobre a partitura já desenhada ([document]).
  /// Separado de [load] (que fica no limite de linhas de uma função): [played]
  /// já traz as notas do app (`_withAppNotes`).
  void _mount(VsbDocument document, ScoreTimeline timeline, ScoreRound played) {
    final track = _trackOf(document, played);
    final controller = ScoreCubit(document: document);
    final practice = _practiceOf(track, timeline, controller, played);

    _round = played;
    _document = document;
    _timeline = timeline;
    _track = track;
    _controller = controller;
    _standIns = _decorate(document, controller, played);
    _scheduler = practice.scheduler;
    _practice = practice;
    practice.ouvirEscadaSincrona((_) => _onRepeat());
    _done = Completer<RoundResult?>();
  }

  /// O controlador da prática da rodada [played] (a escada, a volta, o aviso), sobre
  /// a faixa [track], o relógio da partitura [timeline] e a partitura [controller].
  PracticeCubit _practiceOf(
    PerformanceTrack track,
    ScoreTimeline timeline,
    ScoreCubit controller,
    ScoreRound played,
  ) {
    final scheduler = _schedulerOf(track, timeline, played);
    final resolved = _rangeOf(timeline, played);
    // Partitura de uma pauta só ignora a mão (`play-score` com `hand`): a
    // pauta é do aluno, seja qual for o número dela (a mão esquerda da
    // leitura à vista tem a 1 só de pausas, e a com notas é a 2). `ambas`
    // cobre as duas, e o app não toca nada.
    return PracticeCubit(
      clock: clock,
      midiInput: midiInput,
      track: track,
      scheduler: scheduler,
      controller: controller,
      hand: track.staves.length <= 1 ? Hand.ambas : played.hand,
      ghosts: ghosts,
      inputLatencyMs: inputLatencyMs,
      mode: _practiceModeOf(played),
      // `hold` (ND00): o modo espera em que a nota só fecha depois de segurada.
      holdNotes: played.mode == PlayMode.hold,
      measureIndexAt: timeline.measureIndexAt,
      passOf: (i) => timeline.measures[i].pass,
      timedHitRelease: kRoundHighlightFade,
      timedHitCurve: Curves.linear,
      // Passagem única: a partitura toda ou os compassos do `measures`.
      range: resolved.range,
      rangeJumps: resolved.jumps,
      // No modo espera o aviso chega de dentro da notificação do passo
      // (`WaitModeSession.current`), e encerrar a rodada descarta esse mesmo
      // notificador: o encerramento espera a notificação acabar.
      onRangeDone: () => scheduleMicrotask(_finish),
      onWaitTarget: onWaitTarget,
      correctColor: correctColor,
      wrongColor: wrongColor,
      pendingColor: pendingColor,
      rhythmToleranceMs: rhythmToleranceMs,
      repeatNoticeDuration: repeatNoticeDuration,
      adaptiveWindow: played.adaptiveWindow,
      forgiveSounding: played.forgiveSounding,
      // A volta na hora (LP24): o começo e o fim de cada compasso vêm do
      // timemap do Verovio (a mesma ocorrência que `measureIndexAt` dá).
      rewindOnError: played.rewindOnError,
      measureSpanOf: played.rewindOnError ? _spanOf(timeline) : null,
      onRewind: played.rewindOnError ? onRewind : null,
      repeatSpeeds: played.repeatSpeeds,
      // A volta ao ouça do Eco (EC04): sem o degrau "só notas", e o compasso com
      // erro volta ao primeiro compasso do trecho (`EchoPlan.spanOf`), não ao
      // próprio compasso. Fora do Eco, `echo` é nulo e a volta é como antes.
      repeatWithoutWait: played.repeatWithoutWait,
      repeatSpanOf: played.rewindOnError ? played.echo?.spanOf : null,
      onMissReplay: played.rewindOnError && played.replayOnMiss
          ? _replayMiss
          : null,
      // AC05 (tocar pela cifra): as exigências de acorde, em espera e tempo real.
      restColors: _restColorsOf(played),
    );
  }

  /// As pausas do aluno na cor dele ([ScoreRound.studentRuns]).
  Map<String, Color> _restColorsOf(ScoreRound played) => {
    for (final run in played.studentRuns)
      for (final id in run) id: studentColor,
  };

  /// O começo e o fim (ms do timemap) de cada ocorrência de compasso de
  /// [timeline], para a volta na hora.
  static ({double startMs, double endMs}) Function(int) _spanOf(
    ScoreTimeline timeline,
  ) => (i) {
    final measure = timeline.measures[i];
    return (
      startMs: measure.startMs.toDouble(),
      endMs: measure.endMs.toDouble(),
    );
  };

  /// O número que a partitura mostra no compasso [measureIndex] (a ocorrência de
  /// `ScoreTimeline.measures`), pelo `n` que o Verovio deu
  /// ([ScoreRound.measureLabels]); `null` se a rodada não o traz.
  String? measureLabelOf(int measureIndex) {
    final timeline = _timeline;
    final round = _round;
    if (timeline == null || round == null) return null;
    if (measureIndex < 0 || measureIndex >= timeline.measures.length) {
      return null;
    }
    return round.measureLabels[timeline.measures[measureIndex].id];
  }

  /// O que a tela da rodada pinta e esconde além da partitura: a parte do aluno
  /// (`_paintParts`, LP11) e o que se esconde (`_hide`, T17). Só mexe na imagem;
  /// o som e a avaliação não mudam. Devolve a camada das pausas de compasso.
  StandInCubit? _decorate(
    VsbDocument document,
    ScoreCubit controller,
    ScoreRound round,
  ) {
    // Sempre há controlador de faixas: a tela o recebe uma vez, e a escada de
    // repetição põe a faixa dela depois, quando o aluno erra.
    _bands ??= ScoreBandCubit(
      fill: studentBandOf(studentColor),
      labelColor: studentColor,
    );
    _paintParts(controller, round);
    return _hide(document, controller, round);
  }

  /// Esconde na tela o que [round] pede: as notas de [ScoreRound.hiddenNotes],
  /// uma a uma, sem pausa no lugar (o eco, issue 22), e os compassos de
  /// [ScoreRound.hiddenMeasures], com a pausa de compasso no lugar. Devolve a
  /// camada das pausas (`null` se não há compasso escondido). Índice fora da
  /// partitura é ignorado, e id que não é da cena também. O som e a avaliação
  /// não mudam: só a imagem.
  StandInCubit? _hide(
    VsbDocument document,
    ScoreCubit controller,
    ScoreRound round,
  ) {
    if (round.hiddenNotes.isNotEmpty) controller.setHidden(round.hiddenNotes);
    if (round.hiddenMeasures.isEmpty) return null;
    final all = document.measureIds;
    final ids = {
      for (final i in round.hiddenMeasures)
        if (i >= 0 && i < all.length) all[i],
    };
    if (ids.isEmpty) return null;
    controller.setHiddenMeasures(ids);
    return StandInCubit(restColor: kMemoRestColor)
      ..attachDocument(document)
      ..setMeasures(ids);
  }

  /// A parte do aluno (LP11): as notas dele na [studentColor], as do app em
  /// cinza, e a faixa atrás de cada trecho do aluno, com "você". Só numa rodada da
  /// leitura pela música (`studentRuns`); as outras não mudam. Uma chamada de
  /// `setColors` só, para uma notificação. A faixa fica numa lista própria, que
  /// a tela desenha por baixo das notas.
  void _paintParts(ScoreCubit controller, ScoreRound round) {
    if (round.studentRuns.isEmpty) return;
    controller.setColors({
      for (final run in round.studentRuns)
        for (final id in run) id: studentColor,
      for (final id in round.appNotes) id: kStudentAppNotesColor,
    });
    _studentBands = [
      for (final run in round.studentRuns)
        ScoreBand(run, label: kStudentBandLabel),
    ];
    _showBands();
  }

  /// A escada de repetição (LP25) põe a faixa amarela no compasso que o aluno
  /// repete. Ela segue o `repeat` da prática: some no instante em que a escada
  /// acaba (o `repeat` volta a `null`), e a partitura volta à cor normal na
  /// mesma hora. Os degraus e os avisos não mudam a faixa.
  void _onRepeat() {
    final measure = _practice?.state.repeat?.measure;
    if (measure == _repeatMeasure) return;
    _repeatMeasure = measure;
    _repeatBand = measure == null ? null : _repeatBandOf(measure);
    _showBands();
  }

  /// A faixa atrás das notas do compasso [measure] (ocorrência de
  /// `ScoreTimeline.measures`), ou `null` se ele não tem nota.
  ScoreBand? _repeatBandOf(int measure) {
    final timeline = _timeline;
    if (timeline == null) return null;
    if (measure < 0 || measure >= timeline.measures.length) return null;
    final ids = timeline.measures[measure].noteIds;
    return ids.isEmpty ? null : ScoreBand(ids, fill: kPracticeRepeatBandColor);
  }

  /// Põe na partitura as faixas do aluno e a do compasso que repete. Uma só
  /// notificação do controlador, então a tela repinta uma vez.
  void _showBands() {
    _bands?.bands = [..._studentBands, ?_repeatBand];
  }

  /// Devolve à tela o que estava escondido: os compassos (a pausa de compasso
  /// some e as notas voltam, já com a cor do que o aluno tocou) e as notas de
  /// [ScoreRound.hiddenNotes] (o `clearHidden` as devolve também). Sem efeito
  /// se nada estava escondido.
  void revealHidden() {
    _controller?.clearHidden();
    _standIns?.clear();
  }

  /// A partitura da rodada, desenhada na caixa de [widthPx] (no máximo
  /// [heightPx] de altura), com o que a pessoa mudou no layout.
  Future<VsbDocument> _renderRound(
    ScoreRound round,
    double widthPx,
    double? heightPx,
    Map<String, Object?>? layoutOverrides,
  ) async {
    final layout = lessonScoreLayout(
      widthPx,
      heightPx: heightPx,
    ).edited(overrides: layoutOverrides, source: round.bytes);
    final rendered = await renderer.render(
      ScoreRenderRequest(
        source: round.bytes,
        fileName: round.fileName,
        pageWidth: layout.pageWidth,
        pageHeight: layout.pageHeight,
        options: roundRenderOptions(round, layout.options),
      ),
    );
    return rendered.document;
  }

  /// O bloco do curso só traz a parte do aluno (`student:`, T18): as outras
  /// notas são do app. Quem as conhece é a partitura desenhada (o Verovio dá os
  /// ids), então a troca é feita aqui, antes da trilha de som. Uma rodada sem
  /// `studentRuns`, ou que já traz as notas do app (a da trilha), fica como está.
  ScoreRound _withAppNotes(ScoreRound round, VsbDocument document) {
    if (round.studentRuns.isEmpty || round.appNotes.isNotEmpty) return round;
    final student = {for (final run in round.studentRuns) ...run};
    final app = {
      for (final event in PerformanceTrack.fromDocument(document).events)
        if (!student.contains(event.id)) event.id,
    };
    return round.copyWith(appNotes: app);
  }

  /// A trilha da partitura, com os ornamentos (que soam por extenso), as notas
  /// que a rodada cobra e as que o app toca sem cobrar ([ScoreRound.appNotes]).
  PerformanceTrack _trackOf(VsbDocument document, ScoreRound round) {
    // O ornamento soa por extenso e só a nota principal é cobrada; a
    // apojatura breve não se cobra (T10). A mesma track toca e avalia.
    return PerformanceTrack.fromDocument(document)
        .withOrnaments(
          plan: OrnamentPlan(
            expand: {
              for (final MapEntry(key: id, value: parts)
                  in round.ornaments.entries)
                id: [
                  for (final p in parts) OrnamentNote(p.pitch, p.start, p.end),
                ],
            },
            free: round.freeNotes,
            tremoloHeads: round.tremoloHeads,
            groups: round.groups,
            app: round.appNotes,
          ),
        )
        .without(round.silentNotes);
  }

  /// O motor de áudio da rodada ([track]), já com o andamento e o metrônomo dela.
  ScoreAudioScheduler _schedulerOf(
    PerformanceTrack track,
    ScoreTimeline timeline,
    ScoreRound round,
  ) {
    final scheduler = ScoreAudioScheduler(
      engine: engine,
      track: track,
      clock: clock,
      autoTick: autoTick,
    );
    _tuneScheduler(scheduler, timeline, round);
    return scheduler;
  }

  /// O andamento e o metrônomo da rodada: com andamento (tempo real e `hold`),
  /// as batidas e a velocidade; no modo espera, só o metrônomo. O metrônomo
  /// começa ligado só no tempo real: o modo que espera cada nota (`wait` e
  /// `hold`) o começa desligado, como sempre.
  void _tuneScheduler(
    ScoreAudioScheduler scheduler,
    ScoreTimeline timeline,
    ScoreRound round,
  ) {
    if (!round.mode.hasTempo) {
      scheduler.metronomeOn = metronomeOn ?? false;
      return;
    }
    // Contagem e metrônomo precisam das batidas (T04); o metrônomo é o da
    // barra do exercício. No `hold` a velocidade conta: a cápsula dura
    // `duração / speed` (ND00).
    scheduler.beats = metronomeBeats(timeline);
    scheduler.metronomeOn = metronomeOn ?? !round.mode.waitsForNotes;
    // `bpm` do `play-score`: a velocidade 1,0 passa a ser esse `bpm` —
    // converte para a velocidade relativa ao andamento do arquivo (o primeiro
    // `tempo` do timemap; 120 sem ele).
    final override = round.bpm;
    if (override != null) {
      final base = fileTempoOf(timeline);
      scheduler.setSpeed(round.speed * round.speedFactor * override / base);
    } else {
      scheduler.setSpeed(round.speed * round.speedFactor);
    }
  }

  /// Começa a rodada e devolve o resultado quando o aluno chega ao fim da
  /// partitura; `null` se [cancel] antes disso. Com tempo real, com um
  /// compasso de contagem (como a trilha com tempo).
  Future<RoundResult?> start() {
    final practice = _practice;
    final done = _done;
    if (practice == null || done == null) {
      throw StateError('chame load() antes de start()');
    }
    practice.start(countIn: practice.mode == PracticeMode.realtime);
    return done.future;
  }

  void _finish() {
    final done = _done;
    final practice = _practice;
    if (done == null || done.isCompleted || practice == null) return;
    final result = practice.stageResult;
    final timed = practice.mode == PracticeMode.realtime;
    final report = timed ? practice.report : null;
    done.complete(
      RoundResult(
        hits: result?.hits ?? 0,
        total: result?.total ?? 0,
        speed: _round?.speed ?? 1.0,
        // O andamento da escada (EX22) e o passo parcial (`hand: sequence`).
        tempo: _round?.bpm,
        partial: _round?.partial ?? false,
        key: _round?.keyLabel,
        // Modo espera: quais passos saíram de primeira (o "Ache a nota" da
        // música precisa saber quais notas erraram).
        firstTry: timed ? const [] : practice.waitFirstTries,
        notes: report == null ? null : report.total - report.wrong,
        errors: report == null ? null : report.wrong + report.missed,
        missed: report?.missed,
        measureErrors: {
          if (report != null)
            for (final m in report.measures)
              if (m.errors > 0) m.index: m.errors,
        },
        meters: _measureMeters(practice),
        rewinds: Map.unmodifiable(practice.rewinds),
      ),
    );
  }

  /// Os medidores que o `pass` pede, medidos sobre a execução que acabou (EX08).
  /// Os tempos gravados só valem com tempo real (o relógio não para no freio),
  /// então o resumo de tempo (`report`) só entra nele.
  Map<String, MeterResult> _measureMeters(PracticeCubit practice) {
    final wanted = PassCheck.requestedMeters(pass);
    if (wanted.isEmpty) return const {};
    final timeline = this.timeline;
    final track = this.track;
    final round = this.round;
    final realtime = round.mode == PlayMode.realtime;
    final start = _rangeOf(timeline, round).range.startMs;
    final input = MeterInput(
      track: track,
      staves: track.staves,
      capture: practice.capture,
      matches: practice.matches,
      marks: round.marks,
      speed: scheduler.speed,
      measureAt: timeline.measureIndexAt,
      legatoRequested: pass.legato != null,
      pedalRequested: pass.pedal != null,
      // Sem pedal escrito, a troca de harmonia é cada compasso.
      harmonyChangesMs: pass.pedal != null && track.pedal.isEmpty
          ? [for (final m in timeline.measures) m.startMs.toDouble()]
          : const [],
      beatsMs: [for (final beat in metronomeBeats(timeline)) beat.ms],
      report: realtime ? practice.report : null,
      balanceVoice: BalanceVoice.parse(pass.balanceVoice),
      // Uma volta é a passagem pela partitura do começo do exercício.
      chorusStarts: [
        for (var i = 0; i < timeline.measures.length; i++)
          if (timeline.measures[i].startMs == start) i,
      ],
      roundDone: true,
    );
    return {
      for (final meter in allMeters(
        input,
        targets: PassCheck.meterTargets(pass),
        // `swing: auto` cobra a faixa do andamento em que a rodada foi tocada.
        swing: pass.swingRangeAt(fileTempoOf(timeline) * scheduler.speed),
      ))
        if (wanted.contains(meter.id)) meter.id: meter,
    };
  }

  /// Fim da rodada: as notas erradas ficam fixas na partitura, como na
  /// revisão do treino. Sem notas erradas, não mostra nada.
  void showReview() {
    final practice = _practice;
    if (practice == null || practice.wrongMarks.isEmpty) return;
    ghosts.setReview([for (final m in practice.wrongMarks) m.ghostRequest]);
  }

  /// Pausa e retoma a rodada com tempo real (o botão tocar/pausar da barra).
  bool get paused => _practice?.paused ?? false;
  void pause() => _practice?.pause();
  void resume() => _practice?.resume();

  /// Abandona a rodada: nenhum resultado (o [start] termina com `null`).
  void cancel() {
    _stopReplay();
    final done = _done;
    if (done == null || done.isCompleted) return;
    _practice?.stop();
    done.complete(null);
  }

  /// A escuta do erro ([ScoreRound.replayOnMiss]): toca no motor, direto (sem o
  /// agendador, que acenderia halo), o que o aluno tocou, uma pausa e o que era
  /// para tocar. A fase vai à tela por `miss.setPhase`. Completa quando o som
  /// acaba, ou na hora se não há nada a tocar ou a rodada saiu.
  Future<void> _replayMiss(RepeatMiss miss) async {
    final track = _track;
    final round = _round;
    if (track == null || round == null || _disposed) return;
    final hand = track.staves.length <= 1 ? Hand.ambas : round.hand;
    final plan = missReplayPlanOf(
      miss,
      track.events,
      staves: hand.studentStaves,
    );
    if (plan.played.isEmpty && plan.expected.isEmpty) return;
    final channel = plan.expected.isEmpty
        ? 0
        : track.events
              .firstWhere(
                (e) => hand.studentStaves.contains(e.staff) && !e.byApp,
                orElse: () => track.events.first,
              )
              .channel;
    engine.allNotesOff();
    engine.schedule(
      missReplayEvents(plan, engine.earliestScheduleSeconds, channel: channel),
    );
    miss.setPhase(
      plan.expectedOnly ? RepeatListen.expectedOnly : RepeatListen.played,
    );
    final done = _replayDone = Completer<void>();
    if (!plan.expectedOnly) {
      _replayTimer = clock.timer(
        Duration(milliseconds: ((plan.expectedStart) * 1000).round()),
        () => miss.setPhase(RepeatListen.expected),
      );
    }
    _replayEnd = clock.timer(
      Duration(milliseconds: (plan.totalSeconds * 1000).round() + 100),
      () {
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future;
    _stopReplay();
  }

  AppTimer? _replayTimer;
  AppTimer? _replayEnd;
  Completer<void>? _replayDone;

  /// Cala a escuta (a rodada acabou, parou ou a escuta chegou ao fim).
  void _stopReplay() {
    _replayTimer?.cancel();
    _replayEnd?.cancel();
    _replayTimer = null;
    _replayEnd = null;
    final done = _replayDone;
    _replayDone = null;
    if (done != null && !done.isCompleted) {
      engine.allNotesOff();
      done.complete();
    }
  }

  void _release() {
    _stopReplay();
    cancel();
    ghosts.clear();
    unawaited(_practice?.close());
    unawaited(_scheduler?.close());
    _controller?.close();
    _standIns?.close();
    _standIns = null;
    _bands?.close();
    _bands = null;
    _studentBands = const [];
    _repeatBand = null;
    _repeatMeasure = null;
    _practice = null;
    _scheduler = null;
    _controller = null;
    _track = null;
    _timeline = null;
    _document = null;
    _round = null;
    _done = null;
  }

  void dispose() {
    _disposed = true;
    _release();
    ghosts.close();
  }
}
