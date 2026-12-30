// JZ10 — as escalas do método: as notas e a grafia nos 12 tons, na ordem do
// método. As tabelas saíram de `ferramentas/teoria.py` do método (os graus de
// cada escala), que é uma conta independente da do app.
import 'package:test/test.dart';
import 'package:zywny_music/chord_degree.dart';
import 'package:zywny_music/fingering.dart';
import 'package:zywny_music/scale.dart';

const _tones = [
  'C',
  'F',
  'Bb',
  'Eb',
  'Ab',
  'Db',
  'Gb',
  'B',
  'E',
  'A',
  'D',
  'G',
];

/// Uma linha por tom, na ordem de [_tones].
const _table = <ScaleKind, List<String>>{
  ScaleKind.majorBlues: [
    'C D Eb E G A',
    'F G Ab A C D',
    'Bb C Db D F G',
    'Eb F Gb G Bb C',
    'Ab Bb Cb C Eb F',
    'Db Eb Fb F Ab Bb',
    'Gb Ab Bbb Bb Db Eb',
    'B C# D D# F# G#',
    'E F# G G# B C#',
    'A B C C# E F#',
    'D E F F# A B',
    'G A Bb B D E',
  ],
  ScaleKind.bebopMajor: [
    'C D E F G G# A B',
    'F G A Bb C C# D E',
    'Bb C D Eb F F# G A',
    'Eb F G Ab Bb B C D',
    'Ab Bb C Db Eb E F G',
    'Db Eb F Gb Ab A Bb C',
    'Gb Ab Bb Cb Db D Eb F',
    'B C# D# E F# F## G# A#',
    'E F# G# A B B# C# D#',
    'A B C# D E E# F# G#',
    'D E F# G A A# B C#',
    'G A B C D D# E F#',
  ],
  ScaleKind.bebopDorian: [
    'C D Eb E F G A Bb',
    'F G Ab A Bb C D Eb',
    'Bb C Db D Eb F G Ab',
    'Eb F Gb G Ab Bb C Db',
    'Ab Bb Cb C Db Eb F Gb',
    'Db Eb Fb F Gb Ab Bb Cb',
    'Gb Ab Bbb Bb Cb Db Eb Fb',
    'B C# D D# E F# G# A',
    'E F# G G# A B C# D',
    'A B C C# D E F# G',
    'D E F F# G A B C',
    'G A Bb B C D E F',
  ],
  ScaleKind.locrianNatural2: [
    'C D Eb F Gb Ab Bb',
    'F G Ab Bb Cb Db Eb',
    'Bb C Db Eb Fb Gb Ab',
    'Eb F Gb Ab Bbb Cb Db',
    'Ab Bb Cb Db Ebb Fb Gb',
    'Db Eb Fb Gb Abb Bbb Cb',
    'Gb Ab Bbb Cb Dbb Ebb Fb',
    'B C# D E F G A',
    'E F# G A Bb C D',
    'A B C D Eb F G',
    'D E F G Ab Bb C',
    'G A Bb C Db Eb F',
  ],
  ScaleKind.majorSixthDiminished: [
    'C D E F G Ab A B',
    'F G A Bb C Db D E',
    'Bb C D Eb F Gb G A',
    'Eb F G Ab Bb Cb C D',
    'Ab Bb C Db Eb Fb F G',
    'Db Eb F Gb Ab Bbb Bb C',
    'Gb Ab Bb Cb Db Ebb Eb F',
    'B C# D# E F# G G# A#',
    'E F# G# A B C C# D#',
    'A B C# D E F F# G#',
    'D E F# G A Bb B C#',
    'G A B C D Eb E F#',
  ],
  ScaleKind.minorSixthDiminished: [
    'C D Eb F G Ab A B',
    'F G Ab Bb C Db D E',
    'Bb C Db Eb F Gb G A',
    'Eb F Gb Ab Bb Cb C D',
    'Ab Bb Cb Db Eb Fb F G',
    'Db Eb Fb Gb Ab Bbb Bb C',
    'Gb Ab Bbb Cb Db Ebb Eb F',
    'B C# D E F# G G# A#',
    'E F# G A B C C# D#',
    'A B C D E F F# G#',
    'D E F G A Bb B C#',
    'G A Bb C D Eb E F#',
  ],
};

void main() {
  for (final MapEntry(key: kind, value: rows) in _table.entries) {
    test('${kind.wire} nos 12 tons, com a grafia', () {
      for (var i = 0; i < _tones.length; i++) {
        final key = KeySpec.parse(_tones[i])!;
        final degrees = scaleDegrees(kind, key);
        expect(degrees.join(' '), rows[i], reason: _tones[i]);
        // A classe de altura sobe sempre e concorda com os passos.
        expect(
          [for (final d in degrees) (d.pitchClass - key.tonic) % 12],
          [for (final (_, semitones) in kind.steps) semitones],
        );
      }
    });
  }

  test('as escalas do método não têm dedos: nada se inventa', () {
    for (final kind in _table.keys) {
      for (final tone in _tones) {
        final key = KeySpec.parse(tone)!;
        for (final right in [true, false]) {
          expect(scaleFingering(kind, key, right: right, octaves: 1), isNull);
          expect(
            colorScaleFingering(kind, key, right: right, octaves: 1),
            isNull,
          );
        }
      }
    }
  });
}
