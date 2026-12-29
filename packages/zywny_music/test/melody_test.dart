import 'package:test/test.dart';
import 'package:zywny_music/melody.dart';

/// Uma melodia vazia na armadura [fifths], com os compassos [measures].
MelodyScore _score({
  int? fifths,
  bool minor = false,
  List<MelodyMeasure> measures = const [],
}) => MelodyScore(
  notes: const [],
  measures: measures,
  changes: const [],
  fifths: fifths,
  minor: minor,
);

void main() {
  test('a armadura dá a tônica (Sol maior = 7; Mi menor = 4)', () {
    expect(_score(fifths: 1).tonicPc, 7);
    expect(_score(fifths: 1, minor: true).tonicPc, 4);
    expect(_score(fifths: -1).tonicPc, 5);
  });

  test('sem armadura, o tom é desconhecido', () {
    expect(_score().tonicPc, isNull);
  });

  test('a fórmula é a do primeiro compasso, e o compasso da hora', () {
    final score = _score(
      measures: const [
        MelodyMeasure(start: 0, beats: 3, time: '3/4'),
        MelodyMeasure(start: 3, beats: 3, time: '3/4'),
      ],
    );
    expect(score.time, '3/4');
    expect(score.measureAt(2.9), 0);
    expect(score.measureAt(3), 1);
    expect(_score().time, '4/4');
  });
}
