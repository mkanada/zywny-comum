// LM09: a medida "Mão" (`musicHandOf`, `musicHandsOf`): as partituras de teste
// (ode.t-2 e menor.t5), a janela principal, o empate pela mediana, a alteração
// que não cobre e as janelas que a melodia pede.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_hand.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_sections.dart';

import 'music_support.dart';

import 'music_fake.dart';

/// O trecho que cobre a peça inteira (as partituras de teste são de um trecho).
MusicSection _wholePiece(MusicPiece piece) =>
    MusicSection(0, piece.measures.length - 1);

void main() {
  test('ode.t-2: direita low 28 (dó4 a sol4), 30 dentro, 1 posição', () {
    final piece = musicOfFixture('ode.t-2').piece;
    final hands = musicHandsOf(piece, musicParts(piece), _wholePiece(piece));
    expect(hands.right.main.low, 28);
    expect(hands.right.inside, 30);
    expect(hands.right.outside, 0);
    expect(hands.right.positions, 1);
  }, skip: musicVerovioSkip);

  test('ode.t-2: esquerda low 18 (sol2 a ré3), 16 dentro, 1 posição', () {
    final piece = musicOfFixture('ode.t-2').piece;
    final hands = musicHandsOf(piece, musicParts(piece), _wholePiece(piece));
    expect(hands.left.main.low, 18);
    expect(hands.left.inside, 16);
    expect(hands.left.positions, 1);
  }, skip: musicVerovioSkip);

  test('menor.t5: direita low 33 (lá4 a mi5), o sol♯4 de fora, 2 posições', () {
    final piece = musicOfFixture('menor.t5').piece;
    final hands = musicHandsOf(piece, musicParts(piece), _wholePiece(piece));
    expect(hands.right.main.low, 33);
    expect(hands.right.outside, 1);
    expect(hands.right.positions, 2);
  }, skip: musicVerovioSkip);

  test(
    'melodia que sobe uma oitava: principal ré4 a lá4 (low 29), 2 posições',
    () {
      final piece = fakePiece(
        melody: 'c4/4 d4/4 e4/4 f4/4 | g4/4 a4/4 b4/4 c5/4',
        bass: 'c3/1 | c3/1',
      );
      final hand = musicHandsOf(
        piece,
        musicParts(piece),
        _wholePiece(piece),
      ).right;
      // Quatro janelas cobrem 5 ataques (low 28 a 31); a mediana é 31,5, os
      // centros 31 e 32 empatam, e fica a de low menor.
      expect(hand.main.low, 29);
      expect(hand.inside, 5);
      expect(hand.outside, 3);
      expect(hand.positions, 2);
    },
  );

  test('nota alterada não cabe na janela, mesmo com grau dentro dela', () {
    final piece = fakePiece(melody: 'c4/4 f#4/4 b3/4 g4/4', bass: 'c3/1');
    final notes = piece.onStaff(1).toList();
    final window = MusicHandPosition(28);
    expect(window.covers(notes[0]), isTrue, reason: 'dó4 natural');
    expect(window.covers(notes[1]), isFalse, reason: 'fá♯4 altera');
    expect(window.covers(notes[2]), isFalse, reason: 'si3 está abaixo');
    expect(window.covers(notes[3]), isTrue, reason: 'sol4 é o último dedo');
  });

  test('alteração escrita fora da janela conta em outside', () {
    final piece = fakePiece(melody: 'c4/4 f#4/4 e4/4 d4/4', bass: 'c3/1');
    final hand = musicHandsOf(
      piece,
      musicParts(piece),
      _wholePiece(piece),
    ).right;
    // dó4, mi4 e ré4 cabem na janela de si3 a fá4 (low 27), o fá♯4 não.
    expect(hand.main.low, 27);
    expect(hand.inside, 3);
    expect(hand.outside, 1);
    expect(hand.positions, 1);
  });

  test('um acorde conta uma vez: a direita toca a nota mais aguda', () {
    final piece = fakePiece(melody: 'c4+g4/2 d4/2', bass: 'c3/1');
    final hand = musicHandsOf(
      piece,
      musicParts(piece),
      _wholePiece(piece),
    ).right;
    // Duas notas na medida: o sol4 do acorde e o ré4. Low 28 (dó4 a sol4).
    expect(hand.main.low, 28);
    expect(hand.inside + hand.outside, 2);
    expect(hand.inside, 2);
  });

  test('a esquerda usa a nota mais grave do acorde do baixo', () {
    final piece = fakePiece(melody: 'c4/1', bass: 'c3+g2/1');
    final hand = musicHandsOf(
      piece,
      musicParts(piece),
      _wholePiece(piece),
    ).left;
    // Só o sol2 (grau 18) entra: a janela de centro mais perto dele é a de
    // low 16, que tem o sol2 no centro (o terceiro dedo).
    expect(hand.inside + hand.outside, 1);
    expect(hand.main.low, 16);
    expect(hand.inside, 1);
  });

  test('o trecho só conta os eventos dele', () {
    final piece = fakePiece(
      melody: 'c4/4 c4/4 c4/4 c4/4 | g5/4 g5/4 g5/4 g5/4',
      bass: 'c3/1 | c3/1',
    );
    final parts = musicParts(piece);
    const first = MusicSection(0, 0);
    const second = MusicSection(1, 1);
    final handFirst = musicHandsOf(piece, parts, first).right;
    final handSecond = musicHandsOf(piece, parts, second).right;
    expect(handFirst.inside + handFirst.outside, 4);
    expect(handSecond.inside + handSecond.outside, 4);
    expect(handFirst.positions, 1);
    expect(handSecond.positions, 1);
  });

  test('sem ataque: posição do dó central, zeros, nada de nulo', () {
    final hand = musicHandOf(const []);
    expect(hand.main.low, 28);
    expect(hand.inside, 0);
    expect(hand.outside, 0);
    expect(hand.positions, 0);
  });
}
