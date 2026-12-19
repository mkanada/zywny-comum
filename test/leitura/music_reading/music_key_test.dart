// LM05: o tom, o modo e a transposição, nas partituras de teste (lidas pelo
// leitor do LM02 e pela convenção do LM04) e em casos montados à mão.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_key.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';

import 'music_support.dart';

MusicNote _sounding(
  int step, {
  int octave = 4,
  int alter = 0,
  double onset = 0,
  bool tieEnd = false,
}) => MusicNote(
  id: '',
  measure: 0,
  staff: 1,
  layer: 1,
  onset: onset,
  length: 1,
  dur: 4,
  step: step,
  octave: octave,
  alter: alter,
  tieEnd: tieEnd,
);

MusicNote _rest(double onset) => MusicNote(
  id: '',
  measure: 0,
  staff: 1,
  layer: 1,
  onset: onset,
  length: 1,
  dur: 4,
  rest: true,
);

/// Um evento de notas que soam juntas, da mais grave à mais aguda.
MusicEvent _event(double onset, List<MusicNote> notes) =>
    MusicEvent(onset, 1, 0, notes);

MusicParts _parts({
  List<MusicEvent> melody = const [],
  List<MusicEvent> bass = const [],
}) => MusicParts(
  melody: melody,
  bass: bass,
  layersWithNotes: const {},
  melodyFrom: (staff: 1, layer: 1),
  bassFrom: (staff: 2, layer: 1),
);

MusicPiece _piece(int fifths) => MusicPiece(
  measures: const [],
  notes: const [],
  keyFifths: fifths,
  meters: const ['4/4'],
);

/// Uma melodia de uma nota por evento, cada uma dada pelo passo (0 = dó … 6 = si)
/// e pela oitava (dó4 = 4).
MusicParts _melodyOf(List<(int step, int octave)> pitches) => _parts(
  melody: [
    for (var i = 0; i < pitches.length; i++)
      _event(i.toDouble(), [
        _sounding(pitches[i].$1, octave: pitches[i].$2, onset: i.toDouble()),
      ]),
  ],
);

void main() {
  group('a conta do tom (MusicKey)', () {
    test('a tônica maior vem da armadura, com o resto sempre positivo', () {
      expect(MusicKey(2, minor: false).tonicPc, 2); // ré
      expect(MusicKey(-2, minor: false).tonicPc, 10); // si♭
      expect(MusicKey(6, minor: false).tonicPc, 6); // fá♯ (= sol♭)
      expect(MusicKey(-6, minor: false).tonicPc, 6);
    });

    test('a tônica menor fica 9 semitons acima da maior', () {
      expect(MusicKey(0, minor: true).tonicPc, 9); // lá menor
      expect(MusicKey(1, minor: true).tonicPc, 4); // mi menor
    });

    test('a transposição de uma nota só: o que o Verovio lê', () {
      expect(const MusicTransposition(-2).verovio, '-2');
      expect(const MusicTransposition(5).verovio, '5');
      expect(const MusicTransposition(0).verovio, '0');
    });
  });

  group('as partituras de teste', () {
    const cases = [
      (name: 'ode', fifths: 2, minor: false, tonicPc: 2, semitones: -2),
      (name: 'intro', fifths: 1, minor: false, tonicPc: 7, semitones: -7),
      (name: 'menor', fifths: 1, minor: true, tonicPc: 4, semitones: 5),
      (name: 'ode.t-2', fifths: 0, minor: false, tonicPc: 0, semitones: 0),
      (name: 'menor.t5', fifths: 0, minor: true, tonicPc: 9, semitones: 0),
    ];
    for (final c in cases) {
      test('${c.name}: tom e transposição para o tom de dó ou lá', () {
        final piece = musicOfFixture(c.name).piece;
        final parts = musicParts(piece);
        final key = musicKeyOf(piece, parts);
        expect(key.fifths, c.fifths, reason: 'armadura');
        expect(key.minor, c.minor, reason: 'modo');
        expect(key.tonicPc, c.tonicPc, reason: 'tônica');
        expect(
          musicTranspositionOf(key, parts).semitones,
          c.semitones,
          reason: 'semitons',
        );
      }, skip: musicVerovioSkip);
    }

    test(
      'menor.t5: o sol♯4 (ré♯4 transposto) entra com a alteração escrita',
      () {
        final piece = musicOfFixture('menor.t5').piece;
        // O Verovio dá o sol♯4 com a alteração 1 (o acidente escrito).
        expect(
          piece.notes.any(
            (note) => note.step == 4 && note.octave == 4 && note.alter == 1,
          ),
          isTrue,
        );
      },
      skip: musicVerovioSkip,
    );
  });

  group('o modo, pelo fim da música', () {
    test('o último grave com ataque decide: tônica menor dá menor', () {
      // Armadura vazia: dó maior ou lá menor. Baixo termina em lá.
      final parts = _parts(
        melody: [
          _event(0, [_sounding(0)]),
        ],
        bass: [
          _event(0, [_sounding(0, octave: 3)]),
          _event(1, [_sounding(5, octave: 2)]),
        ],
      );
      final key = musicKeyOf(_piece(0), parts);
      expect(key.minor, isTrue);
    }, skip: musicVerovioSkip);

    test('o grave de um acorde conta, não a nota mais aguda', () {
      // O baixo termina num acorde lá2 + dó4: o grave (lá) manda, é menor.
      final parts = _parts(
        bass: [
          _event(0, [_sounding(5, octave: 2), _sounding(0, octave: 4)]),
        ],
      );
      expect(musicKeyOf(_piece(0), parts).minor, isTrue);
    }, skip: musicVerovioSkip);

    test('se o baixo não é tônica, decide a melodia (a mais aguda)', () {
      // Baixo termina em fá (não é dó nem lá); a melodia termina em lá.
      final parts = _parts(
        melody: [
          _event(0, [_sounding(5, octave: 5)]),
        ],
        bass: [
          _event(0, [_sounding(3, octave: 2)]),
        ],
      );
      expect(musicKeyOf(_piece(0), parts).minor, isTrue);
    }, skip: musicVerovioSkip);

    test('nada decide (nenhuma tônica): maior', () {
      final parts = _parts(
        melody: [
          _event(0, [_sounding(1, octave: 5)]),
        ], // ré
        bass: [
          _event(0, [_sounding(3, octave: 2)]),
        ], // fá
      );
      final key = musicKeyOf(_piece(0), parts);
      expect(key.minor, isFalse);
    }, skip: musicVerovioSkip);

    test('sem nenhum ataque no baixo, a melodia decide', () {
      final parts = _parts(
        melody: [
          _event(0, [_sounding(5, octave: 5)]),
        ], // lá
        bass: [
          _event(0, [_rest(0)]),
        ],
      );
      expect(musicKeyOf(_piece(0), parts).minor, isTrue);
    }, skip: musicVerovioSkip);

    test('a pausa no fim não decide: vale o último evento com ataque', () {
      final parts = _parts(
        bass: [
          _event(0, [_sounding(0, octave: 3)]), // dó: tônica maior
          _event(1, [_rest(1)]),
        ],
      );
      expect(musicKeyOf(_piece(0), parts).minor, isFalse);
    }, skip: musicVerovioSkip);

    test('a nota de continuação de ligadura não é ataque', () {
      // O último evento é só a continuação (tieEnd) de um lá: não decide.
      final parts = _parts(
        bass: [
          _event(0, [_sounding(0, octave: 3)]), // dó
          _event(1, [_sounding(5, octave: 2, tieEnd: true)]),
        ],
      );
      expect(musicKeyOf(_piece(0), parts).minor, isFalse);
    }, skip: musicVerovioSkip);
  });

  group('a transposição (a conta)', () {
    test('fá♯ maior (armadura 6): s = −6 (uma nota só, dó♯5: a oitava fica no centro)', () {
      final key = MusicKey(6, minor: false);
      // Uma nota dó♯5 (MIDI 73): −6 leva a 67 (sol4) exatos; +6 fica longe.
      final parts = _parts(
        melody: [
          _event(0, [_sounding(0, octave: 5, alter: 1)]),
        ],
      );
      expect(musicTranspositionOf(key, parts).semitones, -6);
    });

    test('si♭ maior (armadura −2): s = +2 com a melodia em fá4', () {
      final key = MusicKey(-2, minor: false);
      final parts = _melodyOf([(3, 4)]); // fá4 (MIDI 65): +2 leva a 67
      expect(musicTranspositionOf(key, parts).semitones, 2);
    });

    test('sem nenhum ataque na melodia, a transposição é só o s', () {
      final key = MusicKey(2, minor: false); // ré maior: s = −2
      expect(musicTranspositionOf(key, _parts()).semitones, -2);
    });

    test('a mediana de número par é a média das duas do meio', () {
      // Duas notas: sol4 (67) e sol5 (79); mediana 73. Tom de dó: s = 0.
      // Candidatos 0 (|73−67| = 6), −12 (|61−67| = 6, empate: vence o menor
      // |candidato|, o 0) e +12 (|85−67| = 18).
      final parts = _parts(
        melody: [
          _event(0, [_sounding(4, octave: 4)]),
          _event(1, [_sounding(4, octave: 5)]),
        ],
      );
      expect(
        musicTranspositionOf(MusicKey(0, minor: false), parts).semitones,
        0,
      );
    });
  });
}
