// LP24.6: a linha de cada música na lista de "Minhas músicas" (Dart puro, sem
// Flutter): o progresso da música, as camadas feitas das que ela tem (`musicItemLayersOf`)
// e as etapas feitas de todas as que ela tem.
//
// Decisões deste passo (LP24.8: saíram o selo e os treinos do LP23, `MusicLine`,
// `MusicSeal` e `musicCurrentLayer`, porque a trilha não tem mais camada aberta por vez):
// - a linha não renderiza nada: o número de trechos é o do resumo guardado
//   (`MusicSummary.sectionLevels`, um por trecho do plano) e a música inteira
//   entra quando há mais de um trecho. A tela da música, que lê o plano, usa
//   `MusicSongPlan.hasWhole` (que também pede todos os trechos no nível livre); a
//   diferença só aparece numa música com trecho que não serve, e aí a camada
//   não fica feita em nenhuma das duas contas;
// - a etapa feita de uma camada que a música não tem (uma chave velha) não conta.
import 'package:zywny_comum/leitura/music_reading/music_reading.dart';

import 'package:zywny_comum/leitura/music_track/music_item.dart';

import 'song_list_progress.dart';

/// O progresso de uma música na trilha (LP24.6): as camadas feitas das que ela
/// tem, e as etapas feitas de todas as que ela tem.
class MusicSongProgress {
  const MusicSongProgress({
    required this.layers,
    required this.layersDone,
    required this.stages,
    required this.stagesDone,
  });

  final int layers;
  final int layersDone;
  final int stages;
  final int stagesDone;

  /// A fração das etapas feitas (0 a 1); 0 numa música sem etapa.
  double get share => stages == 0 ? 0 : stagesDone / stages;
}

/// Uma música na lista de "Minhas músicas" (LP24.6): o resumo e o progresso
/// (`null` se a música não serve, ou não lê).
class MusicSongLine {
  const MusicSongLine({required this.summary, this.progress, this.name});

  final MusicSummary summary;
  final MusicSongProgress? progress;

  /// O nome da música na coleção aberta (`MusicShelf`); `null` é o título dela.
  final String? name;

  /// A mesma linha com o nome [name].
  MusicSongLine named(String? name) =>
      MusicSongLine(summary: summary, progress: progress, name: name);

  String get hash => summary.hash;
}

/// As linhas de [all] com o progresso de [state], na ordem da coleção (a lista
/// ordena depois).
List<MusicSongLine> musicSongLinesOf(
  List<MusicSummary> all,
  SongListProgress state,
) => [
  for (final summary in all)
    MusicSongLine(
      summary: summary,
      progress: musicSongProgressOf(summary, state.doneOf(summary.hash)),
    ),
];

/// O progresso da música [summary] com as etapas feitas [done] (as chaves de
/// `MusicItem`); `null` se ela não serve (ver o arquivo).
MusicSongProgress? musicSongProgressOf(MusicSummary summary, Set<String> done) {
  if (!summary.passes) return null;
  final sections = summary.sectionLevels.length;
  final hasWhole = sections > 1;
  final layers = musicItemLayersOf(summary);
  var layersDone = 0;
  var stages = 0;
  var stagesDone = 0;
  for (final layer in layers) {
    final items = musicItemsOf(layer, sections: sections, hasWhole: hasWhole);
    stages += items.length;
    stagesDone += items.where((item) => done.contains(item.key)).length;
    if (musicLayerDone(done, layer, sections: sections, hasWhole: hasWhole)) {
      layersDone++;
    }
  }
  return MusicSongProgress(
    layers: layers.length,
    layersDone: layersDone,
    stages: stages,
    stagesDone: stagesDone,
  );
}

/// "1 de 5 camadas", "0 de 1 camada".
String musicLayersProgressText(MusicSongProgress p) =>
    '${p.layersDone} de ${p.layers} ${p.layers == 1 ? 'camada' : 'camadas'}';

/// "12 de 150 etapas", "0 de 5 etapas".
String musicStagesProgressText(MusicSongProgress p) =>
    '${p.stagesDone} de ${p.stages} ${p.stages == 1 ? 'etapa' : 'etapas'}';
