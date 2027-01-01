// AC07 do AC00: a tela de uma música por camada → trecho → etapa, comum às trilhas
// de música ("Leitura pela música", LP24.6, e "Tocar pela cifra", AC07). Não sabe de
// que trilha é: recebe as camadas (`SongLayerSpec`), o formato da música, as etapas
// feitas e a abertura de uma etapa. Quem monta a tela com a trilha é
// `MusicSongScreen` (music_song_screen.dart) e `ChordSongScreen` (chord_play).
//
// Decisões deste passo (o comportamento é o do LP24.6, sem mudança para a leitura):
// - tocar numa camada ou num trecho expande ou recolhe o grupo, sem tocar nada. Ao
//   abrir, a primeira camada por fazer vem expandida; os trechos começam recolhidos,
//   com as etapas em pontos (✔ feita);
// - tocar numa etapa abre o exercício dela (`openItem`), feita ou não. Se não abre, a
//   tela diz o motivo. Ao voltar, relê as etapas feitas; ela mesma não grava nada;
// - a `header` (opcional) fica logo acima das camadas: é onde a trilha de cifra põe
//   os acordes que a música usa e o atalho para "Acordes pela cifra";
// - as chaves de tela são as de sempre (`camada-<nome>`, `trecho-<nome>-<trecho>`,
//   `etapa-<chave>`), para os testes da lista.
// - BL21: o estado (etapas feitas, formato, o que está aberto, a etapa em abertura)
//   é do `SongTrackCubit` (song_track_cubit.dart), criado aqui com `BlocProvider`. A
//   tela só desenha e repassa os toques.
import 'package:flutter/material.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/diag/diag_screens.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'package:zywny_comum/leitura/music_track/music_item.dart';

import 'package:zywny_comum/leitura/music_track/music_line.dart';

import 'music_source.dart' show musicItemStageText;

import 'package:zywny_comum/leitura/music_track/song_track_cubit.dart';

export 'package:zywny_comum/leitura/music_track/song_track_cubit.dart'
    show
        MusicSongShape,
        SongItemRef,
        SongLayerSpec,
        musicLayerStagesText,
        musicSectionText,
        stageDotsOf;

/// A tela de uma música: as camadas, os trechos e as etapas (ver o arquivo).
class SongTrackScreen extends StatelessWidget {
  const SongTrackScreen({
    super.key,
    required this.title,
    required this.diagName,
    required this.layers,
    required this.loadShape,
    required this.loadDone,
    required this.openItem,
    this.header,
  });

  /// O título da barra (o nome da música).
  final String title;

  /// O nome da tela no log de bug (`DiagScreen`).
  final String diagName;

  /// As camadas que a música tem, na ordem da lista.
  final List<SongLayerSpec> layers;

  /// O formato da música (os trechos); `null` se não se lê.
  final Future<MusicSongShape?> Function() loadShape;

  /// As chaves dos itens feitos, de novo a cada volta do exercício.
  final Future<Set<String>> Function() loadDone;

  /// Abre o exercício de [item]; devolve o motivo se ele não abre.
  final Future<String?> Function(BuildContext context, SongItemRef item)
  openItem;

  /// O que fica acima das camadas (os acordes da música, na trilha de cifra).
  final Widget? header;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        SongTrackCubit(layers: layers, loadShape: loadShape, loadDone: loadDone)
          ..load(first: true),
    child: _SongTrackView(screen: this),
  );
}

/// A página: lê o estado do [SongTrackCubit] acima dela e repassa os toques.
class _SongTrackView extends StatelessWidget {
  const _SongTrackView({required this.screen});

  final SongTrackScreen screen;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return DiagScreen(
      name: screen.diagName,
      child: Scaffold(
        backgroundColor: t.colors.background,
        appBar: AppBar(
          backgroundColor: t.colors.panelSide,
          surfaceTintColor: Colors.transparent,
          title: Text(
            screen.title,
            style: t.text.section,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: ZSafeSides(
          child: BlocBuilder<SongTrackCubit, SongTrackState>(
            builder: (context, state) => state.loading
                ? const Center(child: CircularProgressIndicator())
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(
                          t.space.l,
                          t.space.l,
                          t.space.l,
                          t.space.xl + MediaQuery.paddingOf(context).bottom,
                        ),
                        children: _children(context, state),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  List<Widget> _children(BuildContext context, SongTrackState state) {
    final t = context.zt;
    final shape = state.shape;
    if (shape == null) {
      return [Text('Não consegui ler esta música.', style: t.text.caption)];
    }
    final progress = _progressOf(state, shape);
    return [
      ?screen.header,
      if (screen.header != null) const ZGap(ZSpace.m),
      Text(
        '${musicLayersProgressText(progress)} · '
        '${musicStagesProgressText(progress)}',
        style: t.text.caption,
      ),
      const ZGap(ZSpace.l),
      for (final layer in screen.layers)
        ..._layerRows(context, state, layer, shape),
    ];
  }

  /// A conta da música inteira: camadas feitas e etapas feitas de todas as camadas.
  MusicSongProgress _progressOf(SongTrackState state, MusicSongShape shape) {
    var layersDone = 0;
    var stages = 0;
    var stagesDone = 0;
    for (final layer in screen.layers) {
      final items = songItemsOf(layer, shape);
      stages += items.length;
      stagesDone += items.where((item) => state.done.contains(item.key)).length;
      if (layerDoneOf(layer, shape, state.done)) layersDone++;
    }
    return MusicSongProgress(
      layers: screen.layers.length,
      layersDone: layersDone,
      stages: stages,
      stagesDone: stagesDone,
    );
  }

  /// A camada [layer]: o nome, a conta das etapas e, expandida, os trechos.
  List<Widget> _layerRows(
    BuildContext context,
    SongTrackState state,
    SongLayerSpec layer,
    MusicSongShape shape,
  ) {
    final items = songItemsOf(layer, shape);
    final done = items.where((item) => state.done.contains(item.key)).length;
    final open = state.openLayers.contains(layer.name);
    final cubit = context.read<SongTrackCubit>();
    final t = context.zt;
    return [
      Padding(
        padding: EdgeInsets.only(bottom: t.space.s),
        // O fundo fica no `Material` da própria linha, não no do `Scaffold` (a cor
        // do `ListTile` pinta no `Material` de cima, fora do recorte da rolagem, e a
        // linha que sobe aparecia por cima do cabeçalho), como em `_MusicRow`.
        child: _RowSurface(
          child: ListTile(
            key: ValueKey('camada-${layer.name}'),
            onTap: () => cubit.toggleLayer(layer.name),
            title: Text(
              layer.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              layerDoneOf(layer, shape, state.done)
                  ? 'feita · ${musicLayerStagesText(done, items.length)}'
                  : musicLayerStagesText(done, items.length),
            ),
            trailing: Icon(open ? Icons.expand_less : Icons.expand_more),
          ),
        ),
      ),
      if (open)
        for (final section in songSectionsOf(shape))
          ..._sectionRows(context, state, layer, section),
    ];
  }

  /// O trecho [section] da camada [layer]: o nome, as etapas em pontos e, expandido,
  /// os botões das etapas.
  List<Widget> _sectionRows(
    BuildContext context,
    SongTrackState state,
    SongLayerSpec layer,
    SongSection section,
  ) {
    final open = state.openSections.contains((layer.name, section.index));
    final cubit = context.read<SongTrackCubit>();
    final t = context.zt;
    return [
      Padding(
        padding: EdgeInsets.only(left: t.space.l, bottom: t.space.s),
        // O mesmo fundo de `_layerRows`: o `Material` da linha, não a cor do `ListTile`.
        child: _RowSurface(
          child: ListTile(
            key: ValueKey(
              'trecho-${layer.name}-${section.index ?? kMusicWholeKey}',
            ),
            dense: true,
            onTap: () => cubit.toggleSection(layer.name, section.index),
            title: Text(musicSectionText(section.index, section.bars)),
            trailing: Text(
              stageDotsOf(
                state.done,
                layer.stages,
                (stage) => layer.itemKeyOf(section.index, stage),
              ),
              style: const TextStyle(letterSpacing: 1),
            ),
          ),
        ),
      ),
      if (open)
        Padding(
          padding: EdgeInsets.only(left: t.space.xxl, bottom: t.space.m),
          child: Wrap(
            spacing: t.space.s,
            runSpacing: t.space.s,
            children: [
              for (final stage in layer.stages)
                _stageButton(context, state, (
                  layer: layer.name,
                  section: section.index,
                  stage: stage,
                  key: layer.itemKeyOf(section.index, stage),
                )),
            ],
          ),
        ),
    ];
  }

  /// O botão de uma etapa: abre o exercício dela (feita ou não).
  Widget _stageButton(
    BuildContext context,
    SongTrackState state,
    SongItemRef item,
  ) {
    final done = state.done.contains(item.key);
    final text = musicItemStageText(item.stage);
    return OutlinedButton(
      key: ValueKey('etapa-${item.key}'),
      onPressed: state.busy ? null : () => _open(context, item),
      child: Text(done ? '✔ $text' : text),
    );
  }

  /// Abre a etapa [item]; se não abre, diz o motivo. Ao voltar, relê as etapas feitas.
  Future<void> _open(BuildContext context, SongItemRef item) async {
    final cubit = context.read<SongTrackCubit>();
    final refusal = await cubit.open(() => screen.openItem(context, item));
    if (!context.mounted) return;
    if (refusal != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não dá para abrir esta etapa: $refusal')),
      );
    }
    await cubit.load();
  }
}

/// O fundo de uma linha da lista: o `Material` da própria linha, não a cor do
/// `ListTile` (que pinta no `Material` de cima, fora do recorte da rolagem).
class _RowSurface extends StatelessWidget {
  const _RowSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Material(
      color: t.colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.radius.s),
      ),
      child: child,
    );
  }
}
