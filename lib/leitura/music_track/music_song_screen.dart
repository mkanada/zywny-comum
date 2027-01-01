// LP24.6: a tela da música (T18, LP24 "A lista da música"). Abre ao tocar uma
// música de "Minhas músicas" e lista tudo o que dá para fazer nela: camada →
// trecho → etapa. A etapa é o exercício; a camada e o trecho só agrupam.
//
// AC07: a tela em si é `SongTrackScreen` (song_track_screen.dart), comum à trilha de
// cifra. Este arquivo a monta com as camadas da leitura pela música e com o formato
// e a abertura da etapa da trilha da música.
//
// Decisões deste passo:
// - as camadas são as que a música tem (`musicItemLayersOf`): a melodia sempre; o
//   baixo e a quinta com cifras; "todas as notas" com acompanhamento escrito ou
//   com cifras; "no tom original" quando, além disso, a transposição não é zero;
// - os trechos são os do plano da melodia (`MusicCatalog.planOf`), os mesmos nas
//   cinco camadas (LP24, "Trechos"); a música inteira é o último item de cada
//   camada, quando a música tem mais de um trecho e todos servem
//   (`MusicSongPlan.hasWhole`, no nível livre);
// - ao ler de volta o exercício, a tela relê as etapas feitas; ela mesma não grava
//   nada (quem grava a etapa feita é a fonte do item, LP24.5);
// - sem "música da vez": abrir a tela não escolhe a música (LP24, decisão 3).
import 'package:flutter/material.dart';

import 'package:zywny_comum/leitura/course/ui/exercise_deps.dart';

import 'package:zywny_comum/leitura/music_reading/music_reading.dart';

import 'music_catalog.dart';

import 'package:zywny_comum/leitura/music_track/music_celebration.dart'
    show musicItemLayerText;
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/music_track/music_layers_progress.dart';

import 'music_source.dart';

import 'package:zywny_comum/leitura/music_track/music_track_state.dart';

import 'music_texts.dart';
import 'song_track_screen.dart';

export 'song_track_screen.dart'
    show MusicSongShape, musicLayerStagesText, musicSectionText;

/// O formato da música [hash] pelo plano da melodia (o Verovio renderiza uma
/// vez); `null` se o catálogo não a lê.
Future<MusicSongShape?> musicSongShapeOf(
  MusicCatalog catalog,
  String hash,
) async {
  final plan = await catalog.planOf(hash);
  if (plan == null) return null;
  return (
    sections: [for (var i = 0; i < plan.sections.length; i++) plan.barsOf(i)],
    hasWhole: plan.hasWhole(kMusicFreeLevel),
  );
}

/// As etapas de um trecho em pontos da trilha da música: "✔ ✔ ✔ · ·" (✔ feita, ·
/// por fazer).
String musicStageDots(Set<String> done, MusicItemLayer layer, int? section) =>
    stageDotsOf(done, MusicStage.values, (stage) {
      return MusicItem(layer: layer, section: section, stage: stage).key;
    });

/// As camadas da leitura pela música de [summary], como as da lista.
List<SongLayerSpec> musicSongLayersOf(MusicSummary summary) => [
  for (final layer in musicItemLayersOf(summary))
    SongLayerSpec(
      name: layer.name,
      title: musicItemLayerText(layer),
      stages: MusicStage.values,
      itemKeyOf: (section, stage) =>
          MusicItem(layer: layer, section: section, stage: stage).key,
    ),
];

/// O item da lista que a trilha da música abre (a camada pelo nome).
MusicItem musicItemOfRef(SongItemRef ref) => MusicItem(
  layer: MusicItemLayer.values.byName(ref.layer),
  section: ref.section,
  stage: ref.stage,
);

class MusicSongScreen extends StatelessWidget {
  const MusicSongScreen({
    super.key,
    required this.catalog,
    required this.summary,
    required this.deps,
    required this.store,
    this.itemsStore,
    this.shapeOf,
    this.openItem,
    this.onOtherSong,
  });

  final MusicCatalog catalog;

  /// A música da lista.
  final MusicSummary summary;

  /// As dependências das telas de exercício (teclado, som, configurações).
  final ExerciseDeps deps;

  /// O progresso da trilha (o N de camadas feitas, que a fonte do item conta).
  final MusicLayersStore store;

  /// O "Escolher outra música" do parabéns: volta à lista de músicas do app.
  final void Function(BuildContext context)? onOtherSong;

  /// As etapas feitas. Injetável nos testes; o padrão lê o aparelho.
  final MusicTrackStore? itemsStore;

  /// O formato da música. Injetável nos testes (sem o Verovio); o padrão é
  /// [musicSongShapeOf].
  final Future<MusicSongShape?> Function()? shapeOf;

  /// Abre a etapa [item]; devolve o motivo se ela não abre. Injetável nos
  /// testes; o padrão é [openMusicItem].
  final Future<String?> Function(BuildContext context, MusicItem item)?
  openItem;

  String get _hash => summary.hash;

  /// Quem lê as etapas feitas: o injetado (os testes) ou o do aparelho. Não guarda
  /// nada: a tela da lista (`SongTrackScreen`) guarda o que lê.
  @override
  Widget build(BuildContext context) {
    final etapas = itemsStore ?? MusicTrackStore();
    return SongTrackScreen(
      title: musicTitleOf(summary),
      diagName: 'música',
      layers: musicSongLayersOf(summary),
      loadShape: () => _shapeOf(),
      loadDone: () async => (await etapas.load()).doneOf(_hash),
      openItem: (context, ref) => _open(context, musicItemOfRef(ref)),
    );
  }

  /// O formato: o injetado (os testes) ou o plano da melodia.
  Future<MusicSongShape?> _shapeOf() {
    final shapeOf = this.shapeOf;
    return shapeOf != null ? shapeOf() : musicSongShapeOf(catalog, _hash);
  }

  /// Abre a etapa [item]: a injetada (os testes) ou a fonte da trilha.
  Future<String?> _open(BuildContext context, MusicItem item) {
    final openItem = this.openItem;
    return openItem != null
        ? openItem(context, item)
        : openMusicItem(
            context,
            (
              deps: deps,
              store: store,
              catalog: catalog,
              onOtherSong: onOtherSong,
            ),
            summary,
            item,
          );
  }
}
