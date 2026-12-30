// T02: liga MidiInputService -> WaitModeSession (T01) -> cores do
// ScoreCubit + freio do ScoreAudioScheduler (K04) + teclado desenhado
// (M01). Ao contrário de practice_session.dart (T01, Dart puro), esta
// classe é Flutter-aware de propósito — é a cola entre hardware/UI e o
// núcleo puro.

import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/animation.dart' show Curve, Curves;
import 'package:flutter/foundation.dart';
import 'package:score_bridge/score_bridge.dart';

import 'package:zywny_audio/score_audio_scheduler.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'package:zywny_midi/midi_input_service.dart';
import 'package:zywny_diag/diag_log.dart';

import 'package:zywny_audio/performance_track.dart';

import 'stage_result.dart';
import 'chord_demand.dart';
import 'hand.dart';
import 'measure_rewind.dart';
import 'performance_capture.dart';
import 'practice_colors.dart';
import 'practice_mode.dart';
import 'practice_report.dart';
import 'practice_session.dart';
import 'repeat_ladder.dart';
import 'round_log.dart';
import 'shift_detector.dart';
import 'student_follow.dart';
import 'wrong_mark.dart';

export 'practice_mode.dart';
export 'wrong_mark.dart';
export 'repeat_ladder.dart'
    show
        RepeatKey,
        RepeatListen,
        RepeatMiss,
        RepeatNotice,
        RepeatRung,
        RepeatStatus;

/// Quanto tempo o aviso da escada de repetição ("Errou" ou "Acertou") fica na
/// tela antes de o compasso repetir (LP25).
const kRepeatNoticeDuration = Duration(seconds: 2);

/// Com [PracticeCubit.followStudent] (JZ13b), o silêncio que encerra a rodada:
/// sem nenhuma tecla desde a contagem; no meio da música (ou três vezes o que
/// falta escrito até a próxima nota, se for mais); e depois da última nota, o
/// tempo de o pedal ainda trocar.
const kFollowStartIdle = Duration(seconds: 15); // (c) JZ41
const kFollowIdle = Duration(seconds: 6); // (c) JZ41
const int kFollowIdleGaps = 3; // (c) JZ41
const kFollowTail = Duration(milliseconds: 1500); // (c) JZ41

/// Na escuta do erro: o maior intervalo entre duas teclas (e a maior duração de
/// uma) no modo espera, onde o aluno pode ter demorado, e a menor duração de uma
/// tecla ainda apertada quando o erro é decidido.
const kReplayMaxGapMs = 1500.0;
const kReplayMinHoldMs = 120.0;

/// O que a tela da prática mostra além do passo pendente (que é o
/// [WaitModeSession], em `currentStep`): a escada de repetição, as teclas
/// erradas apertadas e os contadores. `repeat` é `null` quando o compasso não
/// repete. Cada publicação da escada é um estado novo (o [RepeatStatus] não tem
/// `==` de valor), como o `ValueNotifier` de antes.
class PracticeState extends Equatable {
  const PracticeState({
    this.repeat,
    this.wrongPitches = const <int>{},
    this.correctCount = 0,
    this.wrongCount = 0,
    this.liveScore = (hits: 0, total: 0),
  });

  /// A escada de repetição (LP25), ou `null` quando não repete.
  final RepeatStatus? repeat;

  /// Pitches errados apertados agora (o teclado desenhado pinta em vermelho).
  final Set<int> wrongPitches;

  /// Acertos e erros da sessão, para os contadores da tela. Só contam
  /// veredictos do modo espera (ou do tempo real, no caso dos acertos).
  final int correctCount;
  final int wrongCount;

  /// Acertos e total avaliado **até agora** (ver [PracticeCubit.liveScore]).
  final ({int hits, int total}) liveScore;

  /// [semRepeat] tira a escada (o `repeat` vira `null`); sem ele, [repeat] só
  /// troca o valor quando é dado.
  PracticeState copyWith({
    RepeatStatus? repeat,
    bool semRepeat = false,
    Set<int>? wrongPitches,
    int? correctCount,
    int? wrongCount,
    ({int hits, int total})? liveScore,
  }) => PracticeState(
    repeat: semRepeat ? null : (repeat ?? this.repeat),
    wrongPitches: wrongPitches ?? this.wrongPitches,
    correctCount: correctCount ?? this.correctCount,
    wrongCount: wrongCount ?? this.wrongCount,
    liveScore: liveScore ?? this.liveScore,
  );

  @override
  List<Object?> get props => [
    repeat,
    wrongPitches,
    correctCount,
    wrongCount,
    liveScore,
  ];
}

/// O passo pendente quando não há sessão de espera: sempre `null`, e nunca
/// muda (o `currentStep` devolve este quando [PracticeCubit] está no tempo real).
class _SemPasso extends Cubit<PracticeStep?> {
  _SemPasso() : super(null);
}

/// Um campo do [PracticeState], como um `StateStreamable`: quem só pinta um
/// pedaço da prática (o teclado com as teclas erradas, a escada) não precisa da
/// prática inteira. `state` lê na hora; `stream` repete só as mudanças desse
/// campo (sem repetir o mesmo valor).
class PracticeField<T> implements StateStreamable<T> {
  PracticeField(this._fonte, this._de);

  /// A prática (o [PracticeCubit]), ou outra fonte do mesmo estado.
  final StateStreamable<PracticeState> _fonte;
  final T Function(PracticeState state) _de;

  @override
  T get state => _de(_fonte.state);

  @override
  Stream<T> get stream => _fonte.stream.map(_de).distinct();
}

/// Modo espera (T02): o aluno escolhe [hand], o app agenda a outra no
/// [scheduler] (freio incluso) e cada nota tocada no [midiInput] alimenta o
/// [WaitModeSession] — que devolve as cores esperada/certa para o
/// [ScoreCubit] (ver "três camadas" em [_paintStep]) e o pitch errado
/// para a fantasma e o teclado desenhado.
///
/// É um Cubit ([state] é um [PracticeState]). A tela escuta o `stream`; o motor
/// (a [ScoreRoundRunner] e as sessões) lê o [state] na hora e recebe os avisos
/// síncronos ([ouvirEscadaSincrona] e o aviso de passo da sessão), na mesma pilha
/// da mudança.
class PracticeCubit extends Cubit<PracticeState> {
  PracticeCubit({
    required MidiInputService midiInput,
    required PerformanceTrack track,
    required this.scheduler,
    required this.clock,
    required this.controller,
    required this.hand,
    this.ghosts,
    this.inputLatencyMs = 0,
    this.writtenFromReceived = _samePitch,
    this.shiftDetector,
    this.onShift,
    this.onLoopRestart,
    this.mode = PracticeMode.wait,
    this.measureIndexAt,
    this.passOf,
    this.range,
    this.onRangeDone,
    this.rangeJumps = const [],
    this.onRangeJump,
    this.onWaitTarget,
    this.correctColor = kPracticeCorrectColor,
    this.timedHitRelease = kPracticeCorrectRelease,
    this.timedHitCurve = Curves.easeOut,
    this.wrongColor = kPracticeWrongColor,
    this._pendingColor = kPracticePendingColor,
    this.rhythmToleranceMs = kDefaultRhythmToleranceMs,
    this.adaptiveWindow = false,
    this.forgiveSounding = false,
    this.rewindOnError = false,
    this.measureSpanOf,
    this.onRewind,
    this.repeatSpeeds = const [],
    this.repeatWithoutWait = false,
    this.repeatSpanOf,
    this.repeatSpanOnWait = false,
    this.repeatNoticeDuration = kRepeatNoticeDuration,
    this.onMissReplay,
    this.restColors = const {},
    this.holdNotes = false,
    this.sustainGroupOf,
    this.chordDemands = const [],
    this.followStudent = false,
  }) : _midiInput = midiInput, // ignore: prefer_initializing_formals
       _track = track,
       super(const PracticeState()) {
    if (range != null) {
      assert(range!.startMs < range!.endMs, 'range precisa de startMs < endMs');
    }
    assert(
      !holdNotes || mode == PracticeMode.wait,
      'notas com duração pede o modo espera',
    );
    assert(
      !followStudent ||
          (mode == PracticeMode.realtime &&
              range != null &&
              !rewindOnError &&
              chordDemands.isEmpty),
      'seguir o aluno pede tempo real com range, sem volta na hora nem acorde',
    );
    assert(
      !rewindOnError ||
          (range != null && measureSpanOf != null && measureIndexAt != null),
      'a volta na hora pede range, measureSpanOf e measureIndexAt',
    );
    _noteSub = _midiInput.notes.listen(_onNote);
    _sustainSub = _midiInput.sustain.listen(_onSustain);
    // As sessões avaliam só o que toca: no intervalo, sem os saltos (J08).
    // Sem `range`, é a peça inteira — igual a antes.
    final activeRange = range;
    final sessionTrack = activeRange == null
        ? track
        : track.rangeView(
            startMs: activeRange.startMs,
            endMs: activeRange.endMs,
            gaps: rangeJumps,
          );
    _sessionTrack = sessionTrack;
    _baseSpeed = scheduler.speed;
    _openSession(sessionTrack);
    _diagOffState = DiagLog.retrato('pratica', _diagSnapshot);
    DiagLog.log(
      'pratica',
      'início modo=${mode.name} mão=${hand.name} '
          'intervalo=${range == null ? '-' : '${range!.startMs}..${range!.endMs}'} '
          'segura=${holdNotes ? 'sim' : 'não'}',
    );
  }

  /// O aluno toca no tempo dele (o `rubato`, JZ13b): sessão própria, sem a de
  /// espera nem a de tempo real. As teclas casam só por ordem e altura
  /// ([StudentFollower]), o app só toca a contagem, a gravação leva os instantes
  /// reais (ms de relógio vezes o andamento, para os medidores), a posição
  /// ([followPositionMs]) anda com quem toca, e a rodada acaba quando as notas
  /// acabam ou o aluno para. Desligado, nada muda.
  final bool followStudent;

  StudentFollower? _follower;

  /// Onde o aluno está: o ataque escrito que ele vai tocar (ms musicais).
  double get followPositionMs {
    final follower = _follower;
    if (follower == null || follower.groups.isEmpty) return range?.startMs ?? 0;
    final last = follower.groups.length - 1;
    final cursor = follower.cursor;
    return follower.groups[cursor < last ? cursor : last].onMs;
  }

  /// O começo da gravação no relógio do motor, o tempo parado em pausa desde
  /// então e a última vez que o aluno tocou, no relógio do app.
  double _followStart = 0;
  double _followPaused = 0;
  double _pausedAt = 0;
  double _followActivity = 0;

  /// O índice, na [_capture], de cada tecla que o [_follower] viu.
  final List<int> _followKeys = [];

  /// A hora da gravação (ms musicais) de um carimbo do teclado.
  double _captureMs(double atSeconds) {
    if (!followStudent) {
      return scheduler.musicalAtDevice(atSeconds - inputLatencyMs / 1000);
    }
    final seconds =
        atSeconds - inputLatencyMs / 1000 - _followStart - _followPaused;
    return range!.startMs + seconds * 1000 * _baseSpeed;
  }

  void _startFollow(double startMs) {
    _followPaused = 0;
    _followActivity = clock.seconds;
    // Nada do app soa além da contagem, nem a outra mão.
    scheduler.countInOnly = true;
    _tickTimer ??= clock.periodic(
      const Duration(milliseconds: 30),
      (_) => _tick(),
    );
    _showFollowTarget();
  }

  /// Uma tecla apertada: casa, conta e anda. Na contagem, só vale a que já é
  /// o primeiro ataque (quem entrou um pouco antes); o resto é aquecimento.
  void _followNoteOn(int pitch, int captureIndex) {
    final follower = _follower!;
    final before = follower.cursor;
    final match = follower.add(pitch);
    _followKeys.add(captureIndex);
    _followActivity = clock.seconds;
    if (match == null) {
      if (!follower.forgives(pitch)) _followWrong(pitch, before);
    } else {
      for (final e in follower.groups[match.group].notes) {
        if (e.pitch != pitch) continue;
        _onVerdict(
          NoteVerdict(
            eventId: e.id,
            pitch: pitch,
            kind: PracticeVerdictKind.correct,
            deltaMs: 0,
            atMs: e.onMs,
          ),
        );
      }
    }
    if (follower.cursor != before) _showFollowTarget();
  }

  /// A tecla errada tocada quando o ataque esperado era o [cursor].
  void _followWrong(int pitch, int cursor, {bool paint = true}) {
    final follower = _follower!;
    if (follower.groups.isEmpty) return;
    final at = cursor < follower.groups.length
        ? cursor
        : follower.groups.length - 1;
    _lastPlayedMusicalMs = follower.groups[at].onMs;
    final verdict = NoteVerdict(
      pitch: pitch,
      kind: PracticeVerdictKind.wrong,
      deltaMs: 0,
      atMs: _lastPlayedMusicalMs,
    );
    if (paint) {
      _onVerdict(verdict);
    } else {
      _record(verdict);
      _markWrong(pitch);
    }
  }

  /// Pinta o que o aluno vai tocar e avisa o host, para a página virar.
  void _showFollowTarget() {
    final follower = _follower!;
    _clearExpected();
    final cursor = follower.cursor;
    final notes = cursor < follower.groups.length
        ? follower.groups[cursor].notes
        : const <SoundEvent>[];
    _expectedIds = [for (final e in notes) ..._chainOf(e.id)];
    controller.setColors({for (final id in _expectedIds) id: pendingColor});
    ghosts?.setExpected([for (final e in notes) e.id]);
    onWaitTarget?.call(followPositionMs);
  }

  /// O silêncio que encerra a rodada: depois da última nota, ou quando o aluno
  /// para (ou nem começa).
  void _tickFollow() {
    final follower = _follower!;
    if (scheduler.isCountingIn) {
      _followActivity = clock.seconds;
      return;
    }
    var limit = follower.played == 0 ? kFollowStartIdle : kFollowIdle;
    if (follower.completeWithoutSkips) {
      limit = kFollowTail;
    } else if (follower.cursor > 0 &&
        follower.cursor < follower.groups.length) {
      final gap =
          follower.groups[follower.cursor].onMs -
          follower.groups[follower.cursor - 1].onMs;
      final written = Duration(
        milliseconds: (gap * kFollowIdleGaps / _baseSpeed).round(),
      );
      if (written > limit) limit = written;
    }
    if (clock.seconds - _followActivity < limit.inMilliseconds / 1000) return;
    _settleFollow();
    _finishRange();
  }

  /// Fecha a avaliação com o alinhamento final: o que foi contado ao vivo se
  /// refaz (o casamento pode ter mudado de ideia), e o que faltou é perdido.
  void _settleFollow() {
    final follower = _follower!;
    final matches = follower.matches;
    _entries.clear();
    _verdictLog.clear();
    _wrongMarks.clear();
    _matchedPairs.clear();
    _emitir(
      state.copyWith(
        correctCount: 0,
        wrongCount: 0,
        liveScore: (hits: 0, total: 0),
      ),
    );
    final hit = <(int, int)>{};
    var cursor = 0;
    var wrong = 0;
    var right = 0;
    for (var i = 0; i < matches.length; i++) {
      final index = _followKeys[i];
      final pitch = _capture.noteAt(index).pitch;
      final match = matches[i];
      if (match == null) {
        final at = cursor < follower.groups.length ? cursor : cursor - 1;
        if (at >= 0 && follower.groups[at].free.contains(pitch)) continue;
        _followWrong(pitch, cursor, paint: false);
        wrong++;
        continue;
      }
      hit.add((match.group, pitch));
      cursor = match.group;
      _lastPlayedIndex[pitch] = index;
      for (final e in follower.groups[match.group].notes) {
        if (e.pitch != pitch) continue;
        final verdict = NoteVerdict(
          eventId: e.id,
          pitch: pitch,
          kind: PracticeVerdictKind.correct,
          deltaMs: 0,
          atMs: e.onMs,
        );
        _record(verdict);
        _pair(verdict);
        right++;
      }
    }
    for (var g = 0; g < follower.groups.length; g++) {
      for (final e in follower.groups[g].notes) {
        if (hit.contains((g, e.pitch))) continue;
        final verdict = NoteVerdict(
          eventId: e.id,
          pitch: e.pitch,
          kind: PracticeVerdictKind.missed,
          deltaMs: 0,
          atMs: e.onMs,
        );
        _record(verdict);
        _onMissedVerdict(verdict);
      }
    }
    _emitir(state.copyWith(correctCount: right, wrongCount: wrong));
  }

  /// As exigências de acorde que as sessões veem: as que caem no intervalo e
  /// não num salto dele (a sessão não tem as notas de fora, como em
  /// `rangeView`, que usa o mesmo corte).
  List<ChordDemand> get _sessionChords {
    final range = this.range;
    return [
      for (final chord in chordDemands)
        if ((range == null ||
                (chord.onMs >= range.startMs - kRangeBoundaryToleranceMs &&
                    chord.onMs < range.endMs - kRangeBoundaryToleranceMs)) &&
            !rangeJumps.any(
              (jump) => chord.onMs >= jump.startMs && chord.onMs < jump.endMs,
            ))
          chord,
    ];
  }

  /// Abre a sessão de avaliação do modo ([WaitModeSession] ou
  /// [RealtimeSession]) sobre [sessionTrack] e liga os veredictos.
  void _openSession(PerformanceTrack sessionTrack) {
    if (mode == PracticeMode.wait) {
      final wait = WaitModeSession.forStaves(
        sessionTrack,
        staves: hand.studentStaves,
        holdFraction: holdNotes ? kHoldFraction : null,
        sustainGroupOf: sustainGroupOf,
        chords: _sessionChords,
      );
      _wait = wait;
      _ownWait = wait;
      if (range != null) _tally = WaitTally();
      _verdictSub = wait.verdicts.listen(_onVerdict);
      _releasesSub = wait.releases.listen(_onHoldRelease);
      wait.onStepChanged = _onStepChanged;
      _paintStep();
      _syncGhostExpected();
    } else if (followStudent) {
      _follower = StudentFollower(
        FollowGroup.fromEvents(sessionTrack.events, staves: hand.studentStaves),
      );
    } else {
      final rt = RealtimeSession.forStaves(
        sessionTrack,
        staves: hand.studentStaves,
        speed: scheduler.speed,
        windowOkMs: rhythmToleranceMs,
        windowMaxMs: rhythmToleranceMs * 2,
        adaptiveWindow: adaptiveWindow,
        forgiveSounding: forgiveSounding,
        // Com a escada, a nota do app fora da janela do compasso que repete não
        // é erro dele (ver `RealtimeSession.forStaves`).
        absorbAppNotes: rewindOnError,
        chords: _sessionChords,
      );
      _rt = rt;
      _verdictSub = rt.verdicts.listen(_onVerdict);
    }
  }

  late final VoidCallback _diagOffState;

  /// O que a prática sabe agora, para o relatório de bug: as notas que
  /// soam na posição atual, as que esperam o aluno e os placares.
  Map<String, Object?> _diagSnapshot() {
    final pos = scheduler.positionMs;
    return {
      'modo': mode.name,
      'pausada': _paused,
      'posicaoMs': double.parse(pos.toStringAsFixed(1)),
      'notasTocando': [
        for (final e in _track.events)
          if (e.onMs <= pos && pos < e.offMs) e.id,
      ],
      'notasEmEspera': _expectedIds,
      'acertos': state.correctCount,
      'erros': state.wrongCount,
      'teclasErradasApertadas': state.wrongPitches.toList(),
      'segurasCedo': _earlyReleases,
    };
  }

  final PracticeMode mode;

  /// Notas com duração (ND00): no modo espera, o passo só fecha quando a nota
  /// fica segurada pela cápsula ([kHoldFraction] da duração). A música anda
  /// enquanto o aluno segura, e a soltura cedo volta ao começo da nota, sem
  /// erro. Desligada, o modo espera é o de sempre.
  final bool holdNotes;

  /// EX23: no modo espera, as notas do mesmo grupo (o tempo, o compasso) seguem
  /// presas até ele acabar. Ver [WaitModeSession.sustainGroupOf].
  final int Function(double onMs)? sustainGroupOf;

  /// As exigências de acorde da rodada (AC05, tocar pela cifra): um passo a
  /// mais no modo espera, e uma janela por ataque no tempo real (AC05b), em cada
  /// ataque de cifra. As que caem fora do intervalo ou num salto dele ficam de
  /// fora ([_sessionChords]).
  final List<ChordDemand> chordDemands;

  /// Soltaram-se cedo as notas com duração desta sessão (ver [holdNotes]).
  int _earlyReleases = 0;
  int get earlyReleases => _earlyReleases;

  /// Solturas cedo da sessão de espera, para a tela que anima a cápsula (ND08).
  Stream<HoldRelease> get holdReleases =>
      _wait?.releases ?? const Stream<HoldRelease>.empty();

  /// Converte a altura que chegou do teclado na **escrita** (a da partitura):
  /// com a música transposta, o teclado pode mandar a soada (fase Q,
  /// `PitchFrame.writtenFromReceived`). O treino todo compara escrita com
  /// escrita. Chamada a cada nota, então vale o teclado e o tom de agora.
  final int Function(int received) writtenFromReceived;

  static int _samePitch(int pitch) => pitch;

  /// Q07: vê, a cada nota errada, se o teclado inteiro está deslocado (o
  /// TRANSPOSE errado). Cada nota errada leva as distâncias às esperadas;
  /// cada acerto zera a conta. `null` = não vigia.
  final ShiftDetector? shiftDetector;

  /// Chamado com a distância `d` (tocada − esperada, em altura escrita)
  /// quando [shiftDetector] dispara.
  final void Function(int d)? onShift;

  /// Cores da nota certa e do pulso de nota errada (configuráveis em
  /// Cores); mutáveis para o host trocar no meio do treino. Valem para o
  /// próximo veredito.
  Color correctColor;
  Color wrongColor;

  /// Tempo real: o fade da nota tocada (certa, adiantada ou atrasada), do
  /// toque até apagar. O treino de leitura usa ~1 s, o mesmo fade da marca do
  /// player (`ScorePlayer.cueFade`).
  final Duration timedHitRelease;

  /// A curva desse fade (o treino de leitura usa a linear, como a marca).
  final Curve timedHitCurve;

  /// Modo espera: cor das notas do passo pendente (a camada do meio, ver
  /// [_paintStep]). Trocar recolore o passo atual na hora.
  Color get pendingColor => _pendingColor;
  Color _pendingColor;
  set pendingColor(Color value) {
    if (value == _pendingColor) return;
    _pendingColor = value;
    controller.setColors({for (final id in _expectedIds) id: value});
  }

  /// Compasso (ocorrência, índice de `ScoreTimeline.measures`) em `ms`
  /// musicais — para o [report]. `null`: tudo cai no compasso 0.
  final int Function(double ms)? measureIndexAt;

  /// Passagem (`MeasureInfo.pass`) de uma ocorrência — para o resumo dizer
  /// "2ª vez". `null`: sempre 1.
  final int Function(int measureIndex)? passOf;
  final PerformanceTrack _track;

  /// Tempo real: a margem (ms, no andamento original) para a nota contar
  /// como certa; até o dobro dela é "fora do tempo", além disso, perdida.
  /// Em ms musicais, então afrouxa junto com o andamento.
  final double rhythmToleranceMs;

  /// Tempo real: as opções do T10 para passagens rápidas e longas
  /// ([RealtimeSession.adaptiveWindow], [RealtimeSession.forgiveSounding]).
  /// Desligadas, a avaliação é a de sempre.
  final bool adaptiveWindow;
  final bool forgiveSounding;

  final MidiInputService _midiInput;
  final ScoreAudioScheduler scheduler;

  /// O relógio do app (CT05b): arma os timers da escada (o aviso, o tique da
  /// avaliação e o da cápsula) e mede a escuta do erro. O tempo da música é o do
  /// agendador ([scheduler]), não este.
  final AppClock clock;
  final ScoreCubit controller;
  final Hand hand;

  /// Nota fantasma (G05): cada tecla errada apertada vira uma cabeça de nota
  /// na pauta, na coluna do passo atual. `null` desliga.
  final GhostCubit? ghosts;

  /// Latência de entrada+saída calibrada (T04), em ms: descontada do carimbo
  /// de cada tecla antes de chegar à sessão.
  final double inputLatencyMs;

  /// Chamado quando o loop A-B recomeça (o aluno terminou o trecho): o host
  /// leva o `ScorePlayer` para `startMs` (o agendador já foi reposto aqui).
  final void Function(double startMs)? onLoopRestart;

  /// Intervalo de passagem única (J04): tocar `[startMs, endMs)` uma vez,
  /// parar sozinho no fim e entregar um [stageResult]. Mutuamente exclusivo
  /// com o loop ([setLoop] com `range` é erro de programação). `null` é o
  /// modo livre de hoje (sem fim próprio).
  final ({double startMs, double endMs})? range;

  /// Saltos dentro de [range] (J08): intervalos que o agendador pula e as
  /// sessões nem avaliam (casas descartadas, voltas). Vazio sem saltos.
  final List<({double startMs, double endMs})> rangeJumps;

  /// Chamado uma vez, quando o intervalo termina por conta própria (não num
  /// `stop` no meio — esse a tela trata como tentativa abandonada).
  final void Function()? onRangeDone;

  /// Chamado a cada salto de caminho com o destino (o host leva o
  /// `ScorePlayer` para lá, como em [onLoopRestart]).
  final void Function(double toMs)? onRangeJump;

  /// Modo espera: chamado a cada troca do freio com o instante (ms musicais)
  /// da nota pendente — `null` ao parar. O host repassa a
  /// `ScorePlayer.waitTarget`, que conclui a virada de página sem esperar o
  /// relógio (que fica parado no freio).
  final void Function(double? onMs)? onWaitTarget;

  /// A volta na hora (LP24.2, escada LP25): na passagem única ([range]), o
  /// compasso com erro (nota errada, perdida ou fora do tempo no tempo real;
  /// tecla errada no modo espera) para **no instante do erro**, sem esperar o
  /// fim dele, e repete numa escada (só notas, depois
  /// os andamentos de [repeatSpeeds] até o da rodada), com aviso e contagem entre
  /// os degraus que sobem ([repeat]). Pede [measureSpanOf] e [measureIndexAt].
  /// Desligada, nada muda.
  final bool rewindOnError;

  /// O instante musical (ms do timemap) do começo e do fim de uma ocorrência
  /// de compasso (`MeasureInfo.startMs`/`endMs`), para a volta na hora.
  final ({double startMs, double endMs}) Function(int measureIndex)?
  measureSpanOf;

  /// Chamado a cada volta na hora (o aviso, que segura a música) com o compasso
  /// e o instante do começo dele: o host leva o `ScorePlayer` para lá (como em
  /// [onLoopRestart]). A repetição começa depois do aviso ([repeatNoticeDuration]).
  final void Function(int measureIndex, double startMs)? onRewind;

  /// A escada de repetição (LP25): os andamentos menores que o da rodada, em
  /// fração do escrito (o último degrau é o da rodada). Vazio: só o degrau "só
  /// notas" e o da rodada. Só vale com [rewindOnError].
  final List<double> repeatSpeeds;

  /// A volta sem o degrau "só notas" (EC01, o Eco): a escada começa no andamento
  /// menor de [repeatSpeeds] (ou no da rodada) e não passa pelo modo espera. Só
  /// faz diferença no tempo real; na etapa só notas a escada continua `[só notas]`.
  final bool repeatWithoutWait;

  /// A volta a um trecho (EC02, o Eco): para o compasso que errou [measure],
  /// devolve o trecho que repete (do começo do compasso `first` ao fim do `last`,
  /// índices de `ScoreTimeline.measures`, com `first <= measure <= last`). Vale
  /// nos degraus de andamento; o degrau "só notas" segue só o compasso que errou.
  /// `null` (ou sem o parâmetro) é o próprio compasso, como antes. Só vale com
  /// [rewindOnError].
  final ({int first, int last})? Function(int measure)? repeatSpanOf;

  /// Se o trecho de [repeatSpanOf] vale também no degrau "só notas" (o Hanon que
  /// volta mais de um compasso, issue 51 do aprendizado). `false` (o Eco): o
  /// "só notas" segue só o compasso que errou.
  final bool repeatSpanOnWait;

  /// Quanto tempo o aviso ("Errou" ou "Acertou") fica antes de o compasso repetir.
  final Duration repeatNoticeDuration;

  /// A escuta do erro (o Eco): depois do aviso "Errou", o host toca o que o
  /// aluno tocou e o que era para tocar, e o degrau só começa quando o `Future`
  /// completa. Durante a escuta a tecla é ignorada, como no aviso, e a tela lê a
  /// fase em [RepeatStatus.listen] (o host a atualiza por [RepeatMiss.setPhase]).
  /// Sem ele, nada muda. Não vale no "Acertou".
  final Future<void> Function(RepeatMiss miss)? onMissReplay;

  final MeasureRewinds _rewindBook = MeasureRewinds();

  /// A escada do compasso que repete agora (`null` quando não repete).
  RepeatLadder? _ladder;

  /// O compasso que a escada repete (o que errou).
  int _repeatMeasure = 0;

  /// O trecho que os degraus de andamento repetem, do começo do primeiro
  /// compasso ([_repeatFirst]) ao fim do último ([_repeatLast]). Sem
  /// [repeatSpanOf] é o próprio [_repeatMeasure].
  int _repeatFirst = 0;
  int _repeatLast = 0;

  /// Aviso ou contagem em curso: a tecla não conta (como na pausa), menos a
  /// soltura, que segue para a sessão para não deixar nota presa.
  bool _repeatHold = false;

  /// O último degrau abriu o portão do compasso seguinte antes do veredito
  /// (issue 26): ao acabar a escada, a música não volta com `seek`.
  bool _gateAhead = false;

  /// O [_repeatHold] é a contagem de um degrau de tempo real (não o aviso): a
  /// tecla adiantada, dentro da janela da primeira nota, ainda vale.
  bool _countInHold = false;

  /// A contagem de [recount] está correndo.
  bool _recounting = false;

  /// Teclas aceitas na contagem: a soltura delas também segue para a sessão.
  final Set<int> _earlyPitches = {};

  /// O aviso da escada, até o compasso repetir, e a contagem que o degrau
  /// seguinte pede.
  AppTimer? _holdTimer;
  bool _holdCountIn = false;

  /// Um degrau esperou a retomada (a rodada estava pausada quando o aviso
  /// acabou): a contagem dele, para [resume].
  bool? _pendingRung;

  /// O aviso em curso é o de "Errou" (só ele tem escuta), a escuta em curso
  /// ([onMissReplay]) e a fase dela; [_replayRun] separa uma escuta da seguinte
  /// (uma parada no meio não deixa a antiga mexer no degrau novo).
  bool _holdMissed = false;
  bool _replaying = false;
  RepeatListen _listen = RepeatListen.none;
  int _replayRun = 0;

  /// As teclas aceitas desde o começo da tentativa do compasso (zera em
  /// [_beginRung]; fora da escada guarda as do compasso que toca, para o
  /// primeiro erro), com o compasso, o instante musical, o relógio de parede e
  /// se a música estava parada à espera (modo espera).
  final List<_KeyLog> _keyLog = [];

  final List<void Function(RepeatStatus? status)> _ouvintesDaEscada = [];

  /// Ouve a escada na mesma pilha da publicação (motor→motor, como o `addListener`
  /// de antes, sem passar pelo [stream]): chamado logo depois de [PracticeState.repeat]
  /// mudar, com o status novo (ou `null` ao acabar). O `ScoreRoundRunner` põe a faixa
  /// do compasso que repete por aqui. A tela não usa isto: escuta o [stream].
  void ouvirEscadaSincrona(void Function(RepeatStatus? status) ouvinte) =>
      _ouvintesDaEscada.add(ouvinte);

  /// O andamento da rodada (o último degrau da escada), lido na construção.
  late final double _baseSpeed;

  /// O trecho de sessões (o `rangeView` da passagem), para criar a sessão de
  /// modo espera do degrau "só notas" numa rodada de tempo real.
  late final PerformanceTrack _sessionTrack;

  /// A sessão de modo espera que a controladora criou para o degrau "só notas"
  /// numa rodada de tempo real (ou a da própria rodada, no modo espera).
  WaitModeSession? _ownWait;

  /// A assinatura dos veredictos da sessão criada para o degrau "só notas".
  StreamSubscription<NoteVerdict>? _ownWaitVerdictSub;

  /// O compasso do passo pendente do modo espera, para ver quando ele acaba.
  int? _pendingMeasure;

  /// Tempo real com a volta na hora: o primeiro compasso que ainda não está
  /// limpo (nota do aluno por tocar ou erro). O portão do agendador fica no
  /// fim dele (ver [_judgeRewind]); `null` depois do último do intervalo.
  int? _watchMeasure;

  /// Tempo real com a volta na hora: já há uma conferência agendada no fim
  /// da tarefa atual ([_queueJudge]).
  bool _judgeQueued = false;

  /// A sessão de espera volta ao começo do compasso porque o aluno errou
  /// ([_abandonStep]): a mudança de passo não pinta nem conta nada (o degrau
  /// refaz isso em [_beginRung]).
  bool _abandoning = false;

  bool _disposed = false;

  /// A volta na hora: quantas vezes cada compasso (ocorrência) voltou.
  Map<int, int> get rewinds => _rewindBook.counts;

  double? _loopStartMs;
  double? _loopEndMs;

  /// Contagem do modo espera na passagem única (J02): passos de primeira /
  /// passos concluídos. Só existe com `range` no modo espera.
  WaitTally? _tally;

  /// Passo do aluno que o [_tally] tem como pendente (`null` sem pendência
  /// contabilizada).
  int? _tallyStep;

  /// O intervalo terminou por conta própria ([onRangeDone] já foi chamado).
  bool _rangeDone = false;
  WaitModeSession? _wait;
  RealtimeSession? _rt;

  late final StreamSubscription<PlayedNote> _noteSub;
  late final StreamSubscription<SustainChange> _sustainSub;
  StreamSubscription<NoteVerdict>? _verdictSub;
  StreamSubscription<HoldRelease>? _releasesSub;

  /// O freio está no fim da cápsula de um passo segurado (e não no `onMs`).
  /// Serve para voltar ao `onMs` quando a soltura cedo desarma a cápsula.
  bool _holdBraked = false;

  /// Relógio da cápsula (ND02): leva o tempo musical à sessão enquanto o aluno
  /// segura, para ela fechar o passo no fim da cápsula (ver [_tickHold]).
  AppTimer? _noteHoldTimer;

  /// A gravação da execução (EX07): cada tecla e cada movimento do pedal, em
  /// ms musicais, para os medidores. Não toca a conferência.
  final PerformanceCapture _capture = PerformanceCapture();
  PerformanceCapture get capture => _capture;

  /// Índice, na [_capture], da última tecla apertada de cada altura. O
  /// veredito de uma nota é dessa tecla (no tempo real, na hora; no modo
  /// espera, quando o acorde fecha, e a última apertada da altura é a que
  /// fechou).
  final Map<int, int> _lastPlayedIndex = {};

  /// As notas que a conferência deu como certas ou fora do tempo: a escrita e
  /// o índice da tocada na [_capture].
  final List<({SoundEvent written, int index})> _matchedPairs = [];

  Map<(String, int), SoundEvent>? _eventsByIdPitch;

  /// Os pares da conferência, com a nota tocada já com o fim (EX07, item 2).
  List<MatchedNote> get matches => [
    for (final pair in _matchedPairs)
      MatchedNote(written: pair.written, played: _capture.noteAt(pair.index)),
  ];

  SoundEvent? _eventAt(String id, int pitch) {
    final map = _eventsByIdPitch ??= {
      for (final e in _track.events)
        if (!e.ornament) (e.id, e.pitch): e,
    };
    return map[(id, pitch)];
  }

  AppTimer? _tickTimer;

  /// Pausa da rodada (ver [pause]): o agendador parado e as teclas ignoradas.
  bool _paused = false;
  bool get paused => _paused;

  /// Publica uma mudança do [PracticeState]: a tela recebe pelo `stream`, e os
  /// ouvintes síncronos da escada ([ouvirEscadaSincrona]) recebem na mesma pilha,
  /// como o `ValueNotifier` de antes. Depois do `close`, não há o que avisar.
  void _emitir(PracticeState next) {
    if (isClosed) return;
    final antes = state.repeat;
    emit(next);
    if (identical(antes, next.repeat)) return;
    for (final ouvinte in List.of(_ouvintesDaEscada)) {
      ouvinte(next.repeat);
    }
  }

  /// Acertos e total avaliado **até agora**, na mesma conta de
  /// [stageResult] (U05): modo espera com intervalo = passos de primeira /
  /// passos concluídos; tempo real = `correct` / avaliadas. Incremental,
  /// para não refazer o resumo a cada veredito. Sem resultado (modo espera
  /// sem intervalo): fica em 0/0. Vai no [state] (`liveScore`).
  void _liveAdd({required bool hit}) {
    final now = state.liveScore;
    _emitir(
      state.copyWith(
        liveScore: (hits: now.hits + (hit ? 1 : 0), total: now.total + 1),
      ),
    );
  }

  void _liveFromTally() {
    final tally = _tally;
    if (tally == null) return;
    _emitir(
      state.copyWith(liveScore: (hits: tally.firstTry, total: tally.done)),
    );
  }

  /// Passo pendente do aluno (para a UI mostrar progresso); `null` quando a
  /// sessão acabou. É síncrono: o motorista do aluno virtual lê o `state` na
  /// hora, e a tela escuta o `stream`.
  StateStreamable<PracticeStep?> get currentStep => _wait ?? _noStep;
  static final _SemPasso _noStep = _SemPasso();

  /// As teclas erradas e a escada como `StateStreamable`s estáveis (a mesma
  /// instância a cada chamada): o teclado desenhado (`MidiMonitorPanel.wrong`) e
  /// a camada da escada (`ExerciseRepeatLayer.status`).
  late final PracticeField<Set<int>> wrongView = PracticeField(
    this,
    (s) => s.wrongPitches,
  );
  late final PracticeField<RepeatStatus?> repeatView = PracticeField(
    this,
    (s) => s.repeat,
  );

  bool get done => _wait?.done ?? false;

  /// Modo espera: arma o freio no primeiro passo. Tempo real: sem freio, a
  /// música anda. Nos dois, filtra o agendador para a mão do app (vazio em
  /// [Hand.ambas] — o app não toca nada) e começa em [fromMs].
  ///
  /// [fromMs] começa no meio da peça (loop A-B); [countIn] antecede com 1
  /// compasso de cliques (T04). Com [range], começa em `range.startMs` e o
  /// teto de áudio vai para `range.endMs`.
  void start({double fromMs = 0, bool countIn = false}) {
    _cancelRepeat();
    scheduler.setStaves(hand.appStaves);
    scheduler.setGate(null);
    final range = this.range;
    final wait = _wait;
    if (wait != null) {
      if (range != null) {
        wait.resetTo(range.startMs);
        // Sem nenhum passo no trecho (mão só com pausa): a sessão já nasce
        // sem passo e não avisa mudança nenhuma — encerra aqui, senão a
        // etapa tocaria sozinha e ficaria sem resumo.
        final first = wait.state;
        if (first == null || first.onMs >= range.endMs) {
          _finishRange();
          return;
        }
        _armBrake(wait.state);
        scheduler.setStopAt(range.endMs - kRangeBoundaryToleranceMs);
        scheduler.setJumps(rangeJumps);
        scheduler.onJump = onRangeJump;
      } else {
        if (fromMs > 0) wait.resetTo(fromMs);
        _armBrake(wait.state);
      }
    } else if (followStudent) {
      _startFollow(range!.startMs);
    } else {
      final startMs = range?.startMs ?? fromMs;
      _resetTimed(startMs, untilMs: _loopEndMs ?? range?.endMs);
      if (rewindOnError) {
        _watchMeasure = _measureAt(startMs);
        _judgeRewind(startMs);
      }
      scheduler.setBrake(null);
      if (range != null) {
        scheduler.setStopAt(range.endMs - kRangeBoundaryToleranceMs);
        scheduler.setJumps(rangeJumps);
        scheduler.onJump = onRangeJump;
      }
      _lastPositionMs = startMs;
      _tickTimer ??= clock.periodic(
        const Duration(milliseconds: 30),
        (_) => _tick(),
      );
    }
    // Intervalo sem passo/evento (só pausa): o reset acima já terminou.
    if (_rangeDone) return;
    if (holdNotes) _startHoldClock();
    scheduler.play(
      range == null ? fromMs : range.startMs - kRangeBoundaryToleranceMs,
      countIn: countIn,
    );
    if (followStudent) _followStart = _countInEnd();
  }

  /// Quando a contagem acaba, no relógio do motor: a gravação de quem segue o
  /// aluno começa ali, para a primeira nota cair no começo escrito (e o "ouvir
  /// o que toquei" não abrir em silêncio).
  double _countInEnd() {
    final now = scheduler.engine.nowSeconds;
    final left = range!.startMs - scheduler.musicalAtDevice(now);
    return now + (left > 0 ? left / 1000 / _baseSpeed : 0);
  }

  /// Loop A-B no treino (T04). Espera: ao passar o último passo de
  /// `[startMs, endMs)` a sessão recomeça em `startMs` (o agendador é
  /// reposto) e o host é avisado por [onLoopRestart]. Tempo real: o agendador
  /// dá as voltas; a cada volta o que faltou vira `missed` e a avaliação
  /// recomeça. [clearLoop] desliga.
  void setLoop(double startMs, double endMs) {
    assert(
      range == null,
      'loop e passagem única (range) são mutuamente exclusivos',
    );
    _loopStartMs = startMs;
    _loopEndMs = endMs;
    final wait = _wait;
    if (wait != null) {
      final step = wait.state;
      if (step == null || step.onMs >= endMs) _restartLoop();
    } else {
      _resetTimed(startMs, untilMs: endMs);
    }
  }

  void clearLoop() {
    _loopStartMs = null;
    _loopEndMs = null;
    if (_timed) _resetTimed(_lastPositionMs);
  }

  /// Modo espera: arma (ou solta) o freio do agendador e avisa o host do
  /// instante da nota pendente ([onWaitTarget]).
  void _setBrake(double? onMs) {
    scheduler.setBrake(onMs);
    onWaitTarget?.call(onMs);
  }

  /// Até onde o freio vai com o passo [step]: o `onMs` do passo, ou o fim da
  /// nota quando o aluno a segura (o acompanhamento toca enquanto ele segura).
  /// O freio **não** fica no fim da cápsula: o passo fecha no tique do relógio
  /// dela (30 ms), e a música parada ali até o tique perdia 0 a 30 ms por nota,
  /// atrasando tudo em relação ao tempo real. O fim da nota fica depois da
  /// cápsula, então o freio só pega se o tique atrasar mais que o resto da nota.
  /// Com `range`, a nota não passa do fim do intervalo.
  double? _brakeTargetOf(PracticeStep? step) {
    final park = step?.holdParkMs;
    if (park == null) return step?.onMs;
    final range = this.range;
    if (range == null) return park;
    final limit = range.endMs - kRangeBoundaryToleranceMs;
    return park < limit ? park : limit;
  }

  /// Arma o freio no passo [step] (ver [_brakeTargetOf]). Anota a cápsula no
  /// `DiagLog` na primeira vez que o passo passa a ser segurado.
  void _armBrake(PracticeStep? step) {
    final held = step?.holdEndMs != null;
    if (held && !_holdBraked) {
      DiagLog.log(
        'segura',
        'passo ${step!.index} segurado até ${step.holdEndMs!.toStringAsFixed(1)}ms',
      );
    }
    _holdBraked = held;
    _setBrake(_brakeTargetOf(step));
  }

  bool _restarting = false;

  void _restartLoop() {
    final start = _loopStartMs;
    final wait = _wait;
    if (start == null || wait == null || _restarting) return;
    _restarting = true;
    scheduler.seek(start);
    wait.resetTo(start);
    _restarting = false;
    _armBrake(wait.state);
    onLoopRestart?.call(start);
  }

  /// Liga o relógio da cápsula (ND02) junto com a música. Fica fora de [start]
  /// para ela não passar do limite de linhas do `just qualidade`.
  void _startHoldClock() {
    _noteHoldTimer ??= clock.periodic(
      const Duration(milliseconds: 30),
      (_) => _tickHold(),
    );
  }

  /// O relógio da cápsula, a cada [_noteHoldTimer] (30 ms): leva a posição da
  /// música à sessão. Parado (pausa, aviso da escada, sem música rodando), nada
  /// anda, então não há o que medir.
  void _tickHold() {
    final wait = _wait;
    if (wait == null || _paused || _repeatHold || !scheduler.isRunning) return;
    var ms = scheduler.positionMs;
    // Com `range`, o freio para no fim do intervalo: uma nota que dura além dele
    // nunca chega ao fim da cápsula, e o passo não fecharia. No fim do intervalo
    // a cápsula é dada por cheia (a passagem acabou com a nota presa).
    final range = this.range;
    if (range != null &&
        wait.state?.holdEndMs != null &&
        ms >= range.endMs - kRangeBoundaryToleranceMs) {
      ms = double.infinity;
    }
    wait.tick(ms);
  }

  /// Teste: um tique do relógio da cápsula, sem esperar o [Timer].
  @visibleForTesting
  void debugTickHold() => _tickHold();

  /// Soltura cedo (ND00, decisão 6): a nota segurada voltou a faltar, então a
  /// música volta ao começo da nota e o freio vai para lá. Não é erro: nada
  /// entra em `hits`, `errors` nem no `WaitTally`.
  void _onHoldRelease(HoldRelease release) {
    _earlyReleases++;
    DiagLog.log(
      'segura',
      'soltou cedo passo=${release.stepIndex} tocada=${release.pitch} '
          'enchido=${(release.fraction * 100).round()}%',
    );
    scheduler.seek(release.onMs);
    _setBrake(release.onMs);
  }

  // -------------------------------------------------------------------------
  // Tempo real (T03)
  // -------------------------------------------------------------------------

  double _lastPositionMs = 0;

  /// Verdicts da sessão + o compasso de cada um, para o [report].
  final List<ReportEntry> _entries = [];

  /// O registro da rodada para o relatório detalhado (TC13), só de acréscimo.
  final List<LoggedVerdict> _verdictLog = [];
  final List<LoggedRung> _rungLog = [];

  /// O degrau que toca agora (o trecho que repete e a tentativa dele); `null`
  /// fora da escada. Os vereditos dentro do trecho levam a tentativa.
  ({int first, int last, int attempt})? _rungNow;

  /// Resumo do que foi avaliado até agora.
  PracticeReport get report => PracticeReport(_entries, speed: scheduler.speed);

  /// O registro inteiro da rodada (TC13): só cresce, nunca é cortado pela volta
  /// da escada (ao contrário do [report]).
  List<LoggedVerdict> get verdictLog => List.unmodifiable(_verdictLog);

  /// Os degraus da escada que começaram na rodada (TC13), na ordem. Também só
  /// cresce.
  List<LoggedRung> get rungLog => List.unmodifiable(_rungLog);

  /// `true` se já houve algum veredito (para decidir se vale mostrar o
  /// resumo).
  bool get hasVerdicts => _entries.isNotEmpty;

  /// Chamado ~a cada 30 ms no tempo real: dispara os `missed`, fecha a volta
  /// do loop quando a posição recua e sinaliza o fim da peça.
  bool get _timed => _rt != null && _wait == null;

  /// As cores do modo espera (nota esperada em azul, certa acesa até soltar a
  /// tecla) valem sempre que há uma sessão de espera: a rodada de modo espera
  /// e o degrau "só notas" da escada de repetição de uma rodada de tempo real,
  /// que mostra a nota a tocar como o "Notas na pauta".
  bool get _waitLook => _wait != null;

  void _resetTimed(double fromMs, {double? untilMs}) {
    _rt?.resetTo(fromMs, untilMs: untilMs);
  }

  void _tickTimed(double ms) {
    if (_timed) _rt?.tick(ms);
  }

  /// Folga (ms musicais) depois da qual um alvo sem toque vira `missed`.
  double get _slackMs {
    return _rt!.windowMaxMs;
  }

  /// O [_tick] de cada 30 ms, para os testes andarem o tempo real à mão.
  @visibleForTesting
  void debugTick() => _tick();

  void _tick() {
    if (followStudent) {
      if (!_paused && !_rangeDone && scheduler.isRunning) _tickFollow();
      return;
    }
    if (!_timed || !scheduler.isRunning) return;
    if (_recounting) _clearCountIn();
    final pos = scheduler.positionMs;
    final range = this.range;
    if (range != null) {
      if (rewindOnError) {
        _tickTimed(pos);
        if (_ladder != null) {
          _clearCountIn();
          // A escada decidiu o compasso (aviso ou fim) ou ainda o toca: o fim
          // da passagem só vale depois que ela acaba.
          if (_judgeRung(pos)) return;
          if (_ladder != null) return;
        } else if (_judgeRewind(pos)) {
          return;
        }
      }
      // Passagem única: a posição passa do fim + folga (o último toque
      // ainda pode casar), aí o que faltou vira `missed` e termina sozinho.
      if (pos >= range.endMs + _slackMs) {
        _tickTimed(range.endMs + _slackMs + 1);
        _finishRange();
      } else {
        _lastPositionMs = pos;
        if (!rewindOnError) _tickTimed(pos);
      }
      return;
    }
    final loopEnd = _loopEndMs;
    final loopStart = _loopStartMs;
    if (loopEnd != null && loopStart != null && pos < _lastPositionMs - 1) {
      // Voltou ao início do trecho: o que sobrou da volta anterior foi
      // perdido; começa a volta nova do zero.
      _tickTimed(loopEnd + _slackMs + 1);
      _resetTimed(loopStart, untilMs: loopEnd);
      _lastPositionMs = pos;
      return;
    }
    _lastPositionMs = pos;
    _tickTimed(pos);
    if (loopEnd == null && pos >= _track.durationMs) {
      _tickTimed(pos + _slackMs + 1);
      _tickTimer?.cancel();
      _tickTimer = null;
    }
  }

  /// Tempo real com a volta na hora (LP24.2b). O app não toca o compasso
  /// seguinte antes de o atual estar decidido: o portão do agendador
  /// ([ScoreAudioScheduler.setGate]) fica no fim do primeiro compasso que
  /// ainda não está limpo (com nota do aluno por tocar ou com erro). Assim,
  /// nada do compasso que vem depois sai ao motor antes da decisão.
  ///
  /// - Um compasso já limpo (o portão passou dele) que ganha erro, porque o
  ///   aluno errou no fim dele: volta já, pois o que vem depois pode ter
  ///   sido agendado.
  /// - O compasso do portão com erro volta **na hora**, no meio dele: a música
  ///   não espera o compasso acabar.
  /// - Um erro já no compasso seguinte, com nota deste ainda por decidir (a
  ///   atrasada, dentro da janela), espera essa nota: se ela se perder, quem
  ///   volta é este.
  /// - O compasso que está limpo (nenhuma nota por tocar, nenhum erro) abre o
  ///   portão para o seguinte.
  ///
  /// `true` se voltou.
  bool _judgeRewind(double pos) {
    final range = this.range;
    final rt = _rt;
    if (!rewindOnError || range == null || rt == null || _wait != null) {
      return false;
    }
    // Com a escada no ar (LP25), quem decide é o degrau dela (`_judgeRung`).
    if (_ladder != null) return false;
    final cursor = _watchMeasure;
    final back = _firstErrorMeasure(cursor);
    if (back != null) {
      _startRepeat(back);
      return true;
    }
    final next = _firstUnclear(cursor, rt);
    // Tudo antes de `next` está certo: com erro nele, a música para já.
    if (next != null && _rewindBook.hasError(next)) {
      _startRepeat(next);
      return true;
    }
    if (next != cursor) {
      DiagLog.log(
        'portao',
        'compasso ${cursor ?? 'fim'} -> ${next ?? 'fim'} '
            'em ${pos.toStringAsFixed(1)}ms',
      );
    }
    _watchMeasure = next;
    scheduler.setGate(next == null ? null : _gateOf(next));
    return false;
  }

  /// O compasso com erro mais antigo entre os que valem: antes de [cursor], se
  /// há um; `null` se nenhum.
  int? _firstErrorMeasure(int? cursor) {
    int? back;
    for (final m in _rewindBook.errorMeasures) {
      if ((cursor == null || m < cursor) && (back == null || m < back)) {
        back = m;
      }
    }
    return back;
  }

  /// O primeiro compasso, a partir de [cursor], que ainda não está limpo (com
  /// nota do aluno por tocar, ou com erro); `null` depois do último.
  int? _firstUnclear(int? cursor, RealtimeSession rt) {
    var next = cursor;
    while (next != null &&
        !_rewindBook.hasError(next) &&
        !rt.hasPendingIn(_measureStartMs(next), _measureEndMs(next))) {
      next = _measureAfter(next, _measureEndMs(next));
    }
    return next;
  }

  /// O portão do compasso [measure]: a fronteira do fim dele, menos a
  /// tolerância de [kRangeBoundaryToleranceMs]. O Verovio arredonda o começo
  /// do compasso seguinte: a nota da barra soa um pouco antes dela, e é do
  /// compasso seguinte.
  double _gateOf(int measure) =>
      _measureEndMs(measure) - kRangeBoundaryToleranceMs;

  /// Conferência da volta na hora logo depois de um veredito: no fim da
  /// tarefa atual, quando a entrega do veredito já terminou (a volta mexe no
  /// agendador e na avaliação, e não pode acontecer no meio de uma delas).
  void _queueJudge() {
    if (_judgeQueued) return;
    _judgeQueued = true;
    scheduleMicrotask(() {
      _judgeQueued = false;
      if (_disposed || _rangeDone || _paused || !scheduler.isRunning) return;
      if (_wait != null) {
        _judgeWait();
      } else if (_ladder == null) {
        _judgeRewind(scheduler.positionMs);
      } else {
        // O degrau certo se decide no tique (`_judgeRung`); o erro, já.
        final span = _rungSpan();
        if (_hasErrorIn(span.first, span.last)) _decideRung();
      }
    });
  }

  /// Modo espera (a rodada ou o degrau "só notas"): a tecla errada para a música
  /// na hora, sem esperar o resto do compasso.
  void _judgeWait() {
    final measure = _pendingMeasure;
    if (measure == null || !_rewindBook.hasError(measure)) return;
    if (_ladder != null) {
      final span = _rungSpan();
      if (measure < span.first || measure > span.last) return;
    }
    _abandonStep(measure);
    if (_ladder == null) {
      _startRepeat(measure);
    } else {
      _decideRung();
    }
  }

  /// O passo em que o aluno errou não vai fechar: conta como feito com erro, e a
  /// sessão já volta ao começo do [measure]. Assim a soltura das teclas, durante
  /// o aviso, não fecha o passo nem mexe no freio.
  void _abandonStep(int measure) {
    if (_tallyStep != null) {
      _tally?.stepDone();
      _tallyStep = null;
      _liveFromTally();
    }
    _abandoning = true;
    _wait?.resetTo(_measureStartMs(measure));
    _abandoning = false;
  }

  /// O começo do compasso [measure], preso ao começo do intervalo.
  double _measureStartMs(int measure) {
    final startMs = measureSpanOf!(measure).startMs;
    final rangeStart = range!.startMs;
    return startMs > rangeStart ? startMs : rangeStart;
  }

  /// O fim do compasso [measure], preso ao fim do intervalo.
  double _measureEndMs(int measure) {
    final endMs = measureSpanOf!(measure).endMs;
    final rangeEnd = range!.endMs;
    return endMs < rangeEnd ? endMs : rangeEnd;
  }

  /// O compasso que toca depois do que acaba em [endMs] (pulando os saltos
  /// de [rangeJumps]); `null` se o intervalo acabou.
  int? _measureAfter(int measure, double endMs) {
    var nextMs = endMs;
    for (final jump in rangeJumps) {
      if (jump.startMs <= nextMs + kRangeBoundaryToleranceMs &&
          nextMs < jump.endMs) {
        nextMs = jump.endMs;
      }
    }
    if (nextMs >= range!.endMs - kRangeBoundaryToleranceMs) return null;
    final next = measureIndexAt!(nextMs);
    return next > measure ? next : null;
  }

  /// A escada de repetição (LP25), no tempo real: o degrau acaba no primeiro
  /// erro, ou, certo, quando o fim do compasso já passou e as notas dele estão
  /// decididas. `true` se a
  /// escada segurou a música (aviso); `false` se ainda toca ou se acabou.
  bool _judgeRung(double pos) {
    final rt = _rt;
    if (rt == null || _wait != null || _ladder == null) return false;
    final span = _rungSpan();
    final start = _measureStartMs(span.first);
    final end = _measureEndMs(span.last);
    if (!_hasErrorIn(span.first, span.last) &&
        (pos < end || rt.hasPendingIn(start, end))) {
      return false;
    }
    return _decideRung();
  }

  /// O trecho que o degrau atual repete. No degrau "só notas" é o compasso que
  /// errou (a volta a um trecho não vale para ele, EC02), a não ser com
  /// [repeatSpanOnWait]; nos de andamento, o trecho de [_repeatFirst] a
  /// [_repeatLast]. Com a escada no ar.
  ({int first, int last}) _rungSpan() {
    if (_ladder!.current.isWait && !repeatSpanOnWait) {
      return (first: _repeatMeasure, last: _repeatMeasure);
    }
    return (first: _repeatFirst, last: _repeatLast);
  }

  /// Algum compasso de [first] a [last] tem erro na tentativa em curso.
  bool _hasErrorIn(int first, int last) =>
      _rewindBook.errorMeasures.any((m) => m >= first && m <= last);

  /// A escada de repetição, no modo espera: o compasso que repete acabou (o
  /// passo pendente já é de outro compasso). `true` se a escada segurou a
  /// música; `false` se o compasso seguiu (sem erro, ou a escada acabou).
  bool _measureEnded(int measure, int? next) {
    if (_ladder == null) {
      // Fora da escada, o primeiro erro do compasso que acaba a abre.
      if (!rewindOnError || !_rewindBook.hasError(measure)) return false;
      _startRepeat(measure);
      return true;
    }
    // O degrau acaba quando o pendente passa do fim do trecho que ele repete.
    final span = _rungSpan();
    if (measure < span.first || (next != null && next <= span.last)) {
      return false;
    }
    return _decideRung();
  }

  /// O degrau que acabou: o compasso saiu com erro (volta ao primeiro, com
  /// aviso) ou certo (sobe, com aviso e contagem; no último, a música segue).
  /// `true` se a escada segurou a música; `false` se acabou.
  bool _decideRung() {
    final ladder = _ladder!;
    final measure = _repeatMeasure;
    final span = _rungSpan();
    final clean = !_hasErrorIn(span.first, span.last);
    final outcome = clean ? ladder.passed() : ladder.missed();
    DiagLog.log(
      'volta',
      'compasso=$measure degrau=${ladder.index + 1}/${ladder.length} '
          'resultado=${clean ? 'certo' : 'errou'} '
          'aviso=${outcome.notice.name} '
          'proximo=${outcome.next == null ? 'fim' : ladder.current}',
    );
    if (outcome.finished) {
      _endRepeat();
      return false;
    }
    _hold(outcome.notice, countIn: outcome.countIn);
    return true;
  }

  /// A escada começa no [measure] (o primeiro erro dele, fora da escada): o
  /// aviso de "Errou" e, depois, o compasso repete no primeiro degrau.
  void _startRepeat(int measure) {
    final span = repeatSpanOf?.call(measure);
    assert(
      span == null || (span.first <= measure && measure <= span.last),
      'o trecho da volta tem de conter o compasso que errou',
    );
    _repeatFirst = span?.first ?? measure;
    _repeatLast = span?.last ?? measure;
    _ladder = RepeatLadder.of(
      top: mode == PracticeMode.realtime ? _baseSpeed : null,
      speeds: repeatSpeeds,
      wait: !repeatWithoutWait,
    );
    _repeatMeasure = measure;
    // O trecho aparece no log só quando é mais que o compasso que errou.
    final trecho = _repeatFirst == measure && _repeatLast == measure
        ? ''
        : ' trecho=$_repeatFirst-$_repeatLast';
    DiagLog.log(
      'volta',
      'compasso=$measure escada de ${_ladder!.length} degraus, '
          'do ${_ladder!.current}$trecho',
    );
    _hold(RepeatNotice.missed, countIn: false);
  }

  /// O aviso da escada: a música para no começo do trecho que repete (o
  /// compasso que errou, no degrau "só notas"), o host leva a partitura para lá
  /// ([onRewind]) e, depois de [repeatNoticeDuration], o degrau começa
  /// ([_beginRung]). Aqui o degrau seguinte já é o `current`.
  void _hold(RepeatNotice notice, {required bool countIn}) {
    final first = _rungSpan().first;
    final startMs = _measureStartMs(first);
    scheduler.pause();
    scheduler.seek(startMs - kRangeBoundaryToleranceMs);
    _gateAhead = false;
    _repeatHold = true;
    _countInHold = false;
    _holdMissed = notice == RepeatNotice.missed;
    // Com o aviso em 0 s, nada aparece: o degrau começa na hora.
    _publish(
      notice: repeatNoticeDuration == Duration.zero
          ? RepeatNotice.none
          : notice,
    );
    onRewind?.call(first, startMs);
    _holdCountIn = countIn;
    _holdTimer?.cancel();
    _holdTimer = clock.timer(repeatNoticeDuration, _endHold);
  }

  /// O aviso acabou: o degrau começa (ou espera a retomada, se pausada).
  void _endHold() {
    _holdTimer = null;
    if (onMissReplay != null && _holdMissed && !_disposed) {
      unawaited(_replayMiss());
      return;
    }
    _beginRung(countIn: _holdCountIn);
  }

  /// A escuta do erro: entrega o compasso ao host ([onMissReplay]) e espera;
  /// depois o degrau começa. Pausada, o degrau espera a retomada
  /// ([_beginRung]); parada ou descartada, nada mais acontece.
  Future<void> _replayMiss() async {
    final run = ++_replayRun;
    final measure = _repeatMeasure;
    final rung = _ladder?.current;
    final miss = RepeatMiss(
      measure: measure,
      startMs: _measureStartMs(measure),
      endMs: _measureEndMs(measure),
      speed: rung?.speed ?? _baseSpeed,
      played: _playedKeysOf(measure, rung?.speed ?? _baseSpeed),
      setPhase: (phase) {
        if (run != _replayRun || !_replaying) return;
        _listen = phase;
        _publish(notice: RepeatNotice.none);
      },
    );
    final inicio = clock.seconds;
    _replaying = true;
    _listen = RepeatListen.played;
    _publish(notice: RepeatNotice.none);
    try {
      await onMissReplay!(miss);
    } on Object catch (error) {
      // A escuta é um extra: falhar nela não pode travar o degrau.
      DiagLog.log('volta', 'compasso=$measure escuta falhou: $error');
    }
    if (run != _replayRun || _disposed) return;
    DiagLog.log(
      'volta',
      'compasso=$measure escuta: ${miss.played.length} teclas tocadas, '
          '${((clock.seconds - inicio) * 1000).floor()}ms',
    );
    _replaying = false;
    _listen = RepeatListen.none;
    _beginRung(countIn: _holdCountIn);
  }

  /// As teclas da tentativa do [measure], em ms de relógio. Tempo real: o
  /// instante musical menos o começo do compasso, no andamento [speed]. Modo
  /// espera (a música parada): o relógio de parede, com cada intervalo limitado
  /// a [kReplayMaxGapMs] para a escuta não demorar.
  List<RepeatKey> _playedKeysOf(int measure, double speed) {
    final keys = _keyLog.where((k) => k.measure == measure).toList();
    if (keys.isEmpty) return const [];
    final startMs = _measureStartMs(measure);
    final waiting = keys.first.waiting;
    final out = <RepeatKey>[];
    var offset = 0.0;
    var lastAt = keys.first.wallMs;
    for (final k in keys) {
      double on;
      double len;
      if (waiting) {
        offset += (k.wallMs - lastAt).clamp(0, kReplayMaxGapMs).toDouble();
        lastAt = k.wallMs;
        on = offset;
        len = k.heldWallMs;
      } else {
        on = ((k.musicalMs - startMs) / speed).clamp(0, double.infinity);
        len = k.heldMusicalMs / speed;
      }
      out.add(
        RepeatKey(
          pitch: k.pitch,
          velocity: k.velocity,
          offsetMs: on,
          durationMs: len.clamp(kReplayMinHoldMs, kReplayMaxGapMs).toDouble(),
        ),
      );
    }
    return out;
  }

  /// Os testes: o aviso acaba agora (como o `Timer` dele, sem esperar).
  @visibleForTesting
  void debugEndNotice() {
    if (_holdTimer == null) return;
    _holdTimer!.cancel();
    _endHold();
  }

  /// O compasso repete no degrau atual da escada: a sessão do degrau (espera ou
  /// tempo real), o andamento dele, e a contagem de um compasso antes, se o
  /// degrau sobe. Cada repetição conta em [rewinds].
  void _beginRung({required bool countIn}) {
    final ladder = _ladder;
    if (ladder == null || _disposed) return;
    // Pausada, o degrau espera a retomada (`resume`).
    if (_paused) {
      _pendingRung = countIn;
      return;
    }
    final measure = _repeatMeasure;
    final rung = ladder.current;
    final span = _rungSpan();
    final startMs = _measureStartMs(span.first);
    final endMs = _measureEndMs(span.last);
    final attempt = _rewindBook.rewind(measure, from: span.first);
    // `rewind` devolve 2 na primeira repetição; o registro conta 1.
    _logRung(measure, span, attempt - 1, ladder);
    _keyLog.clear();
    _dropAfter(measure);
    scheduler.setSpeed(rung.speed ?? _baseSpeed);
    // O degrau "só notas" não cobra tempo: sem o clique do metrônomo.
    scheduler.metronomeMuted = rung.isWait;
    // O compasso do degrau já "está pendente": se ele não tem nota do aluno
    // (pausa, nota ligada), o primeiro passo pendente já é de outro compasso e
    // o degrau acaba na hora (`_onRangeStep`). Com `null`, a escada nunca
    // decidia esse degrau e ficava pendurada (a música seguia sem voltar).
    _pendingMeasure = rung.isWait ? span.first : null;
    if (rung.isWait) {
      final wait = _waitSession();
      // Um degrau de espera fica com o freio (a música para no passo pendente);
      // o portão do tempo real não vale aqui.
      scheduler.setGate(null);
      _tally?.rewindTo(span.first);
      _wait = wait;
      // Pinta o passo do degrau do zero (a esperada em azul).
      _paintedStep = null;
      wait.resetTo(startMs);
      _paintStep();
    } else {
      _wait = null;
      // Saiu do "só notas": apaga o que ele deixou pintado.
      for (final ids in [..._litStep.values, ..._litDone.values]) {
        _releaseIds(ids, Duration.zero);
      }
      _clearExpected();
      _paintedStep = null;
      _litStep.clear();
      _litDone.clear();
      // No último degrau (o andamento da etapa), um compasso limpo segue direto:
      // o portão já fica no fim do compasso seguinte, como no tempo real normal,
      // e o áudio e o metrônomo dele são agendados antes do veredito. Com o
      // portão no fim deste compasso, o seguinte só era agendado depois do
      // veredito (e do `seek`), e a primeira batida dele saía atrasada pela
      // antecedência do agendador e pela latência de saída (issue 26). Com erro,
      // o `_hold` pausa e volta como sempre.
      final following = _measureAfter(span.last, endMs);
      _gateAhead = ladder.index == ladder.length - 1 && following != null;
      scheduler.setGate(_gateAhead ? _gateOf(following!) : _gateOf(span.last));
      _rt?.resetTo(startMs, untilMs: endMs);
      _lastPositionMs = startMs;
      _setBrake(null);
    }
    final withCount = countIn && scheduler.beats.isNotEmpty;
    DiagLog.log(
      'volta',
      'compasso=$measure degrau=${ladder.index + 1}/${ladder.length} '
          '${rung.isWait ? 'só notas' : '${(rung.speed! * 100).round()}%'} '
          'tentativa=${attempt - 1} contagem=$withCount '
          'em ${startMs.toStringAsFixed(1)}ms',
    );
    _repeatHold = withCount;
    _countInHold = withCount && !rung.isWait;
    _earlyPitches.clear();
    _publish(notice: RepeatNotice.none, countingIn: withCount);
    scheduler.play(startMs - kRangeBoundaryToleranceMs, countIn: withCount);
  }

  /// A escada acabou (o compasso saiu certo no degrau da etapa): a música segue
  /// a partir do compasso seguinte, no andamento da etapa, sem aviso.
  void _endRepeat() {
    final measure = _repeatMeasure;
    // A música segue do fim do trecho que o último degrau repetiu (o compasso,
    // só na escada de modo espera). Lido antes de a escada sair.
    final last = _rungSpan().last;
    final endMs = _measureEndMs(last);
    DiagLog.log('volta', 'compasso=$measure certo: a escada acabou');
    _cancelRepeat();
    scheduler.setSpeed(_baseSpeed);
    if (mode != PracticeMode.realtime) return;
    // Tempo real: o agendador não passou do portão do compasso, e o que vem
    // depois dele ainda não foi agendado. Volta ao fim do compasso e segue.
    // A nota do fim do compasso (dentro da tolerância) já foi decidida: o que
    // volta a ser esperado começa no fim exato.
    final rt = _rt;
    if (rt != null) {
      // A tecla da primeira nota do compasso seguinte, tocada um pouco antes do
      // fim do degrau, vale para ela (`keepEarly`, issue 35).
      rt.resetTo(
        endMs + kRangeBoundaryToleranceMs,
        untilMs: range!.endMs,
        keepEarly: true,
      );
    }
    _lastPositionMs = endMs;
    _watchMeasure = _measureAfter(last, endMs);
    final next = _watchMeasure;
    scheduler.setGate(next == null ? null : _gateOf(next));
    // Com o portão adiantado (`_gateAhead`) a música já segue tocando o compasso
    // seguinte: voltar com o `seek` o reagendaria e atrasaria a batida.
    final ahead = _gateAhead;
    _gateAhead = false;
    if (!ahead) scheduler.seek(endMs - kRangeBoundaryToleranceMs);
  }

  /// A sessão de modo espera do degrau "só notas": a da própria rodada no modo
  /// espera; numa rodada de tempo real, uma criada na primeira vez.
  WaitModeSession _waitSession() {
    final own = _ownWait;
    if (own != null) return own;
    final created = WaitModeSession.forStaves(
      _sessionTrack,
      staves: hand.studentStaves,
      chords: _sessionChords,
    );
    _ownWait = created;
    created.onStepChanged = _onStepChanged;
    _ownWaitVerdictSub = created.verdicts.listen(_onVerdict);
    return created;
  }

  /// Publica o estado da escada para a tela ([repeat]).
  void _publish({required RepeatNotice notice, bool countingIn = false}) {
    final ladder = _ladder;
    if (ladder == null) {
      _emitir(state.copyWith(semRepeat: true));
      return;
    }
    _emitir(
      state.copyWith(
        repeat: RepeatStatus(
          measure: _repeatMeasure,
          rung: ladder.current,
          rungIndex: ladder.index,
          rungCount: ladder.length,
          notice: notice,
          countingIn: countingIn,
          listen: _listen,
        ),
      ),
    );
  }

  /// A contagem da escada acabou: a tecla volta a contar.
  void _clearCountIn() {
    if (!_repeatHold || scheduler.isCountingIn) return;
    _recounting = false;
    _repeatHold = false;
    _publish(notice: RepeatNotice.none);
  }

  /// Grava o degrau que começou no registro da rodada (TC13) e o põe como o
  /// degrau em curso, para os vereditos do trecho levarem a tentativa. [attempt]
  /// é a repetição: 1 na primeira.
  void _logRung(
    int measure,
    ({int first, int last}) span,
    int attempt,
    RepeatLadder ladder,
  ) {
    _rungNow = (first: span.first, last: span.last, attempt: attempt);
    _rungLog.add(
      LoggedRung(
        measure: measure,
        first: span.first,
        last: span.last,
        attempt: attempt,
        rungIndex: ladder.index,
        rungCount: ladder.length,
        speed: ladder.current.speed,
      ),
    );
  }

  /// A tentativa da escada que vale para o compasso [index]: 0 fora dela.
  int _attemptAt(int index) {
    final now = _rungNow;
    if (now == null || index < now.first || index > now.last) return 0;
    return now.attempt;
  }

  /// Solta a escada (parar, ou a rodada acabou): sem aviso pendente.
  void _cancelRepeat() {
    _holdTimer?.cancel();
    _holdTimer = null;
    _replaying = false;
    _listen = RepeatListen.none;
    _replayRun++;
    _ladder = null;
    _rungNow = null;
    scheduler.metronomeMuted = false;
    _repeatHold = false;
    _countInHold = false;
    _earlyPitches.clear();
    _pendingRung = null;
    _emitir(state.copyWith(semRepeat: true));
  }

  /// A volta ao compasso [measure]: o que foi avaliado depois dele (na folga
  /// depois da barra) vai ser tocado de novo e sai do resumo.
  void _dropAfter(int measure) {
    _entries.removeWhere((e) => e.measureIndex > measure);
    _wrongMarks.removeWhere((m) => m.measureIndex > measure);
    if (_wait == null) {
      final now = report;
      _emitir(state.copyWith(liveScore: (hits: now.correct, total: now.total)));
    }
  }

  /// Fecha a avaliação (o que faltava vira `missed`) — chamar ao terminar ou
  /// parar, antes de ler [report].
  void finish() {
    if (followStudent) {
      if (!_rangeDone) _settleFollow();
      return;
    }
    if (!_timed) return;
    final end = _loopEndMs ?? range?.endMs ?? _track.durationMs;
    final pos = scheduler.positionMs;
    // Só o que já devia ter soado conta como perdido ao parar no meio.
    _tickTimed(pos >= end ? end + _slackMs + 1 : pos);
  }

  /// O intervalo terminou por conta própria: silencia, solta tudo e avisa o
  /// host uma vez. O [stageResult] continua válido depois daqui.
  void _finishRange() {
    if (_rangeDone) return;
    _rangeDone = true;
    stop();
    onRangeDone?.call();
  }

  /// Modo espera com intervalo: para cada passo concluído, na ordem, se saiu de
  /// primeira (nenhuma tecla errada enquanto ele estava pendente). Vazio fora
  /// dele.
  List<bool> get waitFirstTries => _tally?.steps ?? const [];

  /// Resultado da passagem única — válido depois do fim do intervalo ou de
  /// [finish()]. Parar no meio (`stop` antes do fim) dá o parcial avaliado
  /// até ali (`null` se nada foi avaliado ainda); sem [range], `null`.
  StageResult? get stageResult {
    final range = this.range;
    if (range == null) return null;
    final tally = _tally;
    if (tally != null) {
      final result = tally.result();
      if (result.total > 0) return result.withRewinds(rewinds);
      if (!_rangeDone) return null;
      return StageResult(
        hits: 0,
        total: 0,
        badMeasures: const {},
        nothingToPlay: true,
      );
    }
    if (hasVerdicts || _rangeDone) {
      return StageResult.fromReport(report).withRewinds(rewinds);
    }
    return null;
  }

  /// Conta de novo e segue de [ms], o começo de um compasso (JZ08, o clique que
  /// virou): um compasso de cliques, e a avaliação volta a valer dali. O que já
  /// foi avaliado antes fica. Só no tempo real, fora da escada de repetição e
  /// com a rodada andando; senão, não faz nada.
  void recount(double ms) {
    final rt = _rt;
    if (rt == null || _wait != null || _ladder != null) return;
    if (_paused || _rangeDone) return;
    // O que ficou para trás sem toque é perdido antes de a sessão voltar.
    _tickTimed(ms + _slackMs - kRangeBoundaryToleranceMs);
    final startMs = ms - kRangeBoundaryToleranceMs;
    final measure = _measureAt(ms);
    rt.resetTo(ms, untilMs: range?.endMs);
    _dropAfter(measure - 1);
    _lastPositionMs = ms;
    _recounting = true;
    _repeatHold = true;
    _countInHold = true;
    _earlyPitches.clear();
    DiagLog.log('volta', 'contagem de novo em ${ms.toStringAsFixed(1)}ms');
    scheduler.play(startMs, countIn: scheduler.beats.isNotEmpty);
  }

  /// Para na posição atual, sem encerrar a sessão: o agendador silencia e a
  /// avaliação não anda, e as teclas tocadas até [resume] não contam.
  void pause() {
    if (_paused) return;
    _paused = true;
    _pausedAt = scheduler.engine.nowSeconds;
    scheduler.pause();
  }

  /// Retoma da posição em que [pause] parou.
  void resume() {
    if (!_paused) return;
    _paused = false;
    if (_rangeDone) return;
    if (followStudent) {
      _followPaused += scheduler.engine.nowSeconds - _pausedAt;
      _followActivity = clock.seconds;
    }
    // Um degrau da escada que ficou esperando a pausa começa agora.
    final pending = _pendingRung;
    if (pending != null) {
      _pendingRung = null;
      _beginRung(countIn: pending);
      return;
    }
    // O aviso da escada corre: o fim dele é que começa o degrau.
    // A escuta do erro também corre: o fim dela é que começa o degrau.
    if (_holdTimer != null || _replaying) return;
    scheduler.play(scheduler.positionMs);
  }

  /// Solta o freio/filtro e para o agendador — volta ao comportamento
  /// normal de playback.
  void stop() {
    _recounting = false;
    _tickTimer?.cancel();
    _tickTimer = null;
    _noteHoldTimer?.cancel();
    _noteHoldTimer = null;
    _cancelRepeat();
    scheduler.setGate(null);
    if (_wait != null) {
      _setBrake(null);
    } else {
      scheduler.setBrake(null);
    }
    scheduler.setStaves(null);
    scheduler.clearStopAt();
    scheduler.clearJumps();
    scheduler.onJump = null;
    scheduler.pause();
    if (followStudent) {
      scheduler.countInOnly = false;
      onWaitTarget?.call(null);
    }
    controller.releaseAll();
    _clearExpected();
    _paintedStep = null;
    _litStep.clear();
    _litDone.clear();
    ghosts?.clear();
    _emitir(state.copyWith(wrongPitches: const <int>{}));
  }

  void _onNote(PlayedNote note) {
    DiagLog.log(
      'nota',
      '${note.on ? 'on ' : 'off'} tocada=${note.pitch} vel=${note.velocity} '
          'canal=${note.channel} t=${note.atSeconds.toStringAsFixed(4)}s '
          'pos=${scheduler.positionMs.toStringAsFixed(1)}ms'
          '${_paused ? ' (pausada, ignorada)' : ''}',
    );
    // Uma conversão só, no topo: daqui para baixo tudo é altura escrita.
    final pitch = writtenFromReceived(note.pitch);
    if (followStudent && note.on && _ignoresAtCountIn(pitch)) return;
    // Com notas com duração, o relógio da sessão anda até agora antes de
    // qualquer tecla, solta ou apertada: a soltura cedo mede a cápsula pelo
    // último tique, e sem um tique ele ficaria em -infinito (ND01, pendência 2).
    // Pausada, a posição está parada, e o tique só põe o relógio no lugar.
    if (holdNotes) _wait?.tick(scheduler.positionMs);
    // A contagem da escada acabou entre dois ticks: a tecla já conta (senão a
    // primeira nota do compasso, tocada junto do clique, se perdia).
    if (_repeatHold && scheduler.isRunning) _clearCountIn();
    // A escuta do erro (Eco): a soltura fecha a duração da tecla logada, mesmo
    // no aviso (a tecla que errou ainda pode estar apertada).
    if (!note.on) _logKeyOff(pitch, note);
    // Pausada ou no aviso da escada: a tecla não conta, nem como erro nem como
    // acerto. A soltura chega à sessão de espera, para não deixar a nota presa.
    if (_paused || _repeatHold) {
      if (!_acceptsEarly(note, pitch)) {
        if (!note.on) {
          _wait?.noteOff(pitch);
          _apagaTecla(pitch);
        }
        return;
      }
    }
    // A mesma hora musical para a gravação e para o tempo real (EX07).
    final musicalMs = _captureMs(note.atSeconds);
    final wait = _wait;
    if (note.on) {
      _lastPlayedIndex[pitch] = _capture.noteOn(
        pitch,
        note.velocity,
        musicalMs,
      );
      if (followStudent) {
        if (!_rangeDone) _followNoteOn(pitch, _lastPlayedIndex[pitch]!);
      } else if (wait != null) {
        wait.noteOn(
          pitch,
          atMs: note.atSeconds * 1000 - inputLatencyMs,
          velocity: note.velocity,
        );
      } else {
        _lastPlayedMusicalMs = musicalMs;
        _rt!.noteOn(pitch, musicalMs, velocity: note.velocity);
      }
      _logKeyOn(pitch, note, musicalMs);
    } else {
      _capture.noteOff(pitch, musicalMs);
      wait?.noteOff(pitch);
      _apagaTecla(pitch);
    }
  }

  /// A tecla [pitch] foi solta: apaga o que ela acendeu (a nota certa, a
  /// fantasma, a tecla errada). Vale também no aviso da escada, que abre com a
  /// tecla errada ainda apertada.
  void _apagaTecla(int pitch) {
    _releaseDone(pitch);
    if (_repeatHold) {
      final lit = _litStep.remove(pitch);
      if (lit != null) _releaseIds(lit, Duration.zero);
    }
    ghosts?.release(pitch);
    _soltaErrada(pitch);
  }

  /// A tecla errada [pitch] foi solta: sai de [PracticeState.wrongPitches] (o
  /// teclado a apaga).
  void _soltaErrada(int pitch) {
    if (!state.wrongPitches.contains(pitch)) return;
    _emitir(
      state.copyWith(wrongPitches: Set.of(state.wrongPitches)..remove(pitch)),
    );
  }

  /// Guarda a tecla aceita para a escuta do erro ([onMissReplay]).
  /// A tecla absorvida por nota do app (`RealtimeSession.lastNoteAbsorbed`) não
  /// é do aluno: fica fora.
  void _logKeyOn(int pitch, PlayedNote note, double musicalMs) {
    if (onMissReplay == null || (_wait == null && _rt!.lastNoteAbsorbed)) {
      return;
    }
    if (_keyLog.length > 400) _keyLog.removeRange(0, 200);
    final waiting = _wait != null;
    _keyLog.add(
      _KeyLog(
        pitch: pitch,
        velocity: note.velocity,
        measure: _measureAt(_wait?.state?.onMs ?? musicalMs),
        musicalMs: musicalMs,
        wallMs: note.atSeconds * 1000,
        waiting: waiting,
      ),
    );
  }

  /// A soltura de [pitch]: fecha o tempo que a tecla ficou apertada.
  void _logKeyOff(int pitch, PlayedNote note) {
    if (onMissReplay == null) return;
    for (var i = _keyLog.length - 1; i >= 0; i--) {
      final k = _keyLog[i];
      if (k.pitch != pitch || !k.open) continue;
      k.open = false;
      k.heldWallMs = note.atSeconds * 1000 - k.wallMs;
      k.heldMusicalMs =
          scheduler.musicalAtDevice(note.atSeconds - inputLatencyMs / 1000) -
          k.musicalMs;
      return;
    }
  }

  /// Na contagem de um degrau de tempo real, a tecla cujo carimbo cai dentro da
  /// janela adiantada da primeira nota do compasso conta (a pessoa tocou no
  /// clique, uns ms antes do fim da contagem: o app a descartava e a nota virava
  /// `missed`). Fora da janela, ou no aviso e na pausa, segue descartada.
  bool _acceptsEarly(PlayedNote note, int pitch) {
    if (_paused) return false;
    if (!note.on) return _earlyPitches.remove(pitch);
    final rt = _rt;
    if (!_countInHold || rt == null || (_ladder == null && !_recounting)) {
      return false;
    }
    final musicalMs = scheduler.musicalAtDevice(
      note.atSeconds - inputLatencyMs / 1000,
    );
    final target = rt.firstPendingOnMs;
    if (target == null || musicalMs < target - rt.windowMaxMs) return false;
    _earlyPitches.add(pitch);
    return true;
  }

  /// Seguindo o aluno, a tecla da contagem que não é o primeiro ataque não
  /// entra na rodada.
  bool _ignoresAtCountIn(int pitch) {
    final groups = _follower!.groups;
    return scheduler.isCountingIn &&
        (groups.isEmpty || !groups.first.pitches.contains(pitch));
  }

  void _onSustain(SustainChange change) {
    // Pausada, o pedal também não entra na gravação, como as teclas.
    if (_paused || _repeatHold) return;
    _capture.pedal(change.value, _captureMs(change.atSeconds));
  }

  double _lastPlayedMusicalMs = 0;

  Map<String, double>? _onMsById;

  double _eventOnMs(String id) {
    final map = _onMsById ??= {for (final e in _track.events) e.id: e.onMs};
    return map[id] ?? 0;
  }

  Map<String, List<String>>? _tiedById;

  /// [id] e as continuações da ligadura dele: a cadeia acende inteira (é
  /// uma tecla só), na mesma cor.
  List<String> _chainOf(String id) {
    final map = _tiedById ??= {
      for (final e in _track.events)
        if (e.tied.isNotEmpty) e.id: e.tied,
    };
    final tied = map[id];
    return tied == null ? [id] : [id, ...tied];
  }

  /// O compasso (ocorrência) de um veredito no instante [ms]. Numa passagem
  /// única o instante é preso ao intervalo: uma tecla sem alvo apertada na
  /// folga depois do fim (ou antes do início) pertence ao último (primeiro)
  /// compasso do trecho, não ao vizinho de fora (U12).
  int _measureAt(double ms) {
    final range = this.range;
    if (range != null) {
      final last = range.endMs > range.startMs
          ? range.endMs - 1
          : range.startMs;
      ms = ms.clamp(range.startMs, last).toDouble();
    }
    return measureIndexAt?.call(ms) ?? 0;
  }

  void _record(NoteVerdict verdict) {
    final ms =
        verdict.atMs ??
        (verdict.eventId != null
            ? _eventOnMs(verdict.eventId!)
            : (_wait?.state?.onMs ?? _lastPlayedMusicalMs));
    final index = _measureAt(ms);
    _entries.add(ReportEntry(verdict, index, pass: passOf?.call(index) ?? 1));
    _verdictLog.add(
      LoggedVerdict(
        kind: verdict.kind,
        pitch: verdict.pitch,
        deltaMs: verdict.deltaMs,
        ms: ms,
        measureIndex: index,
        eventId: verdict.eventId,
        attempt: _attemptAt(index),
      ),
    );
    // Fora da margem do ritmo (`early`, `late`) também é erro: a rodada não
    // fica limpa por ela, então o compasso tem de repetir na escada (issue 47).
    if (rewindOnError && verdict.kind != PracticeVerdictKind.correct) {
      _rewindBook.error(index);
    }
    if (_wait == null) {
      _liveAdd(hit: verdict.kind == PracticeVerdictKind.correct);
    }
    // Um veredito pode decidir o compasso (abrir o portão, ou voltar): confere
    // logo, sem esperar o próximo tick.
    if (rewindOnError && range != null) _queueJudge();
  }

  /// Guarda o par da nota certa ou fora do tempo: a escrita e a tocada (EX07).
  void _pair(NoteVerdict verdict) {
    final written = _eventAt(verdict.eventId!, verdict.pitch);
    final index = _lastPlayedIndex[verdict.pitch];
    if (written == null || index == null) return;
    _matchedPairs.add((written: written, index: index));
  }

  void _onVerdict(NoteVerdict verdict) {
    DiagLog.log(
      'veredito',
      '${verdict.kind.name} nota=${verdict.pitch} '
          'id=${verdict.eventId ?? '-'} delta=${verdict.deltaMs.toStringAsFixed(1)}ms',
    );
    _record(verdict);
    if (verdict.eventId != null &&
        (verdict.kind == PracticeVerdictKind.correct ||
            verdict.kind == PracticeVerdictKind.early ||
            verdict.kind == PracticeVerdictKind.late)) {
      _pair(verdict);
    }
    if (verdict.kind == PracticeVerdictKind.wrong) _tally?.wrong();
    switch (verdict.kind) {
      case PracticeVerdictKind.correct:
        _onCorrectVerdict(verdict);
      case PracticeVerdictKind.wrong:
        _onWrongVerdict(verdict);
      case PracticeVerdictKind.early:
      case PracticeVerdictKind.late:
        _onOffBeatVerdict(verdict);
      case PracticeVerdictKind.missed:
        _onMissedVerdict(verdict);
    }
  }

  /// Acertou: conta e acende a nota (ou o acorde) na cor de certa.
  void _onCorrectVerdict(NoteVerdict verdict) {
    _unwatchShift(verdict);
    _emitir(state.copyWith(correctCount: state.correctCount + 1));
    if (_waitLook) {
      // O acorde da cifra (sem `eventId`) não acende nota da partitura.
      if (verdict.eventId != null) _closeHit(verdict.pitch);
    } else if (verdict.eventId != null) {
      controller.highlightAll(
        _chainOf(verdict.eventId!),
        color: correctColor,
        release: timedHitRelease,
        curve: timedHitCurve,
      );
    }
  }

  /// Errou a tecla: conta, marca a tecla e pisca na nota esperada mais próxima.
  void _onWrongVerdict(NoteVerdict verdict) {
    _emitir(state.copyWith(wrongCount: state.wrongCount + 1));
    _emitir(
      state.copyWith(
        wrongPitches: Set.of(state.wrongPitches)..add(verdict.pitch),
      ),
    );
    final mark = _markWrong(verdict.pitch);
    // O `wrong` não tem `eventId`, e a coluna dele só existe agora (`_markWrong`):
    // ela entra no último veredito do registro, que é este (`_record` acabou de
    // gravá-lo).
    if (mark != null && _verdictLog.isNotEmpty) {
      final last = _verdictLog.length - 1;
      _verdictLog[last] = _verdictLog[last].withTargets(
        List.unmodifiable(mark.targetIds),
      );
    }
    ghosts?.press(
      verdict.pitch,
      targetIds: mark == null || _wait != null ? null : mark.targetIds,
      side: mark?.side ?? 0,
    );
    // Modo espera com fantasma: a errada aparece só nela, enquanto a
    // tecla estiver apertada; as esperadas ficam como estão (pintar a
    // mais próxima de vermelho parecia dizer que ela é que está errada).
    _watchShift(verdict.pitch);
    final nearestId = _waitLook
        ? (ghosts == null ? _nearestExpectedId(verdict.pitch) : null)
        : _nearestEventId(verdict.pitch, _lastPlayedMusicalMs);
    if (nearestId != null) {
      controller.highlightAll(
        _chainOf(nearestId),
        color: wrongColor,
        attack: kPracticeWrongAttack,
        hold: kPracticeWrongHold,
        release: kPracticeWrongRelease,
      );
    }
  }

  /// Fora do tempo (antes ou depois): conta como certa, com a cor própria.
  void _onOffBeatVerdict(NoteVerdict verdict) {
    _unwatchShift(verdict);
    _emitir(state.copyWith(correctCount: state.correctCount + 1));
    if (verdict.eventId != null) {
      final mark = _markOffBeat(verdict);
      ghosts?.press(verdict.pitch, targetIds: mark.targetIds, side: mark.side);
      controller.highlightAll(
        _chainOf(verdict.eventId!),
        color: kPracticeOffBeatColor,
        release: timedHitRelease,
        curve: timedHitCurve,
      );
    }
  }

  /// Perdida: a nota que não foi tocada, marcada na cor de perdida.
  void _onMissedVerdict(NoteVerdict verdict) {
    if (verdict.eventId != null) {
      controller.highlightAll(
        _chainOf(verdict.eventId!),
        color: kPracticeMissedColor,
        attack: kPracticeWrongAttack,
        hold: kPracticeMissedHold,
        release: kPracticeWrongRelease,
      );
    }
  }

  final List<WrongMark> _wrongMarks = [];

  /// As notas erradas da sessão (de altura errada ou fora do tempo), na ordem
  /// em que foram tocadas, para a revisão no fim do treino. Vale também depois de [stop].
  List<WrongMark> get wrongMarks => List.unmodifiable(_wrongMarks);

  /// Guarda a nota errada [pitch] em [_wrongMarks]. Modo espera: na coluna
  /// do passo atual, sem lado (não há tempo certo para errar). Tempo real:
  /// na coluna do evento mais próximo no tempo, à esquerda se foi tocada
  /// antes dele e à direita se depois ([WrongMark.nearestColumn]). `null`
  /// quando não há coluna (passo acabado, ou nenhum evento ao alcance).
  WrongMark? _markWrong(int pitch) {
    final WrongMark mark;
    final wait = _wait;
    if (wait != null) {
      final step = wait.state;
      if (step == null) return null;
      mark = WrongMark(
        pitch: pitch,
        targetIds: [for (final e in step.notes) e.id],
        measureIndex: _measureAt(step.onMs),
      );
    } else {
      final playedMs = _lastPlayedMusicalMs;
      final column = WrongMark.nearestColumn(
        _track
            .startingIn(
              playedMs - kWrongMarkReachMs,
              playedMs + kWrongMarkReachMs,
              staves: hand.studentStaves,
            )
            .toList(),
        playedMs,
      );
      if (column == null) return null;
      mark = WrongMark(
        pitch: pitch,
        targetIds: column.ids,
        side: column.side,
        measureIndex: _measureAt(column.onMs),
      );
    }
    _wrongMarks.add(mark);
    return mark;
  }

  /// Guarda a nota certa tocada fora do tempo ([verdict] adiantado ou
  /// atrasado) em [_wrongMarks]: na coluna do evento que ela casou, à
  /// esquerda se veio antes e à direita se depois. A coluna leva o acorde
  /// todo, para a fantasma não cair em cima das irmãs.
  WrongMark _markOffBeat(NoteVerdict verdict) {
    final onMs = _eventOnMs(verdict.eventId!);
    final mark = WrongMark(
      pitch: verdict.pitch,
      targetIds: [
        for (final e in _track.startingIn(
          onMs - 0.5,
          onMs + 0.5,
          staves: hand.studentStaves,
        ))
          if (!e.ornament) e.id,
      ],
      side: verdict.kind == PracticeVerdictKind.early ? -1 : 1,
      measureIndex: _measureAt(onMs),
      offBeat: true,
    );
    _wrongMarks.add(mark);
    return mark;
  }

  /// Q07: as notas esperadas perto de [ms] musicais: no modo espera, o acorde
  /// do passo; no tempo real, as da janela de 400 ms. Num acorde, a mais
  /// próxima de uma nota errada nem sempre é a que a pessoa queria tocar, por
  /// isso o detector recebe as distâncias a todas.
  Iterable<SoundEvent> _expectedNear(double ms) => _wait != null
      ? (_wait!.state?.notes ?? const <SoundEvent>[])
      : _track.startingIn(ms - 400, ms + 400, staves: hand.studentStaves);

  /// Q07: conta a nota errada [pitch] no detector de deslocamento.
  void _watchShift(int pitch) {
    final detector = shiftDetector;
    if (detector == null) return;
    final d = detector.wrong([
      for (final e in _expectedNear(_lastPlayedMusicalMs)) pitch - e.pitch,
    ]);
    if (d != null) onShift?.call(d);
  }

  /// Q07: o acerto de [verdict] zera a conta do detector (salvo se for um
  /// acaso do deslocamento, ver [ShiftDetector.correct]).
  void _unwatchShift(NoteVerdict verdict) {
    final detector = shiftDetector;
    if (detector == null) return;
    final id = verdict.eventId;
    detector.correct([
      if (id != null)
        for (final e in _expectedNear(_eventOnMs(id))) verdict.pitch - e.pitch,
    ]);
  }

  /// Tempo real: id do evento do aluno mais perto em pitch entre os que
  /// soam a até 400 ms musicais de [ms].
  String? _nearestEventId(int wrongPitch, double ms) {
    SoundEvent? nearest;
    var bestDistance = 1 << 30;
    for (final e in _track.startingIn(
      ms - 400,
      ms + 400,
      staves: hand.studentStaves,
    )) {
      final distance = (e.pitch - wrongPitch).abs();
      if (distance < bestDistance) {
        nearest = e;
        bestDistance = distance;
      }
    }
    return nearest?.id;
  }

  /// Id da nota esperada mais próxima em pitch de [wrongPitch], entre as
  /// que ainda faltam no passo atual — a nota errada em si pode não existir
  /// na partitura.
  String? _nearestExpectedId(int wrongPitch) {
    final step = _wait?.state;
    if (step == null) return null;
    SoundEvent? nearest;
    var bestDistance = 1 << 30;
    for (final e in step.notes) {
      if (!step.remaining.contains(e.pitch)) continue;
      final distance = (e.pitch - wrongPitch).abs();
      if (distance < bestDistance) {
        nearest = e;
        bestDistance = distance;
      }
    }
    return nearest?.id;
  }

  void _onStepChanged() {
    final wait = _wait;
    if (wait == null || _abandoning) return;
    final shown = wait.state;
    DiagLog.log(
      'passo',
      shown == null
          ? 'fim dos passos'
          : 'passo ${shown.index} em ${shown.onMs.toStringAsFixed(1)}ms '
                'esperando ${[for (final n in shown.notes) n.id]}',
    );
    final range = this.range;
    if (range != null) {
      _onRangeStep(wait, range);
      return;
    }
    final end = _loopEndMs;
    if (end != null) {
      final step = wait.state;
      if (step == null || step.onMs >= end) {
        _restartLoop();
        return;
      }
    }
    _paintStep();
    _armBrake(wait.state);
    _syncGhostExpected();
  }

  /// O passo mudou na passagem única ([range]): conta o passo, decide se o
  /// compasso acabou (escada, LP25) ou o intervalo terminou e agenda o próximo.
  void _onRangeStep(
    WaitModeSession wait,
    ({double startMs, double endMs}) range,
  ) {
    // Passagem única: o passo anterior concluiu quando o índice troca (a
    // republicação do mesmo passo a cada nota certa não conta); o
    // seguinte, se ainda está no intervalo, entra na contagem — senão o
    // intervalo acabou.
    final step = wait.state;
    final ended = step == null || step.onMs >= range.endMs;
    if (_tallyStep != null && _tallyStep != step?.index) {
      _tally?.stepDone();
      _tallyStep = null;
      _liveFromTally();
    }
    // O compasso do passo anterior acabou quando o pendente já é de outro
    // compasso (ou a peça): a escada (LP25) decide se ele segue ou repete.
    final measure = step == null ? null : _measureAt(step.onMs);
    final was = _pendingMeasure;
    _pendingMeasure = measure;
    if (was != null && was != measure && _measureEnded(was, measure)) return;
    if (ended) {
      _finishRange();
      return;
    }
    _paintStep();
    if (_tallyStep == step.index) {
      // Mesmo passo republicado: a cápsula armou o freio, ou a soltura cedo
      // desarmou-o (volta ao `onMs`). O resto do passo não muda.
      if (step.holdEndMs != null || _holdBraked) _armBrake(step);
      return;
    }
    _tally?.stepStarted(step.index, measureIndexAt?.call(step.onMs) ?? 0);
    _tallyStep = step.index;
    _armBrake(step);
    _syncGhostExpected();
  }

  // -------------------------------------------------------------------------
  // Cores do modo espera: três camadas por nota
  // -------------------------------------------------------------------------
  //
  // Embaixo, a cor da partitura. No meio, a de "esperada" nas notas do passo
  // pendente — cor fixa do `ScoreCubit` (`setColors`), que fica até o
  // passo fechar. Em cima, a de "certa" enquanto a tecla está apertada —
  // destaque animado, que ao apagar volta à cor fixa, então soltar uma nota
  // antes de o acorde fechar a devolve a "esperada". A errada vai para a
  // fantasma (ver [_onVerdict]). O player não acende as notas do aluno no
  // modo espera (`ScorePlayer.skipHighlight`, ligado pelo host).

  static const Duration _kForever = Duration(days: 365);

  /// Ids com a cor de "esperada" agora: as notas do passo pendente, com as
  /// continuações de ligadura.
  List<String> _expectedIds = const [];

  /// Os ids pintados agora como "esperada" (o passo do modo espera ou do
  /// degrau "só notas"). Só para teste.
  @visibleForTesting
  List<String> get debugExpectedIds => _expectedIds;

  /// Índice do passo cujas cores estão na tela.
  int? _paintedStep;

  /// Notas certas apertadas do passo pendente, por tecla: acesas na cor de
  /// certa até a tecla soltar ou o acorde fechar.
  final Map<int, List<String>> _litStep = {};

  /// Notas de acordes já fechados ainda com a tecla apertada: continuam na
  /// cor de certa e apagam quando a tecla solta.
  final Map<int, List<String>> _litDone = {};

  /// Ids das notas do passo atual com a tecla [pitch], ligaduras inclusas
  /// (duas pautas podem ter a mesma tecla no mesmo instante).
  List<String> _stepIdsOf(PracticeStep step, int pitch) => [
    for (final e in step.notes)
      if (e.pitch == pitch) ..._chainOf(e.id),
  ];

  /// Põe na tela o passo publicado pela sessão: troca a camada do meio
  /// quando o passo muda e acende/apaga as certas conforme `remaining`.
  void _paintStep() {
    final step = _waitLook ? _wait?.state : null;
    _paintDropped(step);
    if (step?.index != _paintedStep) {
      // Passo novo: o que estava aceso do anterior sem ele fechar (loop,
      // salto) apaga; o que fechou já passou para [_litDone].
      for (final ids in _litStep.values) {
        _releaseIds(ids, Duration.zero);
      }
      _litStep.clear();
      _paintedStep = step?.index;
      _clearExpected();
      if (step != null) {
        _expectedIds = [for (final e in step.notes) ..._chainOf(e.id)];
        controller.setColors({for (final id in _expectedIds) id: pendingColor});
      }
    }
    if (step == null) return;
    for (final pitch in step.notes.map((e) => e.pitch).toSet()) {
      final hit = !step.remaining.contains(pitch);
      final lit = _litStep[pitch];
      if (hit && lit == null) {
        final ids = _stepIdsOf(step, pitch);
        controller.highlightAll(ids, color: correctColor, hold: _kForever);
        _litStep[pitch] = ids;
      } else if (!hit && lit != null) {
        // Soltou antes de o acorde fechar: volta a "esperada" na hora.
        _releaseIds(lit, Duration.zero);
        _litStep.remove(pitch);
      }
    }
  }

  /// As notas que deviam seguir presas e foram soltas (EX23), por tecla: na cor de
  /// "esperada" até a tecla voltar.
  final Map<int, List<String>> _dropped = {};

  void _paintDropped(PracticeStep? step) {
    final now = {
      for (final e in step?.dropped ?? const <SoundEvent>[]) e.pitch: e,
    };
    for (final pitch
        in _dropped.keys.where((p) => !now.containsKey(p)).toList()) {
      final ids = _dropped.remove(pitch)!;
      _restoreColors(ids);
      if (step?.index != _paintedStep) continue;
      // A tecla voltou no mesmo passo: acesa até soltar, como antes.
      controller.highlightAll(ids, color: correctColor, hold: _kForever);
      _litDone[pitch] = ids;
    }
    for (final MapEntry(key: pitch, value: note) in now.entries) {
      if (_dropped.containsKey(pitch)) continue;
      final ids = _dropped[pitch] = _chainOf(note.id).toList();
      // Volta a "esperada" na hora, como a nota solta do próprio passo.
      _releaseIds(_litDone.remove(pitch) ?? const [], Duration.zero);
      controller.setColors({for (final id in ids) id: pendingColor});
    }
  }

  /// O acorde fechou com [pitch] apertada: a nota fica na cor de certa até
  /// a tecla soltar ([_releaseDone]). Chamado antes de a sessão publicar o
  /// passo seguinte, com o passo que fechou ainda em `state`.
  void _closeHit(int pitch) {
    var ids = _litStep.remove(pitch);
    if (ids == null) {
      // A última nota do acorde: fechou sem republicar o passo.
      final step = _wait?.state;
      ids = step == null ? const <String>[] : _stepIdsOf(step, pitch);
      controller.highlightAll(ids, color: correctColor, hold: _kForever);
    }
    final previous = _litDone[pitch];
    if (previous != null) _releaseIds(previous, kPracticeCorrectRelease);
    _litDone[pitch] = ids;
  }

  /// Tecla [pitch] solta: a nota de acorde fechado que ela segurava apaga.
  void _releaseDone(int pitch) {
    final ids = _litDone.remove(pitch);
    if (ids != null) _releaseIds(ids, kPracticeCorrectRelease);
  }

  void _releaseIds(List<String> ids, Duration duration) {
    for (final id in ids) {
      controller.release(id, duration: duration);
    }
  }

  /// A cor de repouso de cada nota (a da partitura pintada pelo host, como a
  /// parte do aluno na leitura pela música): quando o passo fecha, a nota volta
  /// a ela em vez de ficar sem cor (preta).
  final Map<String, Color> restColors;

  void _clearExpected() {
    _restoreColors(_expectedIds);
    _expectedIds = const [];
  }

  void _restoreColors(List<String> ids) {
    final back = <String, Color>{};
    for (final id in ids) {
      final rest = restColors[id];
      if (rest == null) {
        controller.clearColor(id);
      } else {
        back[id] = rest;
      }
    }
    if (back.isNotEmpty) controller.setColors(back);
  }

  /// Todas as notas do passo (não só as que faltam): a colisão da fantasma
  /// com as cabeças reais da coluna precisa conhecê-las (G05, §10 passo 7).
  void _syncGhostExpected() {
    final step = _wait?.state;
    ghosts?.setExpected([
      if (step != null)
        for (final e in step.notes) e.id,
    ]);
  }

  @override
  Future<void> close() {
    DiagLog.log('pratica', 'fim');
    _diagOffState();
    _disposed = true;
    _tickTimer?.cancel();
    _noteHoldTimer?.cancel();
    _holdTimer?.cancel();
    unawaited(_noteSub.cancel());
    unawaited(_sustainSub.cancel());
    unawaited(_verdictSub?.cancel());
    unawaited(_releasesSub?.cancel());
    unawaited(_ownWaitVerdictSub?.cancel());
    final own = _ownWait;
    if (own != null) {
      own.onStepChanged = null;
      unawaited(own.close());
    }
    _rt?.dispose();
    _ouvintesDaEscada.clear();
    return super.close();
  }
}

/// Uma tecla do aluno para a escuta do erro (ver [PracticeCubit.onMissReplay]).
class _KeyLog {
  _KeyLog({
    required this.pitch,
    required this.velocity,
    required this.measure,
    required this.musicalMs,
    required this.wallMs,
    required this.waiting,
  });

  final int pitch;
  final int velocity;
  final int measure;
  final double musicalMs;
  final double wallMs;

  /// A música estava parada à espera (modo espera): vale o relógio de parede.
  final bool waiting;

  /// Ainda apertada; ao soltar, quanto ficou (a de antes de soltar vale o mínimo).
  bool open = true;
  double heldMusicalMs = 0;
  double heldWallMs = 0;
}
