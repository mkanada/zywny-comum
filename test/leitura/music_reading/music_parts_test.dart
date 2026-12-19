// LM04: a melodia e o baixo, nas partituras de teste (lidas pelo leitor do LM02)
// e em casos montados à mão, que o MEI de teste não cobre.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';

import 'music_support.dart';

MusicPiece _load(String name) => musicOfFixture(name).piece;

MusicNote _note(
  String id, {
  required int staff,
  int layer = 1,
  required double onset,
  double length = 1,
  int step = 0,
  int octave = 4,
  bool rest = false,
  bool tieEnd = false,
  bool grace = false,
}) => MusicNote(
  id: id,
  measure: 0,
  staff: staff,
  layer: layer,
  onset: onset,
  length: length,
  dur: 4,
  rest: rest,
  step: rest ? null : step,
  octave: rest ? null : octave,
  tieEnd: tieEnd,
  grace: grace,
);

MusicPiece _piece(List<MusicNote> notes) => MusicPiece(
  measures: const [],
  notes: notes,
  keyFifths: 0,
  meters: const ['4/4'],
);

void main() {
  group('ode (ré maior, 8 compassos)', () {
    late MusicParts parts;
    setUpAll(() => parts = musicParts(_load('ode')));

    test('a melodia tem 30 eventos de uma nota, de fá♯4 até ré4', () {
      expect(parts.melody, hasLength(30));
      expect(parts.melody.every((event) => event.notes.length == 1), isTrue);
      expect(parts.melody.first.top!.midi, 66); // fá♯4
      expect(parts.melody.last.top!.midi, 62); // ré4
    });

    test('o baixo tem 16 eventos de 1 nota, a mais grave (a quinta fica com o app)', () {
      expect(parts.bass, hasLength(16));
      expect(parts.bass.every((event) => event.notes.length == 1), isTrue);
      expect(parts.bass.first.bottom!.midi, 50); // ré3
      expect(parts.bass[2].bottom!.midi, 45); // lá2
    });

    test('uma layer com ataque em cada pauta', () {
      expect(parts.layersWithNotes, {1: 1, 2: 1});
      expect(parts.melodyFrom, (staff: 1, layer: 1));
      expect(parts.bassFrom, (staff: 2, layer: 5)); // o n da voz no MEI
    });
  }, skip: musicVerovioSkip);

  group('menor (lá menor, com anacruse)', () {
    late MusicParts parts;
    setUpAll(() => parts = musicParts(_load('menor')));

    test('o baixo começa com uma pausa', () {
      expect(parts.bass.first.rest, isTrue);
      expect(parts.bass.first.notes, isEmpty);
    });

    test('a melodia começa na anacruse, si4 no tempo 0', () {
      expect(parts.melody.first.onset, 0);
      expect(parts.melody.first.top!.midi, 71); // si4
    });
  }, skip: musicVerovioSkip);

  group('recusa (duas vozes na pauta 1, acorde)', () {
    late MusicPiece piece;
    setUpAll(() => piece = _load('recusa'));

    test('a pauta 1 tem duas layers com ataque', () {
      expect(musicParts(piece).layersWithNotes[1], 2);
    });

    test('a melodia pela convenção é a layer de cima (começa no dó5)', () {
      final parts = musicParts(piece);
      expect(parts.melodyFrom, (staff: 1, layer: 1));
      expect(parts.melody.first.top!.midi, 72); // dó5
    });

    test('escolhida a outra layer, a melodia começa no lá4', () {
      final parts = musicParts(
        piece,
        choice: const MusicPartChoice(melody: MusicLineChoice(1, 2)),
      );
      expect(parts.melodyFrom, (staff: 1, layer: 2));
      expect(parts.melody.first.top!.midi, 69); // lá4
    });

    test('o acorde sol4+dó5 vira um evento só, com a nota mais alta (dó5)', () {
      final event = musicParts(piece).melody
          .firstWhere((event) => event.onset == 1.5);
      expect(event.notes, hasLength(1));
      expect(event.top!.midi, 72); // dó5
    });
  }, skip: musicVerovioSkip);

  group('casos montados à mão', () {
    test(
      'a layer de maior média de grau é a melodia, mesmo com número maior',
      () {
        final piece = _piece([
          _note('a', staff: 1, layer: 1, onset: 0, step: 0, octave: 3),
          _note('b', staff: 1, layer: 2, onset: 0, step: 0, octave: 5),
          _note('c', staff: 1, layer: 1, onset: 1, step: 1, octave: 3),
          _note('d', staff: 1, layer: 2, onset: 1, step: 1, octave: 5),
        ]);
        final parts = musicParts(piece);
        expect(parts.melodyFrom, (staff: 1, layer: 2));
      },
    );

    test('empate na média fica com a layer de número menor', () {
      final piece = _piece([
        _note('a', staff: 1, layer: 1, onset: 0, step: 0),
        _note('b', staff: 1, layer: 2, onset: 0, step: 0),
      ]);
      expect(musicParts(piece).melodyFrom, (staff: 1, layer: 1));
    });

    test('duas vozes na pauta de sol: a melodia é a nota mais alta de cada momento', () {
      final piece = _piece([
        _note('s1', staff: 1, layer: 1, onset: 0, step: 4, octave: 4),
        _note('a1', staff: 1, layer: 2, onset: 0, step: 2, octave: 4),
        _note('s2', staff: 1, layer: 1, onset: 1, step: 5, octave: 4),
        _note('a2', staff: 1, layer: 2, onset: 1, step: 6, octave: 4),
      ]);
      final melody = musicParts(piece).melody;
      expect(melody.map((e) => e.top!.id), ['s1', 'a2']);
      expect(melody.every((e) => e.notes.length == 1), isTrue);
    });

    test(
      'nota nova mais grave sob uma mais aguda que ainda soa não é melodia',
      () {
        final piece = _piece([
          _note(
            's',
            staff: 1,
            layer: 1,
            onset: 0,
            length: 2,
            step: 4,
            octave: 5,
          ),
          _note('a1', staff: 1, layer: 2, onset: 0, step: 2, octave: 4),
          _note('a2', staff: 1, layer: 2, onset: 1, step: 3, octave: 4),
          _note('r', staff: 1, layer: 2, onset: 2, length: 2, rest: true),
          _note(
            's2',
            staff: 1,
            layer: 1,
            onset: 2,
            length: 2,
            step: 5,
            octave: 5,
          ),
        ]);
        final melody = musicParts(piece).melody;
        expect(melody.map((e) => e.top!.id), ['s', 's2']);
        expect(melody.first.length, 2);
      },
    );

    test('pauta de fá: o baixo é a nota mais baixa de cada momento', () {
      final piece = _piece([
        _note(
          't1',
          staff: 2,
          layer: 1,
          onset: 0,
          length: 2,
          step: 4,
          octave: 3,
        ),
        _note(
          'b1',
          staff: 2,
          layer: 2,
          onset: 0,
          length: 2,
          step: 0,
          octave: 2,
        ),
        _note('t2', staff: 2, layer: 1, onset: 1, step: 5, octave: 3),
        _note('t3', staff: 2, layer: 1, onset: 2, step: 5, octave: 3),
        _note('b3', staff: 2, layer: 2, onset: 2, step: 3, octave: 2),
      ]);
      final bass = musicParts(piece).bass;
      // t2 é mais agudo que o b1 que ainda soa: não é baixo
      expect(bass.map((e) => e.bottom!.id), ['b1', 'b3']);
      expect(bass.every((e) => e.notes.length == 1), isTrue);
    });

    test('nota nova mais aguda que a segurada entra na melodia', () {
      final piece = _piece([
        _note('s', staff: 1, layer: 1, onset: 0, length: 2, step: 0, octave: 4),
        _note('a', staff: 1, layer: 2, onset: 1, step: 4, octave: 4),
      ]);
      expect(musicParts(piece).melody.map((e) => e.top!.id), ['s', 'a']);
    });

    test('a apojatura não entra nos eventos', () {
      final piece = _piece([
        _note('g', staff: 1, onset: 0, grace: true, step: 1),
        _note('n', staff: 1, onset: 0, step: 0),
      ]);
      final event = musicParts(piece).melody.single;
      expect(event.notes.map((note) => note.id), ['n']);
    });

    test('a pausa é um evento sem notas, com a figura dela', () {
      final piece = _piece([
        _note('r', staff: 1, onset: 0, length: 4, rest: true),
        _note('n', staff: 1, onset: 4, step: 0),
      ]);
      final parts = musicParts(piece);
      expect(parts.melody.first.rest, isTrue);
      expect(parts.melody.first.length, 4);
      expect(parts.melody.last.attack, isTrue);
    });

    test('a continuação de ligadura entra no evento, mas sem ataque', () {
      final piece = _piece([
        _note('n', staff: 1, onset: 0, length: 2, step: 0),
        _note('t', staff: 1, onset: 2, length: 1, tieEnd: true, step: 0),
      ]);
      final parts = musicParts(piece);
      expect(parts.melody, hasLength(2));
      expect(parts.melody.last.attack, isFalse);
      expect(parts.melody.last.notes, hasLength(1));
    });

    test('pauta pedida sem nenhuma nota dá linha vazia', () {
      final piece = _piece([_note('n', staff: 1, onset: 0, step: 0)]);
      final parts = musicParts(
        piece,
        choice: const MusicPartChoice(bass: MusicLineChoice(3)),
      );
      expect(parts.bass, isEmpty);
      expect(parts.bassFrom, (staff: 3, layer: 1));
    });
  });
}
