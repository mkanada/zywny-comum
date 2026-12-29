// EX17 — a grade da lead sheet (`leadSheetChords`): cada cifra com a hora e a
// duração exatas, a grafia `7M`, o baixo, e os erros com o compasso.

import 'package:test/test.dart';
import 'package:zywny_music/lead_sheet.dart';
import 'package:zywny_music/melody.dart';

/// Uma cifra num compasso: a hora (em semínimas, dentro dele), o nome na grafia
/// da EX01 (`null`: o tipo não tem nome) e o tipo como o arquivo o diz.
typedef _Harm = (double, String?, String);

/// Uma melodia em 4/4 com um compasso por item de [bars], cada um com as cifras
/// dele. Quem lê as cifras do arquivo é o Verovio (o teste do app).
MelodyScore _score(List<List<_Harm>> bars) => MelodyScore(
  notes: const [MelodyNote(pitch: 72, start: 0, beats: 1)],
  measures: [
    for (var m = 0; m < bars.length; m++)
      MelodyMeasure(start: m * 4, beats: 4, time: '4/4'),
  ],
  changes: const [],
  fifths: 0,
  minor: false,
  harmonies: [
    for (var m = 0; m < bars.length; m++)
      for (final (at, symbol, kind) in bars[m])
        MelodyHarmony(start: m * 4 + at, symbol: symbol, kind: kind),
  ],
);

void main() {
  _parte3();
  _parte4();
}

void _parte1() {
  test('uma partitura sem cifra', () {
    final messages = <String>[];
    final chords = leadSheetChords(_score([[]]), error: messages.add);
    expect(chords, isNull);
    expect(messages.single, 'a partitura não tem cifras (`<harmony>`)');
  });
  test('a primeira cifra depois do começo', () {
    final messages = <String>[];
    final chords = leadSheetChords(
      _score([
        [(2, 'C', 'major')],
      ]),
      error: messages.add,
    );
    expect(chords, isNull);
    expect(messages.single, contains('o compasso 1 não tem cifra'));
  });
  test('um tipo de acorde sem nome na grafia da EX01', () {
    final messages = <String>[];
    final chords = leadSheetChords(
      _score([
        [(0, 'C', 'major')],
        [(0, null, 'pedal')],
      ]),
      error: messages.add,
    );
    expect(chords, isNull);
    expect(messages.single, contains('o compasso 2'));
    expect(messages.single, contains('pedal'));
  });
}

void _parte2() {
  test('uma cifra que a EX01 não lê, com o compasso', () {
    final messages = <String>[];
    final chords = leadSheetChords(
      _score([
        [(0, 'C', 'major')],
        [(0, 'Dzz9', 'major')],
      ]),
      error: messages.add,
    );
    expect(chords, isNull);
    expect(messages.single, startsWith('o compasso 2: a cifra `Dzz9`'));
  });
}

void _parte3() {
  test('as cifras dão a hora, a duração e o compasso de cada uma', () {
    final score = _score([
      [(0, 'Cmaj7', 'major-seventh')],
      [(0, 'G7', 'dominant'), (2, 'Am7', 'minor-seventh')],
    ]);
    final chords = leadSheetChords(score);
    expect(chords, isNotNull);
    expect([for (final c in chords!) c.label], ['Cmaj7', 'G7', 'Am7']);
    expect([for (final c in chords) c.start], [0, 4, 6]);
    expect([for (final c in chords) c.beats], [4, 2, 2]);
    expect([for (final c in chords) c.bar], [0, 1, 1]);
    expect(chords.first.chord.root, 0);
    expect(chords[1].chord.pitchClasses, contains(11), reason: 'G7 tem o Fá');
  });
  test('a grafia `text` do arquivo vale: `7M` sai como `C7M` e lê o maj7', () {
    final score = _score([
      [(0, 'C7M', 'major-seventh')],
    ]);
    final chords = leadSheetChords(score)!;
    expect(chords.single.label, 'C7M');
    expect(chords.single.chord.pitchClasses, {0, 4, 7, 11});
  });
  test('o `text` com `(b5)` e o baixo (`C/E`) saem na grafia da EX01', () {
    final score = _score([
      [(0, 'Bm7(b5)', 'half-diminished')],
      [(0, 'C/E', 'major')],
    ]);
    final chords = leadSheetChords(score)!;
    expect(chords[0].label, 'Bm7(b5)');
    expect(chords[0].chord.pitchClasses, {11, 2, 5, 9});
    expect(chords[1].label, 'C/E');
    expect(chords[1].chord.bass, 4);
  });
}

// Testes: erros, com o compasso
void _parte4() {
  test('duas cifras no mesmo compasso, cada uma com o seu tempo', () {
    final score = _score([
      [(0, 'Dm', 'minor'), (2, 'Am', 'minor')],
      [(0, 'G7', 'dominant')],
    ]);
    final chords = leadSheetChords(score)!;
    expect([for (final c in chords) c.start], [0, 2, 4]);
    expect([for (final c in chords) c.label], ['Dm', 'Am', 'G7']);
    expect([for (final c in chords) c.beats], [2, 2, 4]);
  });
  test('a troca no meio do compasso sai com o tempo que tem', () {
    final score = _score([
      [(0, 'F', 'major'), (1, 'C', 'major')],
      [(0, 'G7', 'dominant')],
    ]);
    final chords = leadSheetChords(score)!;
    expect([for (final c in chords) c.start], [0, 1, 4]);
    expect([for (final c in chords) c.beats], [1, 3, 4]);
    expect([for (final c in chords) c.bar], [0, 0, 1]);
  });
  group('erros, com o compasso', () {
    _parte1();
    _parte2();
  });
}
