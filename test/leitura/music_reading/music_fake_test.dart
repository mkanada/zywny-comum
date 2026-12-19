// LM08: o construtor de peças de teste (`fakePiece`, `fakeTimes`) sai como
// escrito: compassos, pontuada, ligadura, acorde, pausa e acidentes.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';

import 'music_fake.dart';

MusicNote _byId(MusicPiece piece, String id) =>
    piece.notes.firstWhere((note) => note.id == id);

void main() {
  test('dois compassos, a pontuada, a ligadura e o acorde saem como escritos', () {
    final piece = fakePiece(
      melody: 'c4/4 d4/4 e4/4 f4/4 | e4/4. d4/8 c4/2~ | c4/2 r/2',
      bass: 'c3+g3/2 c3+g3/2 | c3/1 | c3+g3/2 c3+g3/2',
    );

    expect(piece.measures.map((m) => m.label), ['1', '2', '3']);
    expect(piece.measures.map((m) => m.start), [0, 4, 8]);
    expect(piece.measures.every((m) => m.length == 4), isTrue);
    expect(piece.measures.every((m) => m.meter == '4/4'), isTrue);
    expect(piece.meters, ['4/4']);

    // A pontuada: a semínima com ponto vale 1,5 e a colcheia que vem depois
    // começa em 5.
    final dotted = _byId(piece, 'm4');
    expect(dotted.dur, 4);
    expect(dotted.dots, 1);
    expect(dotted.length, 1.5);
    expect(dotted.onset, 4);
    expect(_byId(piece, 'm5').onset, 5.5);
    expect(_byId(piece, 'm5').length, 0.5);

    // A ligadura: a mínima de dó4 abre, e a de dó4 do compasso seguinte fecha.
    expect(_byId(piece, 'm6').tieStart, isTrue);
    expect(_byId(piece, 'm6').attack, isTrue);
    expect(_byId(piece, 'm7').tieEnd, isTrue);
    expect(_byId(piece, 'm7').attack, isFalse);
    expect(_byId(piece, 'm7').onset, 8);

    // A pausa de meio compasso não tem altura.
    final rest = _byId(piece, 'm8');
    expect(rest.rest, isTrue);
    expect(rest.step, isNull);
    expect(rest.onset, 10);

    // O acorde: as duas notas no mesmo onset.
    final root = _byId(piece, 'b0');
    final fifth = _byId(piece, 'b1');
    expect(root.onset, fifth.onset);
    expect(root.step, 0);
    expect(root.octave, 3);
    expect(fifth.step, 4);
  });

  test('o acidente escrito vale e marca; a armadura dá o resto', () {
    final sharp = fakePiece(melody: 'f#4/4 bb3/4 r/2', bass: 'c3/1');
    expect(_byId(sharp, 'm0').alter, 1);
    expect(_byId(sharp, 'm1').alter, -1);
    expect(_byId(sharp, 'm1').octave, 3);

    final inKey = fakePiece(
      melody: 'f4/4 c4/4 r/2',
      bass: 'c3/1',
      keyFifths: 1,
    );
    expect(_byId(inKey, 'm0').alter, 1);
    expect(_byId(inKey, 'm1').alter, 0);
  });

  test('o timemap montado tem os tempos', () {
    final piece = fakePiece(
      melody: 'e4/4 e4/4 e4/4 e4/4 | e4/2 r/2',
      bass: 'c3/1 | c3/1',
      bpm: 120,
    );
    final times = fakeTimes(piece, bpm: 120);

    // A semínima a 120 dura 500 ms: a de onset 2 começa em 1000 ms.
    expect(times.startMs['m2'], 1000);
    expect(times.endMs['m4'], 3000);
    expect(times.tempoBpm, 120);
    // A pausa não está no timemap.
    expect(times.startMs.containsKey('m6'), isFalse);
  });

  test('a melodia e o baixo com compassos diferentes são recusados', () {
    expect(
      () => fakePiece(melody: 'c4/4 d4/4 e4/4 f4/4', bass: 'c3/2'),
      throwsArgumentError,
    );
    expect(
      () => fakePiece(
        melody: 'c4/4 d4/4 e4/4 f4/4 | c4/4 d4/4 e4/4 f4/4',
        bass: 'c3/1',
      ),
      throwsArgumentError,
    );
  });
}
