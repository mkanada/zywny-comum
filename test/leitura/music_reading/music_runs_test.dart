// LM11: os trechos do aluno (`musicStudentRuns`): as regras 1 a 6 do passo e os
// exemplos do plano, em dó maior (fakePiece sem armadura). Os ids das notas são
// `m0`, `m1`… (melodia) e `b0`, `b1`… (baixo); aqui se olha a altura e a mão.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_runs.dart';
import 'package:zywny_comum/leitura/music_reading/music_sections.dart';

import 'music_fake.dart';

const _letters = 'cdefgab';

/// Os trechos da peça inteira, no [level].
List<MusicRun> _runs(MusicPiece piece, int level) {
  final whole = MusicSection(0, piece.measures.length - 1);
  return musicStudentRuns(piece, musicParts(piece), whole, level);
}

/// As notas de um trecho como "c4 d4" (letra e oitava, sem alteração).
String _names(MusicRun run) =>
    run.notes.map((note) => '${_letters[note.step!]}${note.octave}').join(' ');

/// Um trecho como "1:c4 d4" (a mão), com " (final)" na tônica final.
String _describe(MusicRun run) =>
    '${run.hand}:${_names(run)}${run.finalTonic ? ' (final)' : ''}';

void main() {
  test('quatro notas seguidas da mesma mão são um trecho', () {
    final piece = fakePiece(melody: 'c4/4 d4/4 e4/4 f4/4', bass: 'r/1');
    final runs = _runs(piece, 1);
    expect(runs.map(_describe), ['1:c4 d4 e4 f4']);
    expect(runs.single.attacks, 4);
  });

  test('no M3 o salto de ré a sol corta; o trecho de sol a ré tem 6 notas', () {
    final piece = fakePiece(
      melody: 'c4/4 d4/4 g4/4 f4/4 | e4/4 d4/4 c4/4 d4/4',
      bass: 'r/1 | r/1',
    );
    // [dó, ré] fica com 2 notas, e não é o compasso inteiro (a linha tem 4 ataques
    // no compasso): cai. O resto vai de sol a ré.
    expect(_runs(piece, 3).map(_describe), ['1:g4 f4 e4 d4 c4 d4']);
  });

  test('nota solta e salto de sexta não formam trecho', () {
    final piece = fakePiece(melody: 'c4/4 a5/4 e4/4 a5/4', bass: 'r/1');
    expect(_runs(piece, 1), isEmpty);
  });

  test('a pausa corta até o M3 e fica dentro do trecho a partir do M4', () {
    final piece = fakePiece(
      melody: 'c4/4 d4/4 r/4 e4/4 | f4/4 e4/4 d4/4 c4/4',
      bass: 'r/1 | r/1',
    );
    // No M3 o [dó, ré] cai (2 notas, não é o compasso inteiro).
    expect(_runs(piece, 3).map(_describe), ['1:e4 f4 e4 d4 c4']);
    final m4 = _runs(piece, 4);
    expect(m4.map(_describe), ['1:c4 d4 e4 f4 e4 d4 c4']);
    expect(m4.single.attacks, 7);
  });

  test('o compasso não corta o trecho, em nível nenhum', () {
    final piece = fakePiece(
      melody: 'c4/4 d4/4 e4/4 d4/4 | c4/4 d4/4 e4/4 d4/4',
      bass: 'r/1 | r/1',
    );
    expect(_runs(piece, 1).map(_describe), ['1:c4 d4 e4 d4 c4 d4 e4 d4']);
    expect(_runs(piece, 3).map(_describe), ['1:c4 d4 e4 d4 c4 d4 e4 d4']);
  });

  test('no M5 o dó no contratempo sai; fica ré mi fá', () {
    final piece = fakePiece(melody: 'r/8 c4/8 d4/4 e4/4 f4/4', bass: 'r/1');
    expect(_runs(piece, 5).map(_describe), ['1:d4 e4 f4']);
  });

  test('a semibreve sozinha, no M3, é um trecho (o compasso inteiro)', () {
    final piece = fakePiece(melody: 'c4/1 | f#4/1', bass: 'r/1 | r/1');
    // A f♯4 tem acidente, não é candidata: o compasso 2 não tem trecho.
    expect(_runs(piece, 3).map(_describe), ['1:c4']);
    expect(_runs(piece, 2), isEmpty, reason: 'só semínimas até o M2');
  });

  test('dois ataques que não são o compasso inteiro não formam trecho', () {
    final piece = fakePiece(melody: 'c4/4 d4/4 f#4/4 e4/4', bass: 'r/1');
    // [dó, ré] e [mi] somam 3 ataques, mas o compasso tem 4 na linha: nenhum serve.
    expect(_runs(piece, 3), isEmpty);
  });

  test('a continuação de ligadura entra no trecho da nota que a começa', () {
    final piece = fakePiece(
      melody: 'c4/2~ c4/2 | d4/4 e4/4 f4/4 g4/4',
      bass: 'r/1 | r/1',
    );
    final runs = _runs(piece, 4);
    expect(runs.map(_describe), ['1:c4 c4 d4 e4 f4 g4']);
    expect(runs.single.attacks, 5, reason: 'a continuação não é ataque');
  });

  test('no M1 só a direita toca: a esquerda é toda do app', () {
    final piece = fakePiece(
      melody: 'c4/4 d4/4 e4/4 d4/4 | r/1 | e4/4 d4/4 c4/4 d4/4 | c4/1',
      bass: 'c3/1 | f3/1 | r/1 | c3/1',
    );
    expect(_runs(piece, 1).map(_describe), ['1:c4 d4 e4 d4', '1:e4 d4 c4 d4']);
  });

  test('do M2 em diante a esquerda toca o baixo de cada compasso, e a tônica '
      'final é um trecho próprio', () {
    final piece = fakePiece(
      melody: 'c4/4 d4/4 e4/4 d4/4 | r/1 | e4/4 d4/4 c4/4 d4/4 | c4/1',
      bass: 'c3/1 | f3/1 | r/1 | c3/1',
    );
    final expected = [
      '1:c4 d4 e4 d4',
      '2:c3',
      '2:f3',
      '1:e4 d4 c4 d4',
      '2:c3 (final)',
    ];
    expect(_runs(piece, 2).map(_describe), expected);
    expect(_runs(piece, 3).map(_describe), [
      '1:c4 d4 e4 d4',
      '2:c3',
      '2:f3',
      '1:e4 d4 c4 d4 c4',
      '2:c3 (final)',
    ]);
  });

  test('a tônica final sozinha é um trecho próprio, mesmo com uma nota', () {
    final piece = fakePiece(
      melody: 'r/1 | r/1 | r/1',
      bass: 'r/1 | r/1 | r/2 c3/2',
    );
    expect(_runs(piece, 2).map(_describe), ['2:c3 (final)']);
  });

  test('no nível livre a melodia é toda do aluno: o salto e a alterada não a '
      'cortam, e nenhuma nota fica com o app (LP23, decisão A)', () {
    final piece = fakePiece(
      melody: 'c4/4 a5/4 f#4/4 e4/4 | d4/2 d4/2',
      bass: 'r/1 | r/1',
    );
    final ids = {
      for (final run in _runs(piece, kMusicFreeLevel))
        ...run.notes.map((n) => n.id),
    };
    expect(ids, {'m0', 'm1', 'm2', 'm3', 'm4', 'm5'});
    // Nos M1 a M5 a mesma peça deixa notas com o app (o salto corta, a alterada
    // sai do trecho): a escada da tela continua como era.
    final fromM1 = {
      for (final run in _runs(piece, 1)) ...run.notes.map((n) => n.id),
    };
    expect(fromM1, isNot(contains('m1')));
  });

  test('no nível livre a anacruse é do aluno; do M5 ela fica com o app', () {
    final piece = fakePiece(
      melody: 'c4/4 | d4/4 e4/4 f4/4 g4/4 | a4/1',
      bass: 'c3/4 | r/1 | r/1',
    );
    final free = {
      for (final run in _runs(piece, kMusicFreeLevel))
        ...run.notes.map((n) => n.id),
    };
    expect(free, contains('m0'));
    final fifth = {
      for (final run in _runs(piece, 5)) ...run.notes.map((n) => n.id),
    };
    expect(fifth, isNot(contains('m0')));
  });
}
