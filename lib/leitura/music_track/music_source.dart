// LP24.5: a fonte da tela do exercício de **um item** da trilha da música (a
// camada, o trecho e a etapa, `MusicItem`), `MusicTrainingSource` desde o LP24.8
// (a fonte do LP23 saiu). A tela da música (LP24.6) abre esta por `openMusicItem`.
//
// Decisões deste passo:
// - a fonte não escolhe música, trecho nem etapa: abre o item que recebe. A
//   rodada é `musicRound`, com o plano e o arquivo da camada do item
//   (`MusicCatalog.planOf(layer:)` e `itemFileOf`, sempre a mesma camada, ou os
//   ids não batem) e, na `original`, o nome do tom lido pelo Verovio
//   (`musicOriginalKeyLabelOf`);
// - a passada limpa é a de **nenhum erro e nenhuma volta** (`musicItemPassClean`):
//   no tempo real, `RoundResult.errors` (nota errada ou faltando; a fora do tempo
//   dentro da janela não conta) e o andamento da etapa (o aluno que baixa o
//   andamento na barra não fecha a etapa de 100% devagar); no modo espera, que não
//   dá `errors`, as teclas erradas (o passo que não saiu de primeira,
//   `hits < total`). A passada com volta (`rewinds`) nunca é limpa, mesmo que o
//   compasso tenha saído certo na volta (decisão 6);
// - 2 passadas limpas **seguidas** fecham a etapa (`kMusicCleanStreak`). A conta
//   vive aqui, na fonte, que nasce e morre com a tela: sair a zera (ponto em
//   aberto 2, a proposta escrita). Só a etapa feita é gravada
//   (`MusicTrackState.markDone`, no `MusicTrackStore`); depois dela a conta
//   recomeça, e refazer a etapa feita não muda nada;
// - a camada fecha quando a etapa feita completa todos os itens dela
//   (`musicLayerDone`, com a música inteira como item quando ela existe, nas
//   seis etapas: ponto em aberto 1, a proposta escrita). Os trechos são os do
//   plano do item (`MusicSongPlan.sections`, os mesmos nas cinco camadas). Aí
//   conta para N (`MusicLayersProgress.afterLayer`), a comemoração ao chegar a N, e o
//   parabéns (`celebrate`) oferece outra camada da mesma música que ainda falta
//   (a primeira depois desta, na ordem das camadas, dando a volta) ou outra música;
// - "Ir para a camada" no parabéns troca o item da fonte pela primeira etapa que
//   falta naquela camada, e a próxima rodada já é dela. Antes dela, a explicação
//   da primeira vez (`showMusicItemIntros`, LP24.7: a camada, as etapas e a volta
//   na hora), com o `deps` da fonte; sem `deps` (os testes), nada aparece;
// - `openMusicItem` mostra as mesmas explicações antes de abrir a tela da etapa:
//   a volta na hora tem de estar explicada antes do primeiro erro;
// - "Outra rodada" e "Tocar de novo" refazem a mesma etapa;
// - "Use este exercício" é o `play-score` da etapa: `measures:`, `transpose:` (a
//   `original` não o leva), `student:`, o modo e, no tempo real, o andamento da
//   etapa (`pass.speed`) e as 2 seguidas (`pass.rounds: 2`). A volta na hora não
//   cabe no formato do curso: vai em `notes`, ao lado do bloco.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_comum/practice/repeat_ladder.dart';
import 'package:zywny_diag/diag_log.dart';

import 'package:zywny_comum/leitura/course/exercise/course_use.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';
import 'package:zywny_comum/leitura/course/exercise/score_measures.dart';

import 'package:zywny_comum/leitura/course/ui/exercise_deps.dart';
import 'package:zywny_comum/leitura/course/ui/exercise_source.dart';

import 'package:zywny_comum/leitura/music_reading/music_reading.dart';

import 'package:zywny_comum/leitura/music_track/music_layers_progress.dart';

import 'music_catalog.dart';

import 'package:zywny_comum/leitura/music_track/music_celebration.dart';

import 'music_intro_dialog.dart';

import 'package:zywny_comum/leitura/music_track/music_item.dart';

import 'package:zywny_comum/leitura/music_track/music_round.dart';
import 'package:zywny_comum/leitura/music_track/music_track_state.dart';

import 'music_texts.dart';

import 'package:zywny_comum/leitura/training/training_ids.dart';
import 'package:zywny_comum/leitura/music_track/music_pass.dart';
export 'package:zywny_comum/leitura/music_track/music_pass.dart'
    show musicItemPassClean;

/// O aviso, ao lado do bloco do "Use este exercício", de que a volta na hora não
/// coube no formato do curso, nas etapas de mais de um degrau. Os degraus são os da
/// própria etapa (`RepeatLadder`, com `kMusicStageSpeeds`): a etapa de 50% repete
/// "só notas, depois 50%", e não os quatro andamentos (UX16, N11).
String musicItemRewindCourseNoteOf(MusicStage stage) {
  final labels = [
    for (final rung in RepeatLadder.of(
      top: stage.speed,
      speeds: kMusicStageSpeeds,
    ).rungs)
      if (!rung.isWait) '${(rung.speed! * 100).round()}%',
  ];
  return 'No app, o compasso com erro não segue: ele repete degrau a degrau (só '
      'notas, depois ${_enumera(labels)}, até o andamento da etapa), e a passada '
      'com repetição não conta. O formato do curso ainda não tem a escada: lá a '
      'rodada segue até o fim.';
}

/// Uma lista em português: "50%", "50% e 75%", "50%, 75% e 90%".
String _enumera(List<String> itens) => itens.length < 2
    ? itens.join()
    : '${itens.sublist(0, itens.length - 1).join(', ')} e ${itens.last}';

/// O aviso das etapas de um degrau só: "só notas" e "notas e duração" (ND10). A
/// escada delas não sobe, então o compasso repete só com as notas, sem o tempo de
/// cada uma (decisão 12 do ND00, por escolha do autor; ponto a rever).
const kMusicItemOneRungCourseNote =
    'No app, o compasso com erro não segue: ele repete só com as notas, sem o '
    'tempo de cada uma, e a passada com repetição não conta. O formato do curso '
    'ainda não tem a escada: lá a rodada segue até o fim.';

/// O nome de uma etapa, para o aluno.
String musicItemStageText(MusicStage stage) => switch (stage) {
  MusicStage.notes => 'só notas',
  MusicStage.hold => 'notas e duração',
  MusicStage.s50 => '50%',
  MusicStage.s75 => '75%',
  MusicStage.s90 => '90%',
  MusicStage.s100 => '100%',
};

/// O que uma etapa feita faz, sem gravar: o estado com ela, o progresso (com a
/// camada, se fechou agora), se a etapa já estava feita, se fechou o trecho e se
/// fechou a camada e a comemoração.
typedef _Done = ({
  MusicTrackState state,
  MusicLayersProgress progress,
  bool again,
  bool sectionNow,
  bool layerNow,
  bool milestone,
});

class MusicTrainingSource extends ExerciseSource {
  MusicTrainingSource({
    required this.catalog,
    required this.summary,
    required this.item,
    required this.store,
    required this.progress,
    required this.itemsStore,
    required this.state,
    this.keyReader,
    this.deps,
  });

  final MusicCatalog catalog;

  /// As dependências da tela (o som da explicação da primeira vez). Sem elas, a
  /// explicação não aparece (os testes que não são dela).
  final ExerciseDeps? deps;

  /// A música do item.
  final MusicSummary summary;

  /// O progresso da trilha (a conta de N camadas feitas).
  final MusicLayersStore store;

  /// As camadas feitas (a conta de N) e o N do aluno.
  MusicLayersProgress progress;

  /// Onde as etapas feitas ficam.
  final MusicTrackStore itemsStore;

  /// As etapas feitas (de todas as músicas).
  MusicTrackState state;

  /// Lê o tom original pelo Verovio (a camada `original`); sem ele, o do
  /// renderizador do catálogo.
  final WrittenKeyReader? keyReader;

  /// O item que a fonte toca agora (o parabéns o troca pela camada seguinte,
  /// [goToLayer]).
  MusicItem item;

  /// O plano e a rodada do item, montados por [prepare].
  MusicSongPlan? _plan;
  ScoreRound? _round;

  /// Passadas limpas seguidas na etapa, nesta tela (sair a zera).
  int _streak = 0;

  /// Passadas limpas seguidas agora (para a tela e os testes).
  int get streak => _streak;

  /// A camada que a última passada gravada fechou, para o parabéns.
  MusicItemCelebration? _celebration;

  /// O aluno escolheu "Escolher outra música" no parabéns: quem abriu a tela abre
  /// a lista de músicas ao sair dela ([openMusicItem]).
  bool wantsOtherSong = false;

  /// Tira do log o estado desta etapa (ver [dispose]).
  VoidCallback? _diagOff;

  String get _hash => summary.hash;

  /// Monta a rodada do item. Devolve o motivo, em uma frase, se ela não se monta
  /// (a música sumiu, a camada ou o trecho não existem nela); `null` se montou.
  Future<String?> prepare() async {
    if (_round != null) return null;
    final layer = item.layer;
    final plan = await catalog.planOf(_hash, layer: layer);
    final file = await catalog.itemFileOf(_hash, layer);
    if (plan == null || file == null) {
      return 'Não deu para abrir esta música agora.';
    }
    final outcome = musicRound(
      plan: plan,
      file: file,
      item: item,
      originalKeyLabel: layer == MusicItemLayer.original
          ? await _originalKeyOf(file)
          : null,
    );
    switch (outcome) {
      case MusicItemRoundRefused(:final reason):
        return reason.text;
      case MusicItemRoundReady(:final round):
        _plan = plan;
        _round = round;
        _logRound(round);
        return null;
    }
  }

  /// O nome do tom original, ou `null` se o Verovio não o deu (a rodada recusa).
  Future<String?> _originalKeyOf(MusicRoundFile file) async {
    try {
      return await musicOriginalKeyLabelOf(
        keyReader ?? writtenKeyReaderOf(catalog.renderer),
        file,
      );
    } on Object catch (e) {
      DiagLog.log('erro', 'música: não li o tom original: $e');
      return null;
    }
  }

  @override
  String get title => musicTitleOf(summary);

  @override
  String get id => 'musica-${item.key}';

  @override
  String get trainingId => kTreinoLeituraPelaMusica;

  @override
  String get goal {
    final done = state.isDone(_hash, item) ? ' · feita' : '';
    return '${musicItemLayerText(item.layer)} · ${_sectionText()} · '
        '${musicItemStageText(item.stage)}$done · $_streak de '
        '$kMusicCleanStreak limpas seguidas';
  }

  /// "Trecho 2 · compassos 9 a 16", ou "A música inteira".
  String _sectionText() {
    final section = item.section;
    if (section == null) return 'A música inteira';
    final plan = _plan;
    if (plan == null) return 'Trecho ${section + 1}';
    final bars = plan.barsOf(section);
    return 'Trecho ${section + 1} · compassos ${bars.from} a ${bars.to}';
  }

  @override
  bool get needsMidi => true;

  /// A partitura se vê sem teclado; só o play o pede.
  @override
  bool get canViewWithoutKeyboard => true;

  @override
  bool get isQuestion => false;

  /// Só o tempo real tem o relógio da contagem e o painel de tempo: a "notas e
  /// duração" espera cada nota como o "só notas", só que segura.
  @override
  bool get isRealtime => item.stage.mode == PlayMode.realtime;

  @override
  bool get canRepeatRound => true;

  @override
  String get backLabel => 'Voltar à música';

  /// "Outra rodada": a mesma etapa de novo (a conta das seguidas continua).
  @override
  Future<ExerciseRound> nextRound(Random rng, {int roundIndex = 0}) =>
      repeatRound();

  @override
  Future<ExerciseRound> repeatRound() async {
    final refusal = await prepare();
    if (refusal != null) throw StateError(refusal);
    return _round!;
  }

  @override
  CourseUse? courseUseOf(ExerciseRound round) => switch (round) {
    ScoreRound() => scoreCourseUseWith(
      round,
      title: musicCourseTitle(
        '$title · ${musicItemLayerText(item.layer)} · '
        '${musicItemStageText(item.stage)}',
      ),
      pass: (
        accuracy: 100,
        rounds: kMusicCleanStreak,
        speed: ((item.stage.speed ?? 1.0) * 100).round(),
      ),
      extraNotes: [
        item.stage == MusicStage.notes || item.stage == MusicStage.hold
            ? kMusicItemOneRungCourseNote
            : musicItemRewindCourseNoteOf(item.stage),
      ],
    ),
    _ => null,
  };

  @override
  PassVerdict verdict(List<RoundResult> history) {
    final last = history.last;
    final fault = musicPassFault(last, item.stage);
    if (fault != null) {
      return PassVerdict(
        roundPassed: false,
        streak: 0,
        exercisePassed: false,
        reason:
            '${_faultText(fault, last)}: a conta das $kMusicCleanStreak '
            'seguidas recomeça',
      );
    }
    final streak = _streak + 1;
    if (streak < kMusicCleanStreak) {
      return PassVerdict(
        roundPassed: true,
        streak: streak,
        exercisePassed: false,
        reason: 'Limpa: $streak de $kMusicCleanStreak seguidas',
      );
    }
    return PassVerdict(
      roundPassed: true,
      streak: streak,
      exercisePassed: true,
      reason: _doneText(_doneOutcome()),
    );
  }

  /// O que tirou a limpeza da passada, em poucas palavras.
  String _faultText(MusicPassFault fault, RoundResult result) =>
      switch (fault) {
        MusicPassFault.rewind => () {
          final count = result.rewinds.values.fold(0, (a, b) => a + b);
          return count == 1
              ? 'Um compasso repetiu'
              : '$count repetições de compasso';
        }(),
        MusicPassFault.errors => () {
          final count = result.errors ?? result.total - result.hits;
          return count == 1 ? '1 nota errada' : '$count notas erradas';
        }(),
        MusicPassFault.slow =>
          'Abaixo do andamento da etapa (${result.speedPercent}% de '
              '${musicItemStageText(item.stage)})',
      };

  /// A linha da etapa feita: a comemoração, a camada, o trecho ou só a etapa.
  String _doneText(_Done done) {
    if (done.again) return 'Etapa refeita: ela já estava feita';
    if (done.milestone) return 'Etapa feita · ${_milestoneText()}';
    if (done.layerNow) {
      return 'Etapa feita · camada feita: ${done.progress.clean} de '
          '${progress.need} para a comemoração';
    }
    if (done.sectionNow) {
      return item.section == null
          ? 'Etapa feita · a música inteira está feita'
          : 'Etapa feita · o trecho está feito';
    }
    return 'Etapa feita';
  }

  /// "Comemoração: 3 camadas feitas".
  String _milestoneText() {
    final need = progress.need;
    return 'Comemoração: $need ${need == 1 ? 'camada feita' : 'camadas feitas'}';
  }

  /// O que fechar a etapa da vez faz (ver [_Done]), sem gravar.
  _Done _doneOutcome() {
    final before = state.doneOf(_hash);
    final after = state.markDone(_hash, item);
    final again = before.contains(item.key);
    final layerBefore = _layerDoneIn(before, item.layer);
    final layerNow =
        !again && !layerBefore && _layerDoneIn(after.doneOf(_hash), item.layer);
    var counted = progress;
    var milestone = false;
    if (layerNow) {
      final next = progress.afterLayer();
      counted = next.progress;
      milestone = next.milestone;
    }
    return (
      state: after,
      progress: counted,
      again: again,
      sectionNow:
          !again &&
          musicSectionDone(after.doneOf(_hash), item.layer, item.section),
      layerNow: layerNow,
      milestone: milestone,
    );
  }

  /// A camada [layer] está feita em [done], com os trechos do plano do item (e a
  /// música inteira quando ela existe).
  bool _layerDoneIn(Set<String> done, MusicItemLayer layer) {
    final plan = _plan;
    if (plan == null) return false;
    return musicLayerDone(
      done,
      layer,
      sections: plan.sections.length,
      hasWhole: plan.hasWhole(kMusicFreeLevel),
    );
  }

  /// Conta a passada; a 2.ª limpa seguida grava a etapa feita e, se ela fecha a
  /// camada, conta para N e prepara o parabéns. Passada com erro ou volta só zera
  /// a conta: nada é gravado.
  @override
  Future<void> recordRound(RoundResult result) async {
    _celebration = null;
    if (!musicItemPassClean(result, item.stage)) {
      _streak = 0;
      _logRound(_round);
      return;
    }
    _streak++;
    if (_streak < kMusicCleanStreak) {
      _logRound(_round);
      return;
    }
    _streak = 0;
    final done = _doneOutcome();
    state = done.state.choose(_hash);
    await itemsStore.save(state);
    if (done.layerNow) {
      progress = done.progress;
      await store.save(progress);
      _celebration = MusicItemCelebration(
        layer: item.layer,
        songTitle: musicTitleOf(summary),
        next: _pendingLayerAfter(item.layer),
        milestone: done.milestone ? _milestoneText() : null,
      );
    }
    _logRound(_round);
  }

  /// Outra camada da música que ainda falta: a primeira depois de [layer] na ordem
  /// das camadas, dando a volta; `null` se todas estão feitas.
  MusicItemLayer? _pendingLayerAfter(MusicItemLayer layer) {
    final layers = musicItemLayersOf(summary);
    final at = layers.indexOf(layer);
    final done = state.doneOf(_hash);
    for (var i = 1; i < layers.length; i++) {
      final other = layers[(at + i) % layers.length];
      if (!_layerDoneIn(done, other)) return other;
    }
    return null;
  }

  /// A festa que a última passada gravada pede (a camada que ela fechou), ou
  /// `null`.
  MusicItemCelebration? get pendingCelebration => _celebration;

  /// O parabéns da camada que a última passada fechou e a escolha: outra camada
  /// pendente da música (a próxima rodada é a primeira etapa que falta nela),
  /// outra música (a tela sai e [openMusicItem] abre a lista) ou ficar.
  @override
  Future<ExerciseAfter> celebrate(BuildContext context) async {
    final celebration = _celebration;
    _celebration = null;
    if (celebration == null) return ExerciseAfter.panel;
    final choice = await showMusicCelebration(context, celebration);
    switch (choice) {
      case MusicCelebrationChoice.stay:
        return ExerciseAfter.panel;
      case MusicCelebrationChoice.otherSong:
        wantsOtherSong = true;
        return ExerciseAfter.exit;
      case MusicCelebrationChoice.nextLayer:
        final next = celebration.next;
        if (next == null) return ExerciseAfter.panel;
        goToLayer(next);
        // A camada nova (e as etapas e a volta, se o aluno ainda não as viu) antes
        // da rodada dela.
        final deps = this.deps;
        if (deps != null && context.mounted) {
          await showMusicItemIntros(context, deps, item);
        }
        return ExerciseAfter.nextRound;
    }
  }

  /// Troca o item pela primeira etapa que falta na camada [layer] (a primeira
  /// dela, se todas estão feitas); a próxima rodada já é dele, e a conta das
  /// seguidas recomeça.
  void goToLayer(MusicItemLayer layer) {
    final plan = _plan;
    final items = plan == null
        ? [MusicItem(layer: layer, section: 0, stage: MusicStage.notes)]
        : musicItemsOf(
            layer,
            sections: plan.sections.length,
            hasWhole: plan.hasWhole(kMusicFreeLevel),
          );
    final done = state.doneOf(_hash);
    item = items.firstWhere(
      (item) => !done.contains(item.key),
      orElse: () => items.first,
    );
    _streak = 0;
    _plan = null;
    _round = null;
  }

  /// Põe a etapa no log (`DiagLog`) e tira a anterior.
  void _logRound(ScoreRound? round) {
    _diagOff?.call();
    _diagOff = DiagLog.retrato(
      'musica-item',
      () => {
        'arquivo': summary.name,
        'resumo': _hash,
        'item': item.key,
        'compassos': round?.measures?.toString(),
        'transpose': round?.transpose,
        'modo': round?.mode.name,
        'andamento': round?.speed,
        'limpas seguidas': _streak,
      },
    );
  }

  /// Tira a etapa do log ao sair da tela.
  void dispose() {
    _diagOff?.call();
    _diagOff = null;
  }
}

/// O que a tela de uma etapa usa: as dependências do exercício, a conta das camadas
/// feitas, o catálogo e para onde vai o "Escolher outra música" do parabéns.
typedef MusicItemDeps = ({
  ExerciseDeps deps,
  MusicLayersStore store,
  MusicCatalog catalog,
  void Function(BuildContext context)? onOtherSong,
});

/// Abre a tela do exercício com a etapa [item] da música [summary] (a tela da
/// música, LP24.6, a chama). Devolve o motivo, se a etapa não abre (a tela de quem
/// chama o mostra); `null` se abriu. Ao sair pelo "Escolher outra música" do
/// parabéns, chama `onOtherSong` (o app volta à lista de músicas dele).
Future<String?> openMusicItem(
  BuildContext context,
  MusicItemDeps args,
  MusicSummary summary,
  MusicItem item,
) async {
  final itemsStore = MusicTrackStore();
  final source = MusicTrainingSource(
    catalog: args.catalog,
    summary: summary,
    item: item,
    store: args.store,
    progress: await args.store.load(),
    itemsStore: itemsStore,
    state: await itemsStore.load(),
    deps: args.deps,
  );
  final refusal = await source.prepare();
  if (refusal != null || !context.mounted) {
    source.dispose();
    return refusal;
  }
  // A primeira vez: a camada, as etapas e a volta na hora, antes da rodada.
  await showMusicItemIntros(context, args.deps, item);
  if (!context.mounted) {
    source.dispose();
    return null;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => args.deps.exerciseScreen(source: source),
    ),
  );
  final other = source.wantsOtherSong;
  source.dispose();
  if (other && context.mounted) args.onOtherSong?.call(context);
  return null;
}
