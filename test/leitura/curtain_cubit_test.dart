import 'dart:io';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/leitura/course/ui/curtain_cubit.dart';

import 'support/render_helper.dart';
import './support/relogio_de_teste.dart';

final _twinkle = File(
  'test/leitura/fixtures/cursos/repertorio/media/twinkle.musicxml',
);

/// A partitura de Twinkle, renderada uma vez (o render FFI roda no relógio real).
late ScorePlayer _player;

void main() {
  _preparo();
  _estadoTests();
  _cubitTests();
}

void _preparo() {
  setUpAll(() async {
    if (!verovioAvailable) return;
    final doc = await renderBytes(
      _twinkle.readAsBytesSync(),
      'twinkle.musicxml',
    );
    _player = ScorePlayer(
      document: doc,
      controller: ScoreCubit(document: doc),
    );
  });
}

void _estadoTests() {
  group('CurtainState', () {
    test('começa sem compasso coberto, e é igual pelo conjunto', () {
      expect(const CurtainState().covered, isEmpty);
      expect(
        const CurtainState(covered: {0}),
        const CurtainState(covered: {0}),
      );
      expect(
        const CurtainState(covered: {0}) == const CurtainState(covered: {1}),
        isFalse,
      );
    });
  });
}

void _cubitTests() {
  group('CurtainCubit', skip: verovioAvailable ? false : 'sem o Verovio', () {
    /// O instante do começo do compasso [index], em ms, na linha do tempo.
    double startOf(CurtainCubit cubit, int index) =>
        cubit.timeline.measures[index].startMs.toDouble() + 1;

    blocTest<CurtainCubit, CurtainState>(
      'a música no compasso 3: os tocados (antes dele) somem, e o atual não',
      build: () => CurtainCubit(
        player: _player,
        timeline: _player.timeline,
        clock: relogioDeTeste(),
      ),
      act: (cubit) => cubit.tick(startOf(cubit, 2)),
      expect: () => [isA<CurtainState>()],
      verify: (cubit) {
        final atual = cubit.timeline.measureIndexAt(startOf(cubit, 2));
        expect(
          cubit.state.covered,
          containsAll(<int>[for (var i = 0; i < atual; i++) i]),
        );
        expect(cubit.state.covered, isNot(contains(atual)));
      },
    );

    blocTest<CurtainCubit, CurtainState>(
      'o mesmo conjunto de compassos não emite de novo (tiques seguidos)',
      build: () => CurtainCubit(
        player: _player,
        timeline: _player.timeline,
        clock: relogioDeTeste(),
      ),
      act: (cubit) {
        final ms = startOf(cubit, 2);
        cubit.tick(ms);
        cubit.tick(ms + 50);
        cubit.tick(ms + 100);
      },
      expect: () => [isA<CurtainState>()],
    );

    blocTest<CurtainCubit, CurtainState>(
      'depois de fechado, o tique não faz mais nada',
      build: () => CurtainCubit(
        player: _player,
        timeline: _player.timeline,
        clock: relogioDeTeste(),
      ),
      act: (cubit) async {
        await cubit.close();
        cubit.tick(startOf(cubit, 2));
      },
      expect: () => <CurtainState>[],
    );
  });
}
