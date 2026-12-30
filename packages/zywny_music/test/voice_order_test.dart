// JZ05 — as tensões da cifra no rootless e a ordem das vozes: nos 12 tons, o
// molde certo passa, com duas vozes trocadas ou nota dobrada não passa.
import 'package:test/test.dart';
import 'package:zywny_music/chord.dart';
import 'package:zywny_music/chord_voicing.dart';

const _roots = [
  'C',
  'Db',
  'D',
  'Eb',
  'E',
  'F',
  'F#',
  'G',
  'Ab',
  'A',
  'Bb',
  'B',
];

const _qualities = ['7', 'm7', 'maj7', 'm7b5', '6', 'm6', '7alt', '7b9', '13'];

ChordSymbol _chord(String text) => ChordSymbol.parse(text)!;

/// As classes de altura do rootless (ou do molde [shape]), de baixo para cima,
/// a partir da fundamental.
List<int> _steps(String text, VoicingShape shape) {
  final chord = _chord(text);
  return [
    for (final pc in voicingOrders(chord, shape).first) (pc - chord.root) % 12,
  ];
}

/// Alturas de baixo para cima com as classes [pcs], a partir do Dó3.
List<int> _stack(List<int> pcs) {
  final out = <int>[];
  for (final pc in pcs) {
    var midi = 48 + pc;
    while (out.isNotEmpty && midi <= out.last) {
      midi += 12;
    }
    out.add(midi);
  }
  return out;
}

bool _reads(
  List<int> pitches,
  ChordSymbol chord,
  VoicingShape shape, {
  bool ordered = true,
}) => readVoicing(pitches, chord, ordered: ordered).shapes.contains(shape);

void main() {
  _tensions();
  _twelveKeys();
  _others();
}

void _tensions() {
  group('as tensões da cifra no rootless', () {
    for (final (text, a, b) in const [
      // cifra, forma A, forma B (semitons da fundamental, de baixo para cima)
      ('C7', [4, 9, 10, 2], [10, 2, 4, 9]),
      ('C7b9', [4, 9, 10, 1], [10, 1, 4, 9]),
      ('C7#9', [4, 9, 10, 3], [10, 3, 4, 9]),
      ('C7b9#9', [4, 9, 10, 1], [10, 1, 4, 9]),
      ('C7b13', [4, 8, 10, 2], [10, 2, 4, 8]),
      ('C7#5', [4, 8, 10, 2], [10, 2, 4, 8]),
      ('C7alt', [4, 8, 10, 1], [10, 1, 4, 8]),
      ('C13(b9)', [4, 9, 10, 1], [10, 1, 4, 9]),
      ('C7b5', [4, 9, 10, 2], [10, 2, 4, 9]),
      ('C7#11', [4, 9, 10, 2], [10, 2, 4, 9]),
      ('Cm7b5', [3, 6, 10, 0], [10, 0, 3, 6]),
    ]) {
      test(text, () {
        expect(_steps(text, VoicingShape.rootlessA), a);
        expect(_steps(text, VoicingShape.rootlessB), b);
      });
    }
  });
}

void _twelveKeys() {
  group('os 12 tons dos moldes ordenados', () {
    // Os do JZ06 têm a tabela deles na `new_voicings_test`.
    for (final shape in const [
      VoicingShape.rootlessA,
      VoicingShape.rootlessB,
      VoicingShape.drop2,
      VoicingShape.soWhat,
    ]) {
      test('$shape', () {
        for (final root in _roots) {
          for (final quality in _qualities) {
            _checkShape(_chord('$root$quality'), shape, '$root$quality');
          }
        }
      });
    }
  });
}

void _others() {
  test('C6 fechado não é drop 2, em posição nenhuma; o drop 2 é', () {
    final chord = _chord('C6');
    const close = [
      [60, 64, 67, 69],
      [64, 67, 69, 72],
      [67, 69, 72, 76],
      [69, 72, 76, 79],
    ];
    const drop2 = [
      [55, 60, 64, 69],
      [57, 64, 67, 72],
      [60, 67, 69, 76],
      [64, 69, 72, 79],
    ];
    for (final pitches in close) {
      expect(_reads(pitches, chord, VoicingShape.drop2), isFalse);
      expect(
        _reads(pitches, chord, VoicingShape.drop2, ordered: false),
        isTrue,
      );
    }
    for (final pitches in drop2) {
      expect(_reads(pitches, chord, VoicingShape.drop2), isTrue);
      expect(_reads(pitches, chord, VoicingShape.rootlessA), isFalse);
      expect(_reads(pitches, chord, VoicingShape.rootlessB), isFalse);
    }
  });

  test('rootless A e B têm as mesmas notas; a ordem separa', () {
    final chord = _chord('Dm7');
    final a = _stack([5, 9, 0, 4]);
    final reading = readVoicing(a, chord);
    expect(reading.shapes, contains(VoicingShape.rootlessA));
    expect(reading.shapes, isNot(contains(VoicingShape.rootlessB)));
    expect(
      readVoicing(a, chord, ordered: false).shapes,
      containsAll([VoicingShape.rootlessA, VoicingShape.rootlessB]),
    );
  });

  test('o baixo da barra entra na ordem', () {
    final chord = _chord('C7/G');
    final pitches = buildVoicing(
      chord,
      shape: VoicingShape.rootlessA,
      inversion: Inversion.any,
      bounds: VoicingBounds(lowest: 36, highest: 96),
    );
    expect(pitches.first % 12, 7, reason: '$pitches');
    expect(_reads(pitches, chord, VoicingShape.rootlessA), isTrue);
  });
}

/// O voicing do app passa; com duas vozes trocadas ou uma nota dobrada, não.
void _checkShape(ChordSymbol chord, VoicingShape shape, String label) {
  final pitches = buildVoicing(
    chord,
    shape: shape,
    inversion: Inversion.any,
    bounds: VoicingBounds(lowest: 36, highest: 96),
  );
  final reason = '$label $shape: $pitches';
  expect(_reads(pitches, chord, shape), isTrue, reason: reason);
  final pcs = [for (final p in pitches) p % 12];
  for (var i = 0; i + 1 < pcs.length; i++) {
    final swapped = [...pcs]
      ..[i] = pcs[i + 1]
      ..[i + 1] = pcs[i];
    // No drop 2, outra posição do mesmo acorde é outra ordem válida.
    final valid = voicingOrders(
      chord,
      shape,
    ).any((o) => o.join(',') == swapped.join(','));
    expect(
      _reads(_stack(swapped), chord, shape),
      valid,
      reason: '$reason, trocadas $i: $swapped',
    );
    expect(valid, isFalse, reason: '$reason, trocadas $i');
  }
  for (final p in pitches) {
    final doubled = [...pitches, p + 12]..sort();
    expect(
      _reads(doubled, chord, shape),
      isFalse,
      reason: '$reason, dobrada $p',
    );
  }
}
