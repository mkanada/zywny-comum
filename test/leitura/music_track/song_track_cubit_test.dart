// BL21: o Cubit da tela de uma música (`SongTrackScreen`): a primeira leitura, as
// camadas e os trechos abertos, e a etapa que abre. Sem o Verovio: o formato entra
// pronto.
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/music_track/song_track_cubit.dart';

/// Uma camada de teste: as etapas de [MusicStage.values] por trecho e a música
/// inteira, com a chave `nome/trecho/etapa`.
SongLayerSpec _camada(String nome) => SongLayerSpec(
  name: nome,
  title: 'Camada $nome',
  stages: MusicStage.values,
  itemKeyOf: (section, stage) => '$nome/${section ?? 'inteira'}/${stage.name}',
);

/// Uma música de dois trechos (compassos 1 a 4 e 5 a 8), com a inteira.
const MusicSongShape _forma = (
  sections: [(from: 1, to: 4), (from: 5, to: 8)],
  hasWhole: true,
);

/// As chaves de todas as etapas de [camada] em [_forma].
Set<String> _todasDa(SongLayerSpec camada) => {
  for (final item in songItemsOf(camada, _forma)) item.key,
};

SongTrackCubit _cubit({
  required List<SongLayerSpec> layers,
  Future<MusicSongShape?> Function()? loadShape,
  Set<String> done = const {},
}) => SongTrackCubit(
  layers: layers,
  loadShape: loadShape ?? () async => _forma,
  loadDone: () async => done,
);

void main() {
  final melodia = _camada('melodia');
  final baixo = _camada('baixo');

  group('SongTrackState', () {
    test('copyWith troca só o campo pedido e zera a forma com a função', () {
      const estado = SongTrackState(shape: _forma);

      expect(estado.copyWith().shape, _forma);
      expect(estado.copyWith(shape: () => null).shape, isNull);
      expect(estado.copyWith(busy: true).busy, isTrue);
    });
  });

  group('SongTrackCubit', () {
    blocTest<SongTrackCubit, SongTrackState>(
      'load na primeira vez lê a forma e abre a primeira camada por fazer',
      build: () => _cubit(layers: [melodia, baixo], done: _todasDa(melodia)),
      act: (cubit) => cubit.load(first: true),
      expect: () => [
        predicate<SongTrackState>(
          (s) =>
              !s.loading &&
              s.shape == _forma &&
              s.openLayers.length == 1 &&
              s.openLayers.contains('baixo'),
          'a camada baixo aberta, a melodia feita fica de fora',
        ),
      ],
    );

    blocTest<SongTrackCubit, SongTrackState>(
      'load sem forma (a leitura falha) acaba sem abrir camada',
      build: () => _cubit(
        layers: [melodia],
        loadShape: () async => throw StateError('não lê'),
      ),
      act: (cubit) => cubit.load(first: true),
      expect: () => [
        predicate<SongTrackState>(
          (s) => !s.loading && s.shape == null && s.openLayers.isEmpty,
          'sem forma, nada aberto',
        ),
      ],
    );

    blocTest<SongTrackCubit, SongTrackState>(
      'toggleLayer abre e fecha uma camada',
      build: () => _cubit(layers: [melodia]),
      act: (cubit) {
        cubit.toggleLayer('melodia');
        cubit.toggleLayer('melodia');
      },
      expect: () => [
        predicate<SongTrackState>(
          (s) => s.openLayers.contains('melodia'),
          'melodia aberta',
        ),
        predicate<SongTrackState>(
          (s) => s.openLayers.isEmpty,
          'melodia fechada',
        ),
      ],
    );

    blocTest<SongTrackCubit, SongTrackState>(
      'toggleSection abre e fecha um trecho (a música inteira tem índice nulo)',
      build: () => _cubit(layers: [melodia]),
      act: (cubit) {
        cubit.toggleSection('melodia', 0);
        cubit.toggleSection('melodia', null);
      },
      expect: () => [
        predicate<SongTrackState>(
          (s) => s.openSections.contains(('melodia', 0)),
          'trecho 1 aberto',
        ),
        predicate<SongTrackState>(
          (s) =>
              s.openSections.contains(('melodia', 0)) &&
              s.openSections.contains(('melodia', null)),
          'trecho 1 e a música inteira abertos',
        ),
      ],
    );

    test(
      'open marca a etapa como aberta enquanto ela abre, e devolve o motivo',
      () async {
        final cubit = _cubit(layers: [melodia]);
        addTearDown(cubit.close);

        final motivo = cubit.open(() async {
          expect(cubit.state.busy, isTrue, reason: 'a lista fica quieta');
          return 'sem teclado';
        });

        expect(await motivo, 'sem teclado');
        expect(cubit.state.busy, isFalse);
      },
    );

    test('um segundo open enquanto a etapa abre não faz nada', () async {
      final cubit = _cubit(layers: [melodia]);
      addTearDown(cubit.close);
      var abriu = 0;

      final primeiro = cubit.open(() async {
        abriu++;
        return null;
      });
      final segundo = await cubit.open(() async {
        abriu++;
        return null;
      });

      expect(segundo, isNull);
      await primeiro;
      expect(abriu, 1);
    });

    test('depois do close, a leitura que acaba não emite nem lança', () async {
      final cubit = _cubit(layers: [melodia]);

      final carga = cubit.load(first: true);
      await cubit.close();

      await expectLater(carga, completes);
      expect(cubit.isClosed, isTrue);
    });
  });
}
