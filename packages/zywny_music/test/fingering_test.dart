// EX06 e ES01 — `scaleFingering` (as regras do dedilhado em todos os tons e os
// valores escritos) e `arpeggioFingering` (o que Pike traz, e `null` fora).

import 'package:test/test.dart';
import 'package:zywny_music/chord_degree.dart';
import 'package:zywny_music/fingering.dart';
import 'package:zywny_music/scale.dart';

KeySpec _key(String texto) {
  final key = KeySpec.parse(texto);
  expect(key, isNotNull, reason: 'o tom `$texto`');
  return key!;
}

const _majors = [
  'C', 'G', 'D', 'A', 'E', 'B', 'F', 'Bb', 'Eb', 'Ab', 'Db', 'Gb', //
];
const _minors = [
  'Am',
  'Em',
  'Bm',
  'F#m',
  'C#m',
  'G#m',
  'Dm',
  'Gm',
  'Cm',
  'Fm',
  'Bbm',
  'Ebm', //
];

/// As formas que têm tabela, com os tons de cada uma e o sentido.
const _cases = [
  (ScaleKind.major, _majors, false),
  (ScaleKind.harmonicMinor, _minors, false),
  (ScaleKind.melodicMinor, _minors, false),
  (ScaleKind.melodicMinor, _minors, true),
];

const _blackKeys = {1, 3, 6, 8, 10};

/// As classes de altura da escala, da tônica ao topo. A melódica que desce tem
/// as notas da natural.
List<int> _pitchClasses(
  ScaleKind kind,
  KeySpec key,
  int octaves, {
  required bool descending,
}) {
  final notes = kind == ScaleKind.melodicMinor && descending
      ? ScaleKind.naturalMinor
      : kind;
  return [
    for (var i = 0; i <= 7 * octaves; i++)
      (key.tonic + notes.steps[i % 7].$2) % 12,
  ];
}

List<int> _fingers(
  String tom,
  ScaleKind kind, {
  required bool right,
  required int octaves,
  bool descending = false,
}) => scaleFingering(
  kind,
  _key(tom),
  right: right,
  octaves: octaves,
  descending: descending,
)!;

/// Confere as regras de um dedilhado, da tônica ao topo.
void _checkRules(
  List<int> fingers,
  List<int> pitchClasses, {
  required bool right,
  required bool secondMayCross,
  required String reason,
}) {
  expect(fingers.length, pitchClasses.length, reason: reason);
  for (var i = 0; i < fingers.length; i++) {
    expect(fingers[i], inInclusiveRange(1, 5), reason: reason);
    if (_blackKeys.contains(pitchClasses[i])) {
      expect(
        fingers[i],
        isNot(1),
        reason: '$reason: polegar na preta, nota $i',
      );
    }
    if (fingers[i] == 5) {
      expect(
        i == 0 || i == fingers.length - 1,
        isTrue,
        reason: '$reason: 5 no meio, nota $i',
      );
    }
  }
  for (var i = 1; i < fingers.length; i++) {
    // Na direção que afasta a mão do polegar (subindo na direita, descendo na
    // esquerda, vistas sempre da grave para a aguda).
    final a = fingers[i - 1], b = fingers[i];
    final why = '$reason: $a e $b nas notas ${i - 1} e $i';
    expect(b, isNot(a), reason: why);
    final crossing = right ? b < a : b > a;
    if (!crossing) {
      expect((b - a).abs(), 1, reason: '$why: a mão abriu um dedo');
      continue;
    }
    final thumb = right ? b : a, over = right ? a : b;
    expect(thumb, 1, reason: '$why: só o polegar passa por baixo');
    expect(
      {3, 4, if (secondMayCross) 2},
      contains(over),
      reason: '$why: só o 3 ou o 4 cruza por cima',
    );
  }
}

void main() {
  _regras();
  _valores();
  _semTabela();
  _cromatica();
  _blues();
  _arpejos();
}

void _regras() {
  group('regras, em todo tom, forma, mão e 1 a 4 oitavas', () {
    for (final (kind, tones, descending) in _cases) {
      final name = '${kind.wire}${descending ? ', descida' : ''}';
      test(name, () {
        for (final tom in tones) {
          for (final right in [true, false]) {
            for (var octaves = 1; octaves <= 4; octaves++) {
              _checkRules(
                _fingers(
                  tom,
                  kind,
                  right: right,
                  octaves: octaves,
                  descending: descending,
                ),
                _pitchClasses(kind, _key(tom), octaves, descending: descending),
                right: right,
                secondMayCross: tom == 'Bbm' || tom == 'Ebm',
                reason:
                    '$name, $tom, ${right ? 'direita' : 'esquerda'}, '
                    '$octaves oitava(s)',
              );
            }
          }
        }
      });
    }

    test('subindo e descendo, o topo (o da descida) não repete dedo', () {
      for (final (kind, tones, _) in _cases.take(3)) {
        for (final tom in tones) {
          for (final right in [true, false]) {
            for (var octaves = 1; octaves <= 4; octaves++) {
              final up = _fingers(tom, kind, right: right, octaves: octaves);
              final down = _fingers(
                tom,
                kind,
                right: right,
                octaves: octaves,
                descending: true,
              );
              final all = [...up.take(up.length - 1), ...down.reversed];
              for (var i = 1; i < all.length; i++) {
                expect(
                  all[i],
                  isNot(all[i - 1]),
                  reason: '${kind.wire} $tom $right $octaves, nota $i',
                );
              }
            }
          }
        }
      }
    });

    test('a descida só muda na menor melódica', () {
      for (final (kind, tones, _) in _cases.take(2)) {
        for (final tom in tones) {
          for (final right in [true, false]) {
            expect(
              _fingers(tom, kind, right: right, octaves: 2, descending: true),
              _fingers(tom, kind, right: right, octaves: 2),
            );
          }
        }
      }
    });

    test('enarmônicos têm o mesmo dedilhado', () {
      expect(
        _fingers('F#', ScaleKind.major, right: true, octaves: 2),
        _fingers('Gb', ScaleKind.major, right: true, octaves: 2),
      );
      expect(
        _fingers('D#m', ScaleKind.harmonicMinor, right: false, octaves: 2),
        _fingers('Ebm', ScaleKind.harmonicMinor, right: false, octaves: 2),
      );
    });
  });
}

/// Um valor escrito: o tom, a forma, e os dedos de cada mão em [octaves].
void _escrito(
  String nome,
  String tom,
  ScaleKind kind, {
  required String right,
  required String left,
  int octaves = 1,
  bool descending = false,
}) {
  List<int> ler(String dedos) => [
    for (final d in dedos.replaceAll(' ', '').split('')) int.parse(d),
  ];
  test(nome, () {
    for (final (mao, dedos) in [(true, right), (false, left)]) {
      expect(
        _fingers(
          tom,
          kind,
          right: mao,
          octaves: octaves,
          descending: descending,
        ),
        ler(dedos),
        reason: mao ? 'direita' : 'esquerda',
      );
    }
  });
}

void _valores() {
  group('valores escritos', () {
    _escrito(
      'dó maior, uma oitava',
      'C',
      ScaleKind.major,
      right: '12312345',
      left: '54321321',
    );
    _escrito(
      'dó maior, duas oitavas: o 5 só no topo',
      'C',
      ScaleKind.major,
      octaves: 2,
      right: '1231234 12312345',
      left: '5432132 14321321',
    );
    _escrito(
      'dó maior, três oitavas (a lição 21 do Clementi)',
      'C',
      ScaleKind.major,
      octaves: 3,
      right: '1231234 1231234 12312345',
      left: '5432132 1432132 14321321',
    );
    _escrito(
      'fá maior',
      'F',
      ScaleKind.major,
      octaves: 2,
      right: '1234123 12341234',
      left: '5432132 14321321',
    );
    _escrito(
      'si maior: o polegar da esquerda não vai no fá♯',
      'B',
      ScaleKind.major,
      octaves: 2,
      right: '1231234 12312345',
      left: '4321432 13214321',
    );
    _escrito(
      'si♭ maior',
      'Bb',
      ScaleKind.major,
      octaves: 2,
      right: '4123123 41231234',
      left: '3214321 32143213',
    );
    _escrito(
      'si♭ menor harmônica',
      'Bbm',
      ScaleKind.harmonicMinor,
      octaves: 2,
      right: '4123123 41231234',
      left: '2132143 21321432',
    );
    _escrito(
      'fá♯ menor melódica, subindo',
      'F#m',
      ScaleKind.melodicMinor,
      right: '23123412',
      left: '43213214',
    );
    _escrito(
      'fá♯ menor melódica, descendo',
      'F#m',
      ScaleKind.melodicMinor,
      descending: true,
      right: '34123123',
      left: '43213214',
    );
    _escrito(
      'dó♯ menor melódica, subindo',
      'C#m',
      ScaleKind.melodicMinor,
      right: '23123412',
      left: '32143213',
    );
    _escrito(
      'sol♯ menor melódica, descendo',
      'G#m',
      ScaleKind.melodicMinor,
      descending: true,
      right: '34123123',
      left: '32132143',
    );
  });
}

void _semTabela() {
  test('a natural, as outras escalas e zero oitavas não têm dedilhado', () {
    for (final kind in ScaleKind.values) {
      if (_cases.any((c) => c.$1 == kind)) continue;
      expect(
        scaleFingering(kind, _key('Am'), right: true, octaves: 1),
        isNull,
        reason: kind.wire,
      );
    }
    expect(
      scaleFingering(ScaleKind.major, _key('C'), right: true, octaves: 0),
      isNull,
    );
  });
}

/// As regras que valem para a cromática, o blues e a diminuta: o polegar nunca
/// em preta, nunca o mesmo dedo em duas notas seguidas, o 5 só nas pontas e,
/// quando a mão troca de posição, só o polegar passa por baixo.
void _checkColorRules(
  List<int> fingers,
  List<int> pitchClasses, {
  required bool right,
  required String reason,
}) {
  expect(fingers.length, pitchClasses.length, reason: reason);
  for (var i = 0; i < fingers.length; i++) {
    expect(fingers[i], inInclusiveRange(1, 5), reason: reason);
    if (_blackKeys.contains(pitchClasses[i])) {
      expect(fingers[i], isNot(1), reason: '$reason: polegar na preta, $i');
    }
    if (fingers[i] == 5) {
      expect(i == 0 || i == fingers.length - 1, isTrue, reason: '$reason: $i');
    }
    if (i == 0) continue;
    final a = fingers[i - 1], b = fingers[i];
    expect(b, isNot(a), reason: '$reason: dedo repetido na nota $i');
    if (right ? b < a : b > a) {
      expect(right ? b : a, 1, reason: '$reason: $a e $b, nota $i');
    }
  }
}

void _cromatica() {
  group('cromática, por regra', () {
    test('em toda tônica, mão e 1 a 3 oitavas', () {
      for (final tom in _majors) {
        for (final right in [true, false]) {
          for (var octaves = 1; octaves <= 3; octaves++) {
            _checkColorRules(
              chromaticFingering(_key(tom), right: right, octaves: octaves),
              [
                for (var i = 0; i <= 12 * octaves; i++)
                  (_key(tom).tonic + i) % 12,
              ],
              right: right,
              reason: '$tom $right $octaves',
            );
          }
        }
      }
    });

    test('desde dó: 2 em dó e fá na direita, em mi e si na esquerda', () {
      expect(chromaticFingering(_key('C'), right: true, octaves: 1), [
        2, 3, 1, 3, 1, 2, 3, 1, 3, 1, 3, 1, 2, //
      ]);
      expect(chromaticFingering(_key('C'), right: false, octaves: 1), [
        1, 3, 1, 3, 2, 1, 3, 1, 3, 1, 3, 2, 1, //
      ]);
    });
  });
}

void _blues() {
  group('blues e diminuta (tabela não conferida no teclado)', () {
    for (final (kind, tones) in [
      (ScaleKind.blues, ['C', 'F', 'G', 'D', 'A', 'E']),
      (ScaleKind.diminishedWh, ['C', 'Db', 'D']),
    ]) {
      test(kind.wire, () {
        for (final tom in tones) {
          for (final right in [true, false]) {
            for (var octaves = 1; octaves <= 4; octaves++) {
              final n = kind.steps.length;
              _checkColorRules(
                colorScaleFingering(
                  kind,
                  _key(tom),
                  right: right,
                  octaves: octaves,
                )!,
                [
                  for (var i = 0; i <= n * octaves; i++)
                    (_key(tom).tonic + kind.steps[i % n].$2) % 12,
                ],
                right: right,
                reason: '${kind.wire} $tom $right $octaves',
              );
            }
          }
        }
      });
    }

    test('fora da tabela é nulo, e scaleFingering segue sem eles', () {
      expect(
        colorScaleFingering(
          ScaleKind.diminishedWh,
          _key('E'),
          right: true,
          octaves: 1,
        ),
        isNull,
      );
      expect(
        colorScaleFingering(
          ScaleKind.major,
          _key('C'),
          right: true,
          octaves: 1,
        ),
        isNull,
      );
      expect(
        scaleFingering(ScaleKind.blues, _key('C'), right: true, octaves: 1),
        isNull,
      );
    });
  });
}

// Testes: arpejo de tríade (Pike, exemplo 126)
void _arpejos() {
  group('arpejo de tríade (Pike, exemplo 126)', () {
    test('dó maior, mão direita: 1 2 3 5 numa oitava', () {
      expect(arpeggioFingering(_key('C'), right: true, octaves: 1), [
        1,
        2,
        3,
        5,
      ]);
    });

    test('duas oitavas: 1 2 3 1 2 3 5, como no exemplo do livro', () {
      expect(arpeggioFingering(_key('C'), right: true, octaves: 2), [
        1,
        2,
        3,
        1,
        2,
        3,
        5,
      ]);
    });

    test('mão esquerda: 5 3 2 1 numa oitava', () {
      expect(arpeggioFingering(_key('C'), right: false, octaves: 1), [
        5,
        3,
        2,
        1,
      ]);
    });

    test('tônica fora da família não tem dedilhado', () {
      expect(arpeggioFingering(_key('Bb'), right: true, octaves: 1), isNull);
    });
  });
}
