import 'package:test/test.dart';
import 'package:zywny_music/swing.dart';

void main() {
  group('swingFor', () {
    test('a curva em 60, 90, 145, 200 e 260 bpm', () {
      expect(swingFor(60), 67);
      expect(swingFor(90), 67);
      expect(swingFor(145), 63); // o meio da reta: 62,5
      expect(swingFor(200), 58);
      expect(swingFor(260), 54);
    });

    test('nunca sobe com o andamento e nunca fica abaixo de 54', () {
      for (var bpm = 40; bpm < 300; bpm++) {
        expect(swingFor(bpm + 1), lessThanOrEqualTo(swingFor(bpm)));
        expect(swingFor(bpm), greaterThanOrEqualTo(54));
      }
      expect(swingFor(300), 54);
    });

    test('a faixa é ± 6, com o mínimo em 54', () {
      expect(swingRangeFor(60), (61, 73));
      expect(swingRangeFor(200), (54, 64));
      expect(swingRangeFor(260), (54, 60));
    });
  });

  group('swingableBeats e swungWritten', () {
    double swung(double beat, Set<int> beats) =>
        swungWritten(beat, percent: 67, beats: beats);

    test('um par de colcheias se desloca', () {
      final beats = swingableBeats([(0, 0.5), (0.5, 1)]);
      expect(beats, contains(0));
      expect(swung(0, beats), 0);
      expect(swung(0.5, beats), closeTo(0.67, 1e-9));
      expect(swung(1, beats), 1);
    });

    test('num tempo com tercina nada muda', () {
      const third = 1 / 3;
      // Uma tercina no tempo 0, com uma nota em 0,5 de outra voz.
      final beats = swingableBeats([
        (0, third),
        (third, 2 * third),
        (2 * third, 1),
        (0.5, 1),
      ]);
      expect(beats, isNot(contains(0)));
      for (final at in [0.0, third, 0.5, 2 * third, 1.0]) {
        expect(swung(at, beats), at);
      }
    });

    test('tempo com semicolcheia fica de fora', () {
      final beats = swingableBeats([
        (0, 0.25),
        (0.25, 0.5),
        (0.5, 1),
        (1, 1.5),
        (1.5, 2),
      ]);
      expect(beats, isNot(contains(0)));
      expect(beats, contains(1));
      expect(swung(0.5, beats), 0.5);
      expect(swung(1.5, beats), closeTo(1.67, 1e-9));
    });

    test('pontuada e colcheia: a colcheia do e se desloca', () {
      final beats = swingableBeats([(0, 1.5), (1.5, 2)]);
      expect(swung(1.5, beats), closeTo(1.67, 1e-9));
    });

    test('pausa no tempo forte: a nota do e se desloca', () {
      final beats = swingableBeats([(2.5, 3)]);
      expect(swung(2.5, beats), closeTo(2.67, 1e-9));
    });
  });
}
