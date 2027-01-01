// AC07 do AC00 / BL21: o estado da tela de uma música (`SongTrackScreen`, comum à
// leitura pela música e à "Tocar pela cifra"): as etapas feitas, o formato da música,
// as camadas e os trechos abertos, e se uma etapa está abrindo.
//
// Os tipos que a tela e as trilhas usam (`SongLayerSpec`, `SongItemRef`,
// `MusicSongShape`) moram aqui, para o Cubit não depender da tela; `song_track_screen`
// os reexporta, então quem importa a tela continua vendo tudo.
//
// Decisões deste passo (o comportamento é o de antes da conversão):
// - a primeira leitura abre a primeira camada por fazer; ao reler, o que está aberto
//   fica como estava;
// - uma etapa aberta trava a lista (`busy`): ao voltar do exercício, a tela relê as
//   etapas feitas (`load`), e quem abriu a etapa mostra o motivo se ela não abriu.
import 'package:zywny_bloc/zywny_bloc.dart';

import 'package:zywny_comum/leitura/music_reading/music_reading.dart'
    show MusicBars;

import 'music_item.dart';

/// O que a lista precisa do plano: os compassos de cada trecho, na numeração da
/// rodada, e se há a música inteira.
typedef MusicSongShape = ({List<MusicBars> sections, bool hasWhole});

/// O nome de um trecho: "Trecho 1 · compassos 1 a 8" (o compasso único,
/// "compasso 3"); a música inteira (`null` em [index]) é "A música inteira".
String musicSectionText(int? index, MusicBars? bars) {
  if (index == null) return 'A música inteira';
  final name = 'Trecho ${index + 1}';
  if (bars == null) return name;
  return bars.from == bars.to
      ? '$name · compasso ${bars.from}'
      : '$name · compassos ${bars.from} a ${bars.to}';
}

/// "3 de 15 etapas".
String musicLayerStagesText(int done, int total) =>
    '$done de $total ${total == 1 ? 'etapa' : 'etapas'}';

/// As etapas [stages] de um trecho em pontos: "✔ ✔ · · ·" (✔ feita, · por fazer);
/// [keyOf] dá a chave do item de cada etapa.
String stageDotsOf(
  Set<String> done,
  List<MusicStage> stages,
  String Function(MusicStage stage) keyOf,
) =>
    [for (final stage in stages) done.contains(keyOf(stage)) ? '✔' : '·']
        .join(' ');

/// Uma camada da lista: o nome (a chave de tela e o do `SongItemRef`), o título, as
/// etapas que ela tem, e a chave do item de um trecho (`null` é a música inteira)
/// numa etapa.
class SongLayerSpec {
  const SongLayerSpec({
    required this.name,
    required this.title,
    required this.stages,
    required this.itemKeyOf,
  });

  final String name;
  final String title;
  final List<MusicStage> stages;
  final String Function(int? section, MusicStage stage) itemKeyOf;
}

/// O item que a lista abre: a camada (o [SongLayerSpec.name]), o trecho (`null` é a
/// música inteira), a etapa e a chave de gravação.
typedef SongItemRef = ({
  String layer,
  int? section,
  MusicStage stage,
  String key,
});

/// Um trecho da lista: o índice (`null` é a música inteira) e os compassos dele.
typedef SongSection = ({int? index, MusicBars? bars});

/// Os trechos de [shape] na ordem da lista: os do plano e, se há, a música inteira.
List<SongSection> songSectionsOf(MusicSongShape shape) => [
  for (var i = 0; i < shape.sections.length; i++)
    (index: i, bars: shape.sections[i]),
  if (shape.hasWhole) (index: null, bars: null),
];

/// Os itens (etapas) da camada [layer] em [shape]: cada trecho e, se há, a música
/// inteira, com cada etapa.
List<SongItemRef> songItemsOf(SongLayerSpec layer, MusicSongShape shape) => [
  for (var section = 0; section < shape.sections.length; section++)
    for (final stage in layer.stages)
      (
        layer: layer.name,
        section: section,
        stage: stage,
        key: layer.itemKeyOf(section, stage),
      ),
  if (shape.hasWhole)
    for (final stage in layer.stages)
      (
        layer: layer.name,
        section: null,
        stage: stage,
        key: layer.itemKeyOf(null, stage),
      ),
];

/// Se a camada [layer] está feita em [shape]: todas as etapas de todos os trechos.
bool layerDoneOf(SongLayerSpec layer, MusicSongShape shape, Set<String> done) {
  final items = songItemsOf(layer, shape);
  return items.isNotEmpty && items.every((item) => done.contains(item.key));
}

/// O estado da tela de uma música (ver o arquivo).
class SongTrackState extends Equatable {
  const SongTrackState({
    this.done = const {},
    this.shape,
    this.loading = true,
    this.openLayers = const {},
    this.openSections = const {},
    this.busy = false,
  });

  /// As chaves dos itens feitos (de novo a cada leitura).
  final Set<String> done;

  /// O formato da música; `null` se não se lê.
  final MusicSongShape? shape;

  /// A primeira leitura ainda não acabou.
  final bool loading;

  /// As camadas abertas, pelo nome.
  final Set<String> openLayers;

  /// Os trechos abertos: a camada e o índice do trecho (`null` é a música inteira).
  final Set<(String, int?)> openSections;

  /// Uma etapa está abrindo: a lista fica quieta.
  final bool busy;

  /// [shape] é uma função para que `null` possa valer (um formato que não se lê).
  SongTrackState copyWith({
    Set<String>? done,
    MusicSongShape? Function()? shape,
    bool? loading,
    Set<String>? openLayers,
    Set<(String, int?)>? openSections,
    bool? busy,
  }) => SongTrackState(
    done: done ?? this.done,
    shape: shape == null ? this.shape : shape(),
    loading: loading ?? this.loading,
    openLayers: openLayers ?? this.openLayers,
    openSections: openSections ?? this.openSections,
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => [
    done,
    shape,
    loading,
    openLayers,
    openSections,
    busy,
  ];
}

/// Lê o formato e as etapas feitas da música, e guarda o que está aberto na lista.
class SongTrackCubit extends Cubit<SongTrackState> {
  SongTrackCubit({
    required this.layers,
    required this.loadShape,
    required this.loadDone,
  }) : super(const SongTrackState());

  /// As camadas que a música tem, na ordem da lista.
  final List<SongLayerSpec> layers;

  /// O formato da música (os trechos); `null` se não se lê.
  final Future<MusicSongShape?> Function() loadShape;

  /// As chaves dos itens feitos, de novo a cada volta do exercício.
  final Future<Set<String>> Function() loadDone;

  /// Relê as etapas feitas e, na primeira vez, o formato. Na primeira vez abre a
  /// primeira camada por fazer.
  Future<void> load({bool first = false}) async {
    final done = await loadDone();
    final shape = first ? await _shapeOrNull() : state.shape;
    if (isClosed) return;
    var openLayers = state.openLayers;
    if (first && shape != null) {
      final layer = layers.firstWhere(
        (layer) => !layerDoneOf(layer, shape, done),
        orElse: () => layers.first,
      );
      openLayers = {...openLayers, layer.name};
    }
    _emit(
      state.copyWith(
        done: done,
        shape: () => shape,
        loading: false,
        openLayers: openLayers,
      ),
    );
  }

  Future<MusicSongShape?> _shapeOrNull() async {
    try {
      return await loadShape();
    } on Object {
      return null;
    }
  }

  void toggleLayer(String layer) =>
      _emit(state.copyWith(openLayers: _toggled(state.openLayers, layer)));

  void toggleSection(String layer, int? section) => _emit(
    state.copyWith(
      openSections: _toggled(state.openSections, (layer, section)),
    ),
  );

  /// Abre uma etapa pela tela do exercício ([abrir]), que devolve o motivo se ela não
  /// abre. Enquanto a etapa abre, a lista fica quieta. Quem chama relê as etapas
  /// feitas depois (`load`).
  Future<String?> open(Future<String?> Function() abrir) async {
    if (state.busy) return null;
    _emit(state.copyWith(busy: true));
    try {
      return await abrir();
    } finally {
      _emit(state.copyWith(busy: false));
    }
  }

  void _emit(SongTrackState next) {
    if (isClosed) return;
    emit(next);
  }
}

/// [set] com [item] trocado: sai se estava, entra se não estava.
Set<T> _toggled<T>(Set<T> set, T item) =>
    set.contains(item) ? ({...set}..remove(item)) : {...set, item};
