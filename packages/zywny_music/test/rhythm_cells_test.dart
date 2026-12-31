// JZ26 (J15) — a biblioteca das células rítmicas com nome: as doze de c6e e
// os oito ritmos de c19a e c19b.
import 'dart:math';

import 'package:test/test.dart';

import 'package:zywny_music/rhythm_cells.dart';

void main() {
  test('são 20 células: 12 de c6e e 8 de c19 (4 de c19a, 4 de c19b)', () {
    expect(kRhythmCells, hasLength(20));
    expect(kRhythmCellSets['c6e'], hasLength(12));
    expect(kRhythmCellSets['c19a'], hasLength(4));
    expect(kRhythmCellSets['c19b'], hasLength(4));
    expect(kRhythmCellSets['c19'], hasLength(8));
    final names = [for (final c in kRhythmCells) c.name];
    expect(names.toSet(), hasLength(names.length));
  });

  test(
    'toda célula tem dois compassos, grid batendo e um nome para mostrar',
    () {
      for (final cell in kRhythmCells) {
        final bars = cell.rightBars;
        expect(bars, hasLength(2), reason: cell.name);
        for (final bar in bars) {
          expect(bar, hasLength(cell.grid), reason: cell.name);
        }
        expect(cell.label, isNotEmpty);
        expect(cell.time, '4/4');
      }
    },
  );

  test('o nome e os conjuntos acham as células', () {
    expect(rhythmCellNamed('charleston')!.label, 'Charleston');
    expect(rhythmCellNamed('red-garland')!.label, 'Red Garland');
    expect(rhythmCellNamed('nao-existe'), isNull);
    expect(rhythmCellsFor('c19'), hasLength(8));
    expect(rhythmCellsFor('charleston'), hasLength(1));
    expect(rhythmCellsFor('x'), isNull);
    expect(rhythmCellChoices, contains('all'));
    expect(rhythmCellChoices, contains('charleston'));
  });

  test('o sorteio de 8 não repete a célula anterior', () {
    for (var seed = 0; seed < 300; seed++) {
      final picked = pickRhythmCells(kRhythmCellSets['c19']!, 8, Random(seed));
      expect(picked, hasLength(8));
      for (var i = 1; i < picked.length; i++) {
        expect(picked[i].name, isNot(picked[i - 1].name));
      }
    }
  });

  test('o Charleston tem os ataques do método: no 1 e no "2 e"', () {
    final bars = rhythmCellNamed('charleston')!.rightBars;
    // grid 8: índices 0 (tempo 1) e 3 ("2 e") em cada compasso.
    for (final bar in bars) {
      final attacks = [
        for (var i = 0; i < bar.length; i++)
          if (bar[i].index == 1 || bar[i].index == 2) i,
      ];
      expect(attacks, [0, 3]);
    }
  });
}
