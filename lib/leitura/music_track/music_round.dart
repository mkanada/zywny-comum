// LP24.3: a rodada de um item da trilha da música (camada, trecho, etapa), a
// única rodada da trilha desde o LP24.8 (o nome `musicRound`). Também guarda o
// arquivo da rodada (`MusicRoundFile`), o nome do tom (`musicKeyLabel`) e o nome
// do arquivo (`musicRoundFileName`), que as outras rodadas da trilha usam.
//
// Decisões deste passo:
// - o modo e o andamento saem da etapa: "só notas" é o modo espera (o andamento
//   não vale), "notas e duração" (`hold`, ND10) espera e segura cada nota no
//   andamento de 50% (`MusicStage.mode`, `MusicStage.speed`), e 50, 75, 90 e 100%
//   são tempo real na fração do escrito. O aluno toca **toda** a parte dele da
//   camada no trecho (a etapa não diz mais quanto), com a contagem de um compasso
//   antes no tempo real;
// - a música inteira é o item sem trecho (`MusicItem.section == null`), com as
//   mesmas seis etapas, e só existe quando a música tem mais de um trecho e
//   todos servem (`MusicSongPlan.hasWhole`);
// - nas camadas `all` e `original` todas as notas do trecho são do aluno
//   (`everyNoteRunsOf`) e o app não toca nada (`appNotes` vazio). Elas pedem o
//   plano do arquivo delas (não o MEI do baixo do LM16, cuja pauta de fá é o
//   baixo gerado): o original com acompanhamento escrito, ou o MEI com a mão
//   esquerda em acordes pelas cifras (LP24.4; `MusicCatalog.planOf(layer:)` e
//   `itemFileOf`). Só se montam se esse plano tem mão esquerda
//   (`musicHasWrittenAccompaniment` sobre a peça do plano): sem cifras e sem
//   acompanhamento escrito, ou sem o MEI (a Web), a rodada é recusada;
// - a `original` desenha sem `transpose` (o plano dela é o da leitura sem
//   transpor, para os ids baterem) e o nome do tom vem da armadura que o Verovio
//   desenhou (`writtenKeyReaderOf`, por [musicOriginalKeyLabelOf]), nunca do XML.
//   Sem transposição (`0`), a camada não existe (LP24, ponto em aberto 4);
// - a rodada liga a volta na hora (`rewindOnError`) e leva o número que a
//   partitura mostra em cada compasso (`measureLabels`, o `n` do Verovio) para o
//   aviso "Compasso 5: de novo".
import 'dart:typed_data';

import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_music/transposition.dart';

import '../course/exercise/score_round.dart';

import 'package:zywny_comum/leitura/course/exercise/measure_counter.dart';

import 'package:zywny_comum/leitura/course/score/score_key.dart';

import 'package:zywny_comum/leitura/music_reading/music_reading.dart';

import 'package:zywny_comum/leitura/music_track/music_item.dart';

/// O nome do tom da rodada: do M1 ao M5 é sempre um destes (LP00, decisão 10).
String musicKeyLabel(bool minor) => minor ? 'Lá menor' : 'Dó maior';

/// O arquivo da rodada: os bytes originais da coleção, o nome, a transposição do
/// medidor e o tom.
typedef MusicRoundFile = ({
  Uint8List bytes,
  String fileName,
  String transpose,
  bool minor,
});

/// O nome do arquivo de uma rodada da música: `.xml` vira `.musicxml` (a extensão
/// que o formato do curso usa para MusicXML); o resto fica como está.
String musicRoundFileName(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.xml')) {
    return '${fileName.substring(0, fileName.length - 4)}.musicxml';
  }
  return fileName;
}

/// Por que a rodada de um item não se monta.
enum MusicItemRefusal {
  /// O trecho não existe no plano, ou não serve no nível livre.
  noSection,

  /// A música inteira pede mais de um trecho, e que todos sirvam.
  noWhole,

  /// As camadas `all` e `original` sem mão esquerda: a música não tem
  /// acompanhamento escrito nem cifras para gerá-la, ou o aparelho não lê as
  /// cifras (a Web, sem o MEI do Verovio).
  noWrittenAccompaniment,

  /// A camada `original` numa música que não foi transposta (seria a `all`).
  untransposed,

  /// A camada `original` sem o nome do tom original ([musicOriginalKeyLabelOf]).
  noOriginalKey;

  /// O motivo, em uma frase.
  String get text => switch (this) {
    MusicItemRefusal.noSection => 'Este trecho não existe nesta música.',
    MusicItemRefusal.noWhole =>
      'A música inteira só existe quando a música tem mais de um trecho.',
    MusicItemRefusal.noWrittenAccompaniment =>
      'Esta música não tem acompanhamento escrito nem cifras para gerar a mão '
          'esquerda (ou este aparelho ainda não as lê).',
    MusicItemRefusal.untransposed =>
      'Esta música já está no tom de dó maior ou lá menor: o tom original é o '
          'mesmo.',
    MusicItemRefusal.noOriginalKey => 'Não deu para ler o tom original.',
  };
}

/// A rodada de um item: montada, ou recusada com o motivo.
sealed class MusicItemRoundOutcome {
  const MusicItemRoundOutcome();
}

/// A rodada montada.
final class MusicItemRoundReady extends MusicItemRoundOutcome {
  const MusicItemRoundReady(this.round);

  final ScoreRound round;
}

/// A rodada que não se monta, e por quê.
final class MusicItemRoundRefused extends MusicItemRoundOutcome {
  const MusicItemRoundRefused(this.reason);

  final MusicItemRefusal reason;
}

/// A rodada do [item] da música [plan], com o arquivo [file] (ver o arquivo).
/// [originalKeyLabel] é o nome do tom original ([musicOriginalKeyLabelOf]); só a
/// camada `original` o pede.
MusicItemRoundOutcome musicRound({
  required MusicSongPlan plan,
  required MusicRoundFile file,
  required MusicItem item,
  String? originalKeyLabel,
}) {
  final refusal = _refusalOf(plan, file, item, originalKeyLabel);
  if (refusal != null) return MusicItemRoundRefused(refusal);
  final section = item.section;
  final bars = section == null ? plan.wholeBars : plan.barsOf(section);
  final runs = musicItemRunsOf(plan, item.layer, section);
  final student = {
    for (final run in runs)
      for (final note in run.notes) note.id,
  };
  final everything = _playsEverything(item.layer);
  final original = item.layer == MusicItemLayer.original;
  final speed = item.stage.speed;
  return MusicItemRoundReady(
    ScoreRound(
      bytes: file.bytes,
      fileName: musicRoundFileName(file.fileName),
      mode: item.stage.mode,
      hand: Hand.ambas,
      speed: speed ?? 1.0,
      measures: MeasureRange(bars.from, bars.to),
      transpose: original ? null : file.transpose,
      keyLabel: original ? originalKeyLabel : musicKeyLabel(file.minor),
      appNotes: everything ? const {} : plan.appIdsFor(student),
      freeNotes: plan.piece.ornamented,
      stableIds: true,
      studentRuns: [
        for (final run in runs) [for (final note in run.notes) note.id],
      ],
      rewindOnError: true,
      // A escada de repetição (LP25): os andamentos da etapa (`kMusicStageSpeeds`),
      // os menores que o da etapa.
      repeatSpeeds: kMusicStageSpeeds,
      measureLabels: {
        for (final measure in plan.piece.measures)
          if (measure.id.isNotEmpty) measure.id: measure.label,
      },
    ),
  );
}

/// Os trechos do aluno na camada [layer] do trecho [section] (`null` é a música
/// inteira: os de todos os trechos, na ordem da música). Nas camadas `all` e
/// `original`, todas as notas; nas outras, o que o LP23 dá
/// (`MusicSongPlan.runsOf`, no nível livre).
List<MusicRun> musicItemRunsOf(
  MusicSongPlan plan,
  MusicItemLayer layer,
  int? section,
) {
  final everything = _playsEverything(layer);
  final sections = section != null
      ? [section]
      : everything
      ? [for (var i = 0; i < plan.sections.length; i++) i]
      : plan.sectionsFor(kMusicFreeLevel);
  return [
    for (final i in sections)
      ...everything
          ? plan.everyNoteRunsOf(i)
          : plan.runsOf(i, kMusicFreeLevel, layer: _songLayerOf(layer)),
  ];
}

/// Os ids do aluno na camada [layer] do trecho [section] (`null` é a música
/// inteira), como [musicItemRunsOf].
Set<String> musicItemStudentIds(
  MusicSongPlan plan,
  MusicItemLayer layer,
  int? section,
) => {
  for (final run in musicItemRunsOf(plan, layer, section))
    for (final note in run.notes) note.id,
};

/// O nome do tom original da música do [file] (sem a transposição): a armadura
/// que o Verovio desenhou ([reader], `writtenKeyReaderOf`) e o modo da música
/// (`MusicRoundFile.minor`; a transposição não muda o modo).
Future<String> musicOriginalKeyLabelOf(
  WrittenKeyReader reader,
  MusicRoundFile file,
) async => musicOriginalKeyLabel(
  await reader(file.bytes, file.fileName),
  minor: file.minor,
);

/// O nome do tom de armadura [key]: "Fá maior", "Ré menor" (a armadura do menor
/// é a do maior três quintas à frente da tônica).
String musicOriginalKeyLabel(WrittenKey key, {required bool minor}) {
  final tonicFifths = minor ? key.fifths + 3 : key.fifths;
  return '${Transposition.keyName(tonicFifths)} ${minor ? 'menor' : 'maior'}';
}

/// O aluno toca todas as notas (o app nada): as camadas `all` e `original`.
bool _playsEverything(MusicItemLayer layer) =>
    layer == MusicItemLayer.all || layer == MusicItemLayer.original;

/// A camada do LP23 que dá a parte do aluno de [layer] (a melodia, o baixo e a
/// quinta; as outras não passam por aqui).
MusicLayer _songLayerOf(MusicItemLayer layer) => switch (layer) {
  MusicItemLayer.bass => MusicLayer.bass,
  MusicItemLayer.fifth => MusicLayer.fifth,
  _ => MusicLayer.melody,
};

/// Por que a rodada de [item] não se monta, ou `null` se monta.
MusicItemRefusal? _refusalOf(
  MusicSongPlan plan,
  MusicRoundFile file,
  MusicItem item,
  String? originalKeyLabel,
) {
  final section = item.section;
  if (section == null) {
    if (!plan.hasWhole(kMusicFreeLevel)) return MusicItemRefusal.noWhole;
  } else if (!plan.sectionsFor(kMusicFreeLevel).contains(section)) {
    return MusicItemRefusal.noSection;
  }
  if (!_playsEverything(item.layer)) return null;
  if (!musicHasWrittenAccompaniment(plan.piece)) {
    return MusicItemRefusal.noWrittenAccompaniment;
  }
  if (item.layer != MusicItemLayer.original) return null;
  if (file.transpose == const MusicTransposition(0).verovio) {
    return MusicItemRefusal.untransposed;
  }
  if (originalKeyLabel == null) return MusicItemRefusal.noOriginalKey;
  return null;
}
