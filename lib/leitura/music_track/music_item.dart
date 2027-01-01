// LP24.1: o modelo novo da trilha da música (Dart puro, sem Flutter). Um item é
// uma camada, um trecho (ou a música inteira) e uma etapa. Fica feito com 2
// passadas limpas seguidas; a conta dessas passadas vive na tela, não aqui.
//
// Decisões deste passo:
// - a camada é `MusicItemLayer`, e não `MusicLayer`: este nome é o da enum do
//   plano da música (`music_song_plan.dart`, a melodia, o baixo e a quinta, que a
//   medida e `runsOf` usam). A etapa é `MusicStage` (LP24.8, a renomeação do LP24.1);
// - o trecho na chave é o índice do trecho na música (`MusicSongPlan.sections`);
//   a música inteira é `inteira`. Chave não canônica (`01`, `+1`) não é item;
// - quais camadas a música tem sai do `MusicSummary` que já existe (cifras pelo
//   `bassBlock`, transposição pelo `transpose`) e o acompanhamento escrito pelo
//   `hasWrittenAccompaniment` (LP24.4; antes era um parâmetro).
import 'package:meta/meta.dart';
import 'package:zywny_course_format/course_model.dart';

import 'package:zywny_comum/leitura/music_reading/music_reading.dart';

/// Passadas limpas seguidas para fechar uma etapa (LP24, decisão 4).
const kMusicCleanStreak = 2;

/// O andamento das etapas de 50, 75, 90 e 100%, como fração do escrito (LP24,
/// decisão 12): fixo, sem subir.
const kMusicStageSpeeds = [0.5, 0.75, 0.9, 1.0];

/// O trecho da música inteira na chave de gravação.
const kMusicWholeKey = 'inteira';

/// As camadas de um item (LP24, decisão 2). `melody`, `bass` e `fifth` deixam o
/// app tocar o resto; `all` e `original` são todas as notas do aluno (o app não
/// toca nada), a primeira no tom transposto e a segunda no tom do arquivo.
enum MusicItemLayer { melody, bass, fifth, all, original }

/// As seis etapas de um trecho (LP24, decisão 3; ND10 acrescentou a `hold`). O
/// "só notas" é em modo espera, sem andamento. A "notas e duração" (`hold`, ND00)
/// espera cada nota e só a fecha quando ela foi segurada pelo tempo dela, no
/// andamento de 50%. As outras tocam em tempo real na fração do escrito de [speed].
enum MusicStage {
  notes,
  hold,
  s50,
  s75,
  s90,
  s100;

  /// O andamento desta etapa, como fração do escrito; `null` no "só notas". A
  /// `hold` tem o andamento de 50%: a duração de cada nota depende dele.
  double? get speed => switch (this) {
    MusicStage.notes => null,
    MusicStage.hold => kMusicStageSpeeds[0],
    MusicStage.s50 => kMusicStageSpeeds[0],
    MusicStage.s75 => kMusicStageSpeeds[1],
    MusicStage.s90 => kMusicStageSpeeds[2],
    MusicStage.s100 => kMusicStageSpeeds[3],
  };

  /// O modo da rodada desta etapa: "só notas" espera (`wait`), "notas e duração"
  /// espera e segura (`hold`), as outras tocam (`realtime`).
  PlayMode get mode => switch (this) {
    MusicStage.notes => PlayMode.wait,
    MusicStage.hold => PlayMode.hold,
    MusicStage.s50 => PlayMode.realtime,
    MusicStage.s75 => PlayMode.realtime,
    MusicStage.s90 => PlayMode.realtime,
    MusicStage.s100 => PlayMode.realtime,
  };
}

/// Um item da trilha: a camada, o trecho e a etapa. [section] é o índice do trecho
/// na música; `null` é a música inteira.
@immutable
class MusicItem {
  const MusicItem({required this.layer, required this.stage, this.section});

  /// Lê a chave de gravação (`camada/trecho/etapa`). Devolve `null` se a chave
  /// não é de um item: partes que não existem, trecho negativo ou sem a forma
  /// canônica (`01`, `+1`).
  static MusicItem? tryParse(String key) {
    final parts = key.split('/');
    if (parts.length != 3) return null;
    final layer = MusicItemLayer.values.asNameMap()[parts[0]];
    final stage = MusicStage.values.asNameMap()[parts[2]];
    if (layer == null || stage == null) return null;
    final int? section;
    if (parts[1] == kMusicWholeKey) {
      section = null;
    } else {
      final index = int.tryParse(parts[1]);
      if (index == null || index < 0) return null;
      section = index;
    }
    final item = MusicItem(layer: layer, stage: stage, section: section);
    return item.key == key ? item : null;
  }

  final MusicItemLayer layer;

  /// O índice do trecho na música; `null` é a música inteira.
  final int? section;

  final MusicStage stage;

  /// A chave de gravação: `camada/trecho/etapa` (o trecho é o índice, ou
  /// `inteira`). É ela que o estado guarda como feita.
  String get key => '${layer.name}/${section ?? kMusicWholeKey}/${stage.name}';

  @override
  bool operator ==(Object other) => other is MusicItem && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => key;
}

/// Os itens de uma camada numa música: cada trecho (índices de 0 a `sections - 1`)
/// e, se [hasWhole], a música inteira. Cada trecho tem as seis etapas, na ordem.
List<MusicItem> musicItemsOf(
  MusicItemLayer layer, {
  required int sections,
  required bool hasWhole,
}) => [
  for (var section = 0; section < sections; section++)
    for (final stage in MusicStage.values)
      MusicItem(layer: layer, section: section, stage: stage),
  if (hasWhole)
    for (final stage in MusicStage.values)
      MusicItem(layer: layer, stage: stage),
];

/// A etapa [item] está feita? [done] são as chaves dos itens feitos da música.
bool musicItemDone(Set<String> done, MusicItem item) => done.contains(item.key);

/// O trecho [section] da camada [layer] está feito: as suas seis etapas. `null`
/// em [section] é a música inteira.
bool musicSectionDone(Set<String> done, MusicItemLayer layer, int? section) =>
    MusicStage.values.every(
      (stage) => done.contains(
        MusicItem(layer: layer, section: section, stage: stage).key,
      ),
    );

/// A camada [layer] está feita: todos os seus itens, os trechos e, se entra, a
/// música inteira. Uma música sem trecho não tem camada feita.
bool musicLayerDone(
  Set<String> done,
  MusicItemLayer layer, {
  required int sections,
  required bool hasWhole,
}) {
  final items = musicItemsOf(layer, sections: sections, hasWhole: hasWhole);
  return items.isNotEmpty && items.every((item) => done.contains(item.key));
}

/// As camadas que a música de [summary] tem, na ordem do enum (LP24, "Quais
/// camadas a música tem"):
/// - `melody` sempre;
/// - `bass` e `fifth` só com cifras (sem `bassBlock`, como no LP23);
/// - `all` com acompanhamento escrito ou com cifras (estas geram a mão esquerda,
///   LP24.4);
/// - `original` quando a transposição não é zero, e só se `all` existe (sem
///   acompanhamento escrito nem cifras, a música tem só a melodia).
///
/// O acompanhamento escrito (a pauta de fá com notas, vista pela `MusicPiece` do
/// original) é o `MusicSummary.hasWrittenAccompaniment` (LP24.4).
List<MusicItemLayer> musicItemLayersOf(MusicSummary summary) {
  final hasChords = summary.bassBlock == null;
  final hasAll = summary.hasWrittenAccompaniment || hasChords;
  final transposed = summary.transpose != const MusicTransposition(0).verovio;
  return [
    MusicItemLayer.melody,
    if (hasChords) ...[MusicItemLayer.bass, MusicItemLayer.fifth],
    if (hasAll) MusicItemLayer.all,
    if (hasAll && transposed) MusicItemLayer.original,
  ];
}
