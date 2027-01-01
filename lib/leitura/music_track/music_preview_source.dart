// LP17, LP23.8d: o "Ouvir" da lista de "Minhas músicas" (T18, LP23 decisão 13).
// A música da própria linha tocada na tela do exercício, parada à vista. Não
// conta como rodada: não avalia, não pede o teclado e não grava nada (nem o
// progresso, nem as etapas feitas, nem a música da vez).
//
// Decisões deste passo:
// - a música toca inteira (a melodia de todos os trechos que servem, na
//   numeração da rodada) no andamento escrito, com o que o app toca. Não é uma
//   etapa da trilha: a música inteira de um trecho só não é item (LP24.8), e o
//   "Ouvir" toca a música mesmo assim;
// - "Reiniciar" (o botão de depois da rodada) toca a mesma música de novo: não
//   sorteia outra; "Ouvir de novo" também (`repeatRound`);
// - a música que não pode tocar (recusa do filtro 1, arquivo que
//   não lê, Verovio que não dá o plano, trecho vazio) não abre a tela:
//   `musicListenOf` devolve o motivo em texto, e a lista o mostra;
// - o molde é o da trilha (`MusicTrainingSource`), sem as partes que avaliam.
import 'dart:math';

import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_course_format/course_model.dart';

import 'package:zywny_comum/leitura/course/exercise/course_use.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';

import 'package:zywny_comum/leitura/course/ui/exercise_source.dart';

import 'package:zywny_comum/leitura/music_reading/music_reading.dart';

import 'package:zywny_comum/leitura/music_track/music_item.dart';

import 'package:zywny_comum/leitura/music_track/music_round.dart';

import 'music_catalog.dart';
import 'music_texts.dart';

/// O motivo de não tocar que vale quando o plano não sai (o arquivo sumiu, ou a
/// numeração da música não liga).
const _cantPrepare =
    'Não dá para ouvir esta música: não consegui prepará-la (o arquivo '
    'sumiu ou a numeração não liga).';

/// O motivo, pelo resumo (sem o Verovio), de a música [summary] não tocar: a
/// recusa do filtro 1 ou o arquivo que não lê. `null` se
/// pode tocar.
String? musicListenRefusalOf(MusicSummary summary) {
  if (summary.error != null) {
    return 'Não dá para ouvir esta música: não deu para ler o arquivo.';
  }
  if (summary.rejections.isNotEmpty) {
    return 'Não dá para ouvir esta música: ${musicRefusalText(summary)}.';
  }
  return null;
}

/// O resultado de [musicListenOf]: a fonte da prévia, ou o motivo de não tocar.
typedef MusicListen = ({ExerciseSource? source, String? refusal});

/// A prévia de [summary] (o "Ouvir" da linha): lê o plano e o arquivo pelo
/// catálogo (o Verovio). Se a música não pode tocar, devolve o motivo e nenhuma
/// fonte.
Future<MusicListen> musicListenOf(
  MusicSummary summary,
  MusicCatalog catalog,
) async {
  final refusal = musicListenRefusalOf(summary);
  if (refusal != null) return (source: null, refusal: refusal);
  try {
    final plan = await catalog.planOf(summary.hash);
    if (plan == null) return (source: null, refusal: _cantPrepare);
    final bytes = await catalog.roundBytesOf(summary.hash, kMusicFreeLevel);
    if (bytes == null) return (source: null, refusal: _cantPrepare);
    if (plan.sectionsFor(kMusicFreeLevel).isEmpty) {
      return (
        source: null,
        refusal:
            'Não dá para ouvir esta música: ela não tem trecho para tocar.',
      );
    }
    return (
      source: MusicPreviewSource(
        summary: summary,
        plan: plan,
        file: (
          bytes: bytes,
          fileName: musicDerivedName(summary.name),
          transpose: summary.transpose,
          minor: summary.minor,
        ),
      ),
      refusal: null,
    );
  } on Object {
    return (source: null, refusal: _cantPrepare);
  }
}

class MusicPreviewSource extends ExerciseSource {
  MusicPreviewSource({
    required this.summary,
    required this.plan,
    required this.file,
  });

  /// A música da linha, o plano dela e o arquivo da rodada (o que
  /// `musicListenOf` leu).
  final MusicSummary summary;
  final MusicSongPlan plan;
  final MusicRoundFile file;

  @override
  String get title => musicTitleOf(summary);

  @override
  String get id => 'ouvir';

  @override
  String get goal => 'só ouvindo, sem contar';

  @override
  bool get needsMidi => false;

  /// A partitura se vê sem teclado; o play só toca a música.
  @override
  bool get canViewWithoutKeyboard => true;

  @override
  bool get listenOnly => true;

  @override
  bool get isQuestion => false;

  @override
  bool get isRealtime => true;

  @override
  bool get canRepeatRound => true;

  @override
  String get nextRoundLabel => 'Reiniciar';

  /// "Reiniciar" toca a mesma música de novo.
  @override
  Future<ExerciseRound> nextRound(Random rng, {int roundIndex = 0}) async =>
      _build();

  @override
  Future<ExerciseRound> repeatRound() async => _build();

  /// A música inteira, no andamento escrito, com a parte do aluno em azul: a
  /// melodia de todos os trechos que servem (`musicItemRunsOf`, sem camada).
  ExerciseRound _build() {
    final runs = musicItemRunsOf(plan, MusicItemLayer.melody, null);
    final bars = plan.wholeBars;
    return ScoreRound(
      bytes: file.bytes,
      fileName: musicRoundFileName(file.fileName),
      mode: PlayMode.realtime,
      hand: Hand.ambas,
      speed: kMusicSpeedCeiling,
      measures: MeasureRange(bars.from, bars.to),
      transpose: file.transpose,
      keyLabel: musicKeyLabel(file.minor),
      appNotes: plan.appIdsFor({
        for (final run in runs)
          for (final note in run.notes) note.id,
      }),
      freeNotes: plan.piece.ornamented,
      stableIds: true,
      studentRuns: [
        for (final run in runs) [for (final note in run.notes) note.id],
      ],
    );
  }

  /// O veredito não avalia: a prévia não é uma rodada.
  @override
  PassVerdict verdict(List<RoundResult> history) => const PassVerdict(
    roundPassed: false,
    streak: 0,
    exercisePassed: false,
    reason: 'prévia',
  );

  /// A prévia não grava nada.
  @override
  Future<void> recordRound(RoundResult result) async {}

  /// A prévia leva "Use este exercício", como a da trilha (regra do `CLAUDE.md`).
  @override
  CourseUse? courseUseOf(ExerciseRound round) => round is ScoreRound
      ? scoreCourseUse(round, title: musicCourseTitle(title), accuracy: 100)
      : null;
}
