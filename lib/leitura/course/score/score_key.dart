// EX05 — a armadura e a extensão de uma partitura **ABC**, antes de renderizar.
//
// `Transposition.toFifths` (Q00) escolhe o intervalo pela nota mais grave e a
// mais aguda da partitura (as do piano). O Verovio ainda não rodou quando a
// rodada é sorteada, e o ABC é o texto que o app mesmo escreve (o corpo do
// autor e o cabeçalho de `abcSource`), então ele se lê aqui. **O MusicXML não:**
// a informação musical dele vem do Verovio (`writtenKeyReaderOf`, em
// `exercise/score_measures.dart`; regra do projeto no `CLAUDE.md`). Dart puro,
// sem Flutter e sem FFI.
//
// Só o necessário para transpor: a armadura, e a altura MIDI mais grave e mais
// aguda. Ornamento, pausa e compasso não entram.

import 'dart:math' show max, min;

import 'package:meta/meta.dart';

/// O que a transposição precisa da partitura escrita: a armadura (quintas, +
/// sustenidos) e as alturas extremas (MIDI, C4 = 60).
@immutable
class WrittenKey {
  const WrittenKey({
    required this.fifths,
    required this.lowest,
    required this.highest,
  });

  /// Sustenidos (+) ou bemóis (−) da armadura escrita.
  final int fifths;

  /// A nota mais grave e a mais aguda da partitura, em MIDI.
  final int lowest;
  final int highest;
}

/// A leitura de [abc], o que vai ao Verovio: ABC completo ou o corpo com o
/// cabeçalho do `abcSource` (`K:`). `null` quando a armadura não se lê: um `K:`
/// que não é um tom maior nem menor (um modo, como `K:Ador`).
WrittenKey? readAbcWrittenKey(String abc) => _readAbc(abc);

/// Altura MIDI da letra [step] (`C`…`B`) na oitava 4, sem alteração.
const _stepSemitones = {
  'C': 0,
  'D': 2,
  'E': 4,
  'F': 5,
  'G': 7,
  'A': 9,
  'B': 11,
};

/// Quintas da letra de uma armadura (C = 0, G = 1, F = −1): a armadura de
/// `Am` é a de Dó, que é a de `C` com a mesma posição no círculo.
const _stepFifths = {'C': 0, 'G': 1, 'D': 2, 'A': 3, 'E': 4, 'B': 5, 'F': -1};

const _sharpOrder = 'FCGDAEB';
const _flatOrder = 'BEADGCF';

/// Altura de referência quando a partitura não tem nota nenhuma: a transposição
/// não tem o que cuidar, e 60 (dó central) fica no meio do piano.
const _noNotesMidi = 60;

WrittenKey? _readAbc(String abc) {
  final body = StringBuffer();
  int? fifths;
  for (final line in abc.split('\n')) {
    final field = RegExp(r'^\s*([A-Za-z]):(.*)$').firstMatch(line);
    if (field != null) {
      // Só o primeiro `K:` vale: a armadura do começo da peça.
      if (field.group(1) == 'K' && fifths == null) {
        fifths = _abcKeyFifths(field.group(2)!);
        if (fifths == null) return null;
      }
      continue;
    }
    body.writeln(line);
  }
  // `K:` ausente: o ABC sem armadura soa em dó (o `abcSource` sempre escreve).
  final key = fifths ?? 0;
  final extremes = _extremesOf(_abcMidis(body.toString(), key));
  return WrittenKey(
    fifths: key,
    lowest: extremes.lowest,
    highest: extremes.highest,
  );
}

/// As alturas MIDI de cada nota do corpo ABC [body] (sem o cabeçalho), com a
/// armadura [key] para as notas sem acidente escrito.
List<int> _abcMidis(String body, int key) {
  final text = body
      .replaceAll(RegExp(r'"[^"]*"'), ' ') // cifras e textos
      .replaceAll(RegExp(r'![^!]*!'), ' ') // ornamentos entre `!`
      .replaceAll(RegExp(r'\[[A-Za-z]:[^\]]*\]'), ' ') // campos no meio
      .replaceAll(RegExp(r'%.*'), ' '); // comentários
  // Acidente escrito vale até o fim do compasso, para a mesma altura.
  final barAccidentals = <String, int>{};
  final midis = <int>[];
  final notes = RegExp(r"(\^\^|\^|__|_|=)?([A-Ga-g])([,']*)|\|");
  for (final match in notes.allMatches(text)) {
    if (match.group(2) == null) {
      barAccidentals.clear();
    } else {
      midis.add(_abcMidi(match, key, barAccidentals));
    }
  }
  return midis;
}

/// A altura MIDI de uma nota do ABC: o acidente escrito (se houver), a letra e
/// as vírgulas ou os apóstrofos da oitava. O acidente escrito entra em
/// [barAccidentals]; sem ele, vale o da compasso, ou o da armadura [key].
int _abcMidi(RegExpMatch match, int key, Map<String, int> barAccidentals) {
  final accidental = match.group(1);
  final letter = match.group(2)!;
  final marks = match.group(3)!;
  final written = '$letter$marks';
  final int alter;
  if (accidental != null) {
    alter = _accidentalAlter(accidental);
    barAccidentals[written] = alter;
  } else {
    alter =
        barAccidentals[written] ??
        _keySignatureAlter(letter.toUpperCase(), key);
  }
  final octave =
      (letter == letter.toLowerCase() ? 5 : 4) +
      "'".allMatches(marks).length -
      ','.allMatches(marks).length;
  return (octave + 1) * 12 + _stepSemitones[letter.toUpperCase()]! + alter;
}

/// A alteração de um acidente do ABC (`^`, `^^`, `_`, `__` ou `=`).
int _accidentalAlter(String accidental) => switch (accidental) {
  '^' => 1,
  '^^' => 2,
  '_' => -1,
  '__' => -2,
  _ => 0,
};

/// A nota mais grave e a mais aguda de [midis]; sem nota, o dó central.
({int lowest, int highest}) _extremesOf(List<int> midis) {
  if (midis.isEmpty) return (lowest: _noNotesMidi, highest: _noNotesMidi);
  return (lowest: midis.reduce(min), highest: midis.reduce(max));
}

/// A armadura de um campo `K:` do ABC: `G`, `Bb`, `Am`, `F# minor`, com
/// `clef=…` depois. `null` para modos e o que não é tom.
int? _abcKeyFifths(String value) {
  final parts = value.trim().split(RegExp(r'\s+'));
  final tonic = RegExp(r'^([A-G])([#b]?)(m|min|minor)?$')
      .firstMatch(parts.first);
  if (tonic == null) return null;
  var minor = tonic.group(3) != null;
  if (parts.length > 1) {
    switch (parts[1]) {
      case 'major' || 'maj':
        break;
      case 'minor' || 'min' || 'm':
        minor = true;
        break;
      default:
        if (!parts[1].startsWith('clef=')) return null;
    }
  }
  return _tonicFifths(tonic.group(1)!, tonic.group(2)!, minor: minor);
}

/// A armadura (quintas) do tom maior de tônica [tonic] (`C`, `Bb`, `F#`).
int majorFifthsOf(String tonic) {
  final alter = tonic.length > 1 ? (tonic[1] == '#' ? 1 : -1) : 0;
  return _stepFifths[tonic[0]]! + 7 * alter;
}

int _tonicFifths(String letter, String accidental, {required bool minor}) {
  final major = majorFifthsOf('$letter$accidental');
  return minor ? major - 3 : major;
}

/// A alteração que a armadura de [fifths] põe na letra [step] (`C`…`B`).
int _keySignatureAlter(String step, int fifths) {
  if (fifths > 0 && _sharpOrder.indexOf(step) < fifths) return 1;
  if (fifths < 0 && _flatOrder.indexOf(step) < -fifths) return -1;
  return 0;
}
