// LM10: o filtro 2 (`musicFilter2`, `musicFigureAllowed`, `musicMeterQuarters`):
// as figuras por nível, o ponto, a ligadura, a posição, a anacruse, o baixo do
// acorde e a partitura de teste (ode.t-2). Os ids das notas de `fakePiece` são
// `m0`, `m1`… (melodia) e `b0`, `b1`… (baixo), na ordem em que se escrevem.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_filter2.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_sections.dart';

import 'music_support.dart';

import 'music_fake.dart';

/// O filtro 2 sobre o trecho inteiro (ou sobre [section]), no [level].
MusicCandidates _at(MusicPiece piece, int level, {MusicSection? section}) {
  final whole = MusicSection(0, piece.measures.length - 1);
  return musicFilter2(piece, musicParts(piece), section ?? whole, level);
}

void main() {
  test('musicMeterQuarters: 3/4 tem 3 semínimas, 6/8 tem 3, 4/4 tem 4', () {
    expect(musicMeterQuarters('3/4'), 3);
    expect(musicMeterQuarters('6/8'), 3);
    expect(musicMeterQuarters('4/4'), 4);
    expect(musicMeterQuarters('2/4'), 2);
  });

  test('a mínima não entra no M1 nem no M2 e entra no M3', () {
    final piece = fakePiece(
      melody: 'c4/4 d4/4 e4/2 | c4/1',
      bass: 'c3/1 | c3/1',
    );
    // m2 é o mi4 da mínima.
    expect(_at(piece, 1).right, {'m0', 'm1'});
    expect(_at(piece, 2).right, {'m0', 'm1'});
    expect(_at(piece, 3).right, {'m0', 'm1', 'm2', 'm3'});
  });

  test('a pontuada e a colcheia só entram no M5', () {
    final piece = fakePiece(
      melody: 'c4/4. d4/8 e4/2 | c4/1',
      bass: 'c3/1 | c3/1',
    );
    expect(_at(piece, 4).right, {'m2', 'm3'}, reason: 'sem ponto nem colcheia');
    expect(_at(piece, 5).right, {'m0', 'm1', 'm2', 'm3'});
  });

  test('a ligadura só entra do M4; a continuação segue a nota que a começa', () {
    final piece = fakePiece(melody: 'c4/2~ c4/2 | c4/1', bass: 'c3/1 | c3/1');
    // m0 abre a ligadura, m1 é a continuação (tieEnd), m2 é o dó da 2.ª barra.
    expect(_at(piece, 2).right, isEmpty, reason: 'só semínimas até o M2');
    expect(_at(piece, 3).right, {'m2'}, reason: 'a ligadura ainda não entra');
    expect(_at(piece, 4).right, {'m0', 'm1', 'm2'});
  });

  test(
    'o trecho que começa na continuação não a leva (a ligadura é do trecho)',
    () {
      final piece = fakePiece(melody: 'c4/1~ | c4/1', bass: 'c3/1 | c3/1');
      expect(_at(piece, 4).right, {'m0', 'm1'});
      final second = _at(piece, 4, section: const MusicSection(1, 1));
      expect(second.right, isEmpty, reason: 'm1 é a continuação sem início');
    },
  );

  test('nota com acidente e fora da posição nunca entra', () {
    final piece = fakePiece(
      melody: 'c4/4 f#4/4 e4/4 d4/4 | c4/1',
      bass: 'c3/1 | c3/1',
    );
    // O fá♯4 (m1) altera; o dó4 do começo (m0) e o da barra 2 estão na posição.
    expect(_at(piece, 1).right, {'m0', 'm2', 'm3'});
    expect(_at(piece, 2).right, isNot(contains('m1')));
    expect(_at(piece, 5).right, isNot(contains('m1')));
  });

  test('um lá5 numa melodia de dó4 a sol4 fica fora da posição', () {
    final piece = fakePiece(
      melody: 'c4/4 e4/4 g4/4 c4/4 | c4/4 e4/4 g4/4 a5/4',
      bass: 'c3/1 | c3/1',
    );
    // A posição é dó4 a sol4 (low 28): o lá5 (m7) não cabe em nenhum nível.
    for (var level = 1; level <= 5; level++) {
      expect(_at(piece, level).right, isNot(contains('m7')), reason: 'M$level');
    }
    expect(_at(piece, 5).right, containsAll(['m0', 'm1', 'm3', 'm4', 'm5']));
  });

  test('a anacruse não entra (nem a esquerda dela)', () {
    final piece = fakePiece(
      melody: 'e4/4 | c4/4 d4/4 e4/4 f4/4',
      bass: 'c3/4 | c3/4 c3/4 c3/4 c3/4',
    );
    // m0 é o mi4 da anacruse (1 semínima de uma 4/4); b0 é o dó3 dela.
    final c = _at(piece, 1);
    expect(c.right, {'m1', 'm2', 'm3', 'm4'});
    expect(c.left, {'b1', 'b2', 'b3', 'b4'});
  });

  test('no baixo do acorde só a nota mais grave é do aluno', () {
    final piece = fakePiece(
      melody: 'c4/1 | c4/1',
      bass: 'c3+g3/2 c3+g3/2 | c3/1',
    );
    // b0 e b2 são os dós3 (a mais grave de cada acorde); b1 e b3 os sóis3.
    final c = _at(piece, 3);
    expect(c.left, {'b0', 'b2', 'b4'});
    expect(c.left, isNot(contains('b1')));
    expect(c.left, isNot(contains('b3')));
  });

  test('ode.t-2: M1 tem 24 notas da direita e nenhuma da esquerda', () {
    final piece = musicOfFixture('ode.t-2').piece;
    final c = _at(piece, 1);
    expect(c.right.length, 24);
    expect(c.left, isEmpty, reason: 'o baixo é todo de mínimas');
  }, skip: musicVerovioSkip);

  test('ode.t-2: M3 tem 26 da direita (mais as mínimas dos compassos 4 e 8) e '
      '16 da esquerda', () {
    final piece = musicOfFixture('ode.t-2').piece;
    final c = _at(piece, 3);
    expect(c.right.length, 26);
    expect(c.left.length, 16);
  }, skip: musicVerovioSkip);

  test('ode.t-2: M5 tem as 30 notas da direita', () {
    final piece = musicOfFixture('ode.t-2').piece;
    expect(_at(piece, 5).right.length, 30);
  }, skip: musicVerovioSkip);

  test('um nível fora de 1 a 6 não passa no assert', () {
    final piece = fakePiece(melody: 'c4/1', bass: 'c3/1');
    expect(() => _at(piece, 7), throwsA(isA<AssertionError>()));
  });

  test(
    'o nível livre (LP23.2) aceita a semicolcheia e o ponto duplo; o M5 não',
    () {
      // A semicolcheia (16) e a pontuada dupla (4..) são figuras que os M1 a M5 não
      // tocam; o nível livre aceita todas.
      final piece = fakePiece(
        melody: 'c4/16 d4/16 e4/4.. f4/8 g4/4 a4/16 | c4/1',
        bass: 'c3/1 | c3/1',
      );
      final free = _at(piece, kMusicFreeLevel).right;
      expect(free, containsAll(['m0', 'm1', 'm2']));
      final m5 = _at(piece, kMusicLevels).right;
      expect(m5, isNot(contains('m0')), reason: 'a semicolcheia não é do M5');
      expect(m5, isNot(contains('m2')), reason: 'o ponto duplo não é do M5');
    },
  );

  test('o nível livre é a melodia toda (LP23, decisão A): a alterada e a que '
      'sai da janela são candidatas; o M5 não', () {
    final piece = fakePiece(
      melody: 'c4/4 a5/4 f#4/4 r/4 | c4/1',
      bass: 'c3/1 | c3/1',
    );
    final free = _at(piece, kMusicFreeLevel).right;
    expect(free, containsAll(['m0', 'm1', 'm2']));
    final m5 = _at(piece, kMusicLevels).right;
    expect(m5, isNot(contains('m1')), reason: 'o lá5 está fora da janela');
  });
}
