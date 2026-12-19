// LP23.9a: os itens do baixo (`musicBassDemandsOf`): a nota de baixo de cada
// compasso, as figuras e os saltos de sexta ou mais, sem troca de posição. Lido
// pelo Verovio de verdade (`realPlan`, a partitura sem o baixo gerado); sem a
// `libverovio.so`, pula (`musicVerovioSkip`).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_demands.dart';

import '../music_track/support/real_plan.dart';
import 'music_support.dart';

void main() {
  group('os itens do baixo (LP23.9a, o medidor)', skip: musicVerovioSkip, () {
    test(
      'o baixo de baixo-salto: 2 notas, 1 figura e 3 saltos de sexta',
      () async {
        final real = await realPlan(
          File('$musicFixtures/src/baixo-salto.musicxml'),
        );
        final plan = real.plan;
        final demands = musicBassDemandsOf(
          plan.piece,
          plan.parts,
          plan.measurement.key,
        );
        final notes = demands.where((d) => d.kind == MusicDemandKind.note);
        expect(notes, hasLength(2));
        expect(notes.expand((d) => d.measures)..toList(), isNotEmpty);
        expect(
          demands
              .where((d) => d.kind == MusicDemandKind.figure)
              .single
              .measures,
          [0, 1, 2, 3],
        );
        final leaps = demands.where((d) => d.kind == MusicDemandKind.leap);
        expect(leaps.map((d) => d.measures), [
          [0, 1],
          [1, 2],
          [2, 3],
        ]);
        expect(leaps.every((d) => d.train), isTrue);
        expect(leaps.every((d) => d.label == 'salto de sexta'), isTrue);
        // Sem troca de posição: uma nota por compasso.
        expect(
          demands.where((d) => d.kind == MusicDemandKind.position),
          isEmpty,
        );
      },
    );

    test('os saltos do baixo são os da pauta de fá, não os da melodia', () async {
      final real = await realPlan(
        File('$musicFixtures/src/baixo-salto.musicxml'),
      );
      final plan = real.plan;
      final melody = musicDemandsOf(
        plan.piece,
        plan.parts,
        plan.measurement.key,
      );
      final bass = musicBassDemandsOf(
        plan.piece,
        plan.parts,
        plan.measurement.key,
      );
      // A melodia tem o seu salto (de sexta, entre os compassos 2 e 3); o baixo
      // tem os dele, um por compasso.
      expect(
        melody
            .where((d) => d.kind == MusicDemandKind.leap)
            .map((d) => d.measures),
        [
          [1, 2],
        ],
      );
      expect(bass.where((d) => d.kind == MusicDemandKind.leap), hasLength(3));
    });
  });
}
