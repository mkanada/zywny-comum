// JZ06 — os moldes novos e o voicing por graus: a tabela de graus de cada um
// (tirada das partituras do método), nos 12 tons.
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

/// Molde e qualidade, e as ordens que passam, pelos graus de baixo para cima.
const _table = <(VoicingShape, String, List<String>)>[
  (VoicingShape.twoHandA, 'maj7', ['1 3 7 9']),
  (VoicingShape.twoHandA, 'm7', ['1 b3 b7 9']),
  (VoicingShape.twoHandA, '7', ['1 b7 3 13']),
  (VoicingShape.twoHandA, '7alt', ['1 b7 3 b13']),
  (VoicingShape.twoHandB, 'maj7', ['1 7 3 5']),
  (VoicingShape.twoHandB, 'm7', ['1 b7 b3 5']),
  (VoicingShape.twoHandB, '7', ['1 3 b7 9']),
  (VoicingShape.twoHandB, '7b9', ['1 3 b7 b9']),
  (VoicingShape.rootless3, 'maj7', ['3 7 9', '7 3 9']),
  (VoicingShape.rootless3, 'm7', ['b3 b7 9', 'b7 b3 9']),
  (VoicingShape.rootless3, '7', ['b7 3 13', '3 b7 13']),
  (VoicingShape.rootless3, '7b9', ['b7 3 b9', '3 b7 b9']),
  (VoicingShape.rootless3, '7alt', ['b7 3 b13', '3 b7 b13']),
  (VoicingShape.rootless3, 'm7b5', ['b3 b7 b5', 'b7 b3 b5']),
  (VoicingShape.soWhat9, 'm7', ['9 5 1 11 13']),
  (VoicingShape.fiveVoice, 'maj7', ['3 7 9 5 1']),
  (VoicingShape.fiveVoice, 'm7', ['b3 b7 9 5 1']),
  (VoicingShape.fiveVoice, '7', ['b7 3 13 9 5']),
  (VoicingShape.sixthDim, '6', ['1 3 5 6', '3 5 6 1', '5 6 1 3', '6 1 3 5']),
  (
    VoicingShape.sixthDim,
    'm6',
    ['1 b3 5 6', 'b3 5 6 1', '5 6 1 b3', '6 1 b3 5'],
  ),
  (
    VoicingShape.sixthDim,
    'dim7',
    ['1 b3 b5 bb7', 'b3 b5 bb7 1', 'b5 bb7 1 b3', 'bb7 1 b3 b5'],
  ),
  (
    VoicingShape.sixthDimDrop2,
    '6',
    ['5 1 3 6', '6 3 5 1', '1 5 6 3', '3 6 1 5'],
  ),
  (
    VoicingShape.sixthDimDrop2,
    'm6',
    ['5 1 b3 6', '6 b3 5 1', '1 5 6 b3', 'b3 6 1 5'],
  ),
  (
    VoicingShape.sixthDimDrop2,
    'dim7',
    ['b5 1 b3 bb7', 'bb7 b3 b5 1', '1 b5 bb7 b3', 'b3 bb7 1 b5'],
  ),
];

ChordSymbol _chord(String text) => ChordSymbol.parse(text)!;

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

List<int> _pcs(ChordSymbol chord, String degrees) => [
  for (final degree in degrees.split(' '))
    (chord.root + kVoicingDegrees[degree]!) % 12,
];

void main() {
  _degreeTable();
  _swapped();
  _refused();
  _byDegrees();
}

void _degreeTable() {
  group('a tabela de graus, nos 12 tons', () {
    for (final (shape, quality, orders) in _table) {
      test(
        '${shape.name} de $quality',
        () => _checkRow(shape, quality, orders),
      );
    }
  });
}

void _checkRow(VoicingShape shape, String quality, List<String> orders) {
  for (final root in _roots) {
    final chord = _chord('$root$quality');
    final reason = '$root$quality';
    final got = voicingOrders(chord, shape);
    expect(
      {for (final o in got) o.join(',')},
      {for (final o in orders) _pcs(chord, o).join(',')},
      reason: reason,
    );
    // A primeira é a do método.
    expect(got.first, _pcs(chord, orders.first), reason: reason);
    // O grau que o app diz ("faltou a 3ª") é o da tabela.
    expect(
      [for (final pc in got.first) chord.degreeOf(pc)],
      orders.first.split(' '),
      reason: reason,
    );
    for (final order in orders) {
      final pitches = _stack(_pcs(chord, order));
      expect(
        readVoicing(pitches, chord).shapes,
        contains(shape),
        reason: '$reason $order',
      );
    }
    final built = buildVoicing(
      chord,
      shape: shape,
      inversion: Inversion.any,
      bounds: const VoicingBounds(lowest: 36, highest: 96),
    );
    expect(
      readVoicing(built, chord).shapes,
      contains(shape),
      reason: '$reason: $built',
    );
  }
}

void _swapped() {
  test('duas vozes trocadas ou nota dobrada não passam', () {
    for (final (shape, quality, orders) in _table) {
      for (final root in _roots) {
        final chord = _chord('$root$quality');
        final valid = {for (final o in orders) _pcs(chord, o).join(',')};
        final pcs = _pcs(chord, orders.first);
        final reason = '$root$quality ${shape.name}';
        for (var i = 0; i + 1 < pcs.length; i++) {
          final swapped = [...pcs]
            ..[i] = pcs[i + 1]
            ..[i + 1] = pcs[i];
          expect(
            readVoicing(_stack(swapped), chord).shapes.contains(shape),
            valid.contains(swapped.join(',')),
            reason: '$reason, trocadas $i',
          );
        }
        expect(
          readVoicing(_stack([...pcs, pcs.first]), chord).shapes,
          isNot(contains(shape)),
          reason: '$reason, dobrada',
        );
      }
    }
  });
}

void _refused() {
  test('o molde que o acorde não tem como formar', () {
    for (final (shape, text) in const [
      (VoicingShape.sixthDim, 'Cmaj7'),
      (VoicingShape.sixthDimDrop2, 'C7'),
      (VoicingShape.twoHandA, 'Dm7b5'),
      (VoicingShape.fiveVoice, 'C'),
      (VoicingShape.rootless3, 'C'),
    ]) {
      expect(voicingOrders(_chord(text), shape), isEmpty, reason: text);
      expect(
        () => buildVoicing(
          _chord(text),
          shape: shape,
          bounds: const VoicingBounds(lowest: 36, highest: 96),
        ),
        throwsArgumentError,
        reason: text,
      );
    }
  });

  test('`so-what-9` e `so-what` não se confundem', () {
    final chord = _chord('Dm7');
    final method = [52, 57, 62, 67, 71]; // mi lá ré sol si
    final old = [50, 55, 60, 65, 69]; // ré sol dó fá lá
    final read = readVoicing(method, chord).shapes;
    expect(read, contains(VoicingShape.soWhat9));
    expect(read, isNot(contains(VoicingShape.soWhat)));
    expect(
      readVoicing(old, chord).shapes,
      allOf(
        contains(VoicingShape.soWhat),
        isNot(contains(VoicingShape.soWhat9)),
      ),
    );
  });
}

void _byDegrees() {
  group('o voicing por graus', () {
    const degrees = ['b7', 'b9', '3', 'b13'];

    test('[b7, b9, 3, b13] sobre G7alt é o rootless B, e o outro o A', () {
      for (final root in _roots) {
        final chord = _chord('${root}7alt');
        for (final (list, shape, other) in [
          (degrees, VoicingShape.rootlessB, VoicingShape.rootlessA),
          (
            const ['3', 'b13', 'b7', 'b9'],
            VoicingShape.rootlessA,
            VoicingShape.rootlessB,
          ),
        ]) {
          expect(
            degreeOrder(chord, list),
            voicingOrders(chord, shape).single,
            reason: '$root $list',
          );
          final pitches = buildDegreeVoicing(
            chord,
            list,
            bounds: const VoicingBounds(lowest: 36, highest: 96),
          );
          expect(matchesDegrees(pitches, chord, list), isTrue);
          expect(readVoicing(pitches, chord).shapes, contains(shape));
          expect(readVoicing(pitches, chord).shapes, isNot(contains(other)));
        }
      }
    });

    test('ordem trocada e nota dobrada não passam; sem a ordem, passam', () {
      final chord = _chord('G7alt');
      // fá lá♭ si mi♭
      expect(matchesDegrees([53, 56, 59, 63], chord, degrees), isTrue);
      expect(matchesDegrees([56, 65, 71, 75], chord, degrees), isFalse);
      expect(matchesDegrees([53, 56, 59, 63, 65], chord, degrees), isFalse);
      expect(
        matchesDegrees([56, 65, 71, 75], chord, degrees, ordered: false),
        isTrue,
      );
    });

    test('o baixo da barra entra na ordem; região estreita é erro', () {
      final chord = _chord('G7/F');
      expect(degreeOrder(chord, const ['3', '7', 'b9']).first, 5);
      expect(
        () => buildDegreeVoicing(
          _chord('C7'),
          degrees,
          bounds: const VoicingBounds(lowest: 60, highest: 62),
        ),
        throwsArgumentError,
      );
    });
  });
}
