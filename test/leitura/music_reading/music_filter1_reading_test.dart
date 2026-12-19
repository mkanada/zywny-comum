// LM07 e LP23.2: a medida da leitura (velocidade, acidentes, extensão) e o filtro
// 1 inteiro, nas partituras de teste (a música e o tempo vêm do Verovio) e em peças
// montadas à mão. Desde o LP23.2 o filtro 1 recusa só o corte (duas ou mais raras,
// `reach`): velocidade, extensão e acidentes são raras, não recusas.

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_demands.dart';
import 'package:zywny_comum/leitura/music_reading/music_filter1.dart';
import 'package:zywny_comum/leitura/music_reading/music_key.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_timemap.dart';

import 'music_support.dart';

/// A música inteira: a peça, as partes pela convenção, o tom e o tempo.
({MusicPiece piece, MusicParts parts, MusicKey key, MusicTimes times}) _load(
  String name, {
  MusicTimes Function(MusicTimes)? retime,
}) {
  final read = musicOfFixture(name);
  final piece = read.piece;
  final parts = musicParts(piece);
  return (
    piece: piece,
    parts: parts,
    key: musicKeyOf(piece, parts),
    times: retime == null ? read.times : retime(read.times),
  );
}

/// Uma nota da melodia (pauta de sol, voz 1), de passo e oitava dados.
MusicNote _note({
  required int step,
  required int octave,
  required double onset,
  int measure = 0,
  int alter = 0,
}) => MusicNote(
  id: 'n$onset-$octave-$step-$alter',
  measure: measure,
  staff: 1,
  layer: 1,
  onset: onset,
  length: 1,
  dur: 4,
  step: step,
  octave: octave,
  alter: alter,
);

/// Peça de 4/4 com as notas dadas (cada uma de semínima, no compasso dado) e um
/// baixo (sem ele, o filtro 1 recusa por "sem baixo").
MusicPiece _pieceOf(List<MusicNote> notes, {int keyFifths = 0}) => MusicPiece(
  measures: const [
    MusicMeasure(label: '1', start: 0, length: 4, meter: '4/4'),
    MusicMeasure(label: '2', start: 4, length: 4, meter: '4/4'),
  ],
  notes: [
    ...notes,
    const MusicNote(
      id: 'baixo',
      measure: 0,
      staff: 2,
      layer: 1,
      onset: 0,
      length: 4,
      dur: 4,
      step: 0,
      octave: 2,
    ),
  ],
  keyFifths: keyFifths,
  meters: const ['4/4'],
  tempoBpm: 60,
);

void main() {
  test('musicLedgerLines: as linhas suplementares das duas pautas', () {
    expect(musicLedgerLines(28, 1), 1, reason: 'dó4 na pauta de sol');
    expect(musicLedgerLines(26, 1), 2, reason: 'lá3 na pauta de sol');
    expect(musicLedgerLines(32, 1), 0, reason: 'sol4, dentro da pauta');
    expect(musicLedgerLines(40, 1), 1, reason: 'lá5');
    expect(musicLedgerLines(42, 1), 2, reason: 'dó6');
    expect(musicLedgerLines(16, 2), 1, reason: 'mi2 na pauta de fá');
    expect(musicLedgerLines(28, 2), 1, reason: 'dó4 na pauta de fá');
  });

  test('ode.t-2: 1,67 notas por segundo, sem acidente, extensão 5', () {
    final song = _load('ode.t-2');
    final speed = musicMelodySpeed(song.piece, song.parts, song.times);
    expect(speed.perSecond, closeTo(1.67, 0.01));
    expect(speed.measure, 0);
    expect(musicAccidentalCount(song.parts, song.key), 0);
    expect(musicMelodyRange(song.parts), 5, reason: 'dó4 a sol4');
    expect(musicMaxLedgerLines(song.parts), 1);
    expect(musicFilter1(song.piece, song.parts, song.key, song.times), isEmpty);
  }, skip: musicVerovioSkip);

  test('ode corrida (tstamp / 2): recusa de velocidade', () {
    // Os ids mudam a cada carga do Verovio: o tempo corrido sai do da própria
    // carga da música.
    final song = _load(
      'ode.t-2',
      retime: (normal) => MusicTimes(
        startMs: {for (final e in normal.startMs.entries) e.key: e.value / 2},
        endMs: {for (final e in normal.endMs.entries) e.key: e.value / 2},
        tempoBpm: normal.tempoBpm,
      ),
    );

    final speed = musicMelodySpeed(song.piece, song.parts, song.times);
    expect(speed.perSecond, closeTo(3.33, 0.01));

    // Velocidade acima de 3 notas/s é uma rara só: não recusa (LP23.2).
    final rares = musicRaresOf(song.piece, song.parts, song.key, song.times);
    final speedDetails = rares
        .where((rare) => rare.rare == MusicRare.speed)
        .map((rare) => rare.detail);
    expect(speedDetails, hasLength(1));
    expect(speedDetails.single, startsWith('3,33 notas por segundo'));
    expect(musicFilter1(song.piece, song.parts, song.key, song.times), isEmpty);
  }, skip: musicVerovioSkip);

  test('intro.mei (sol maior, sem transpor): um acidente, o dó♯', () {
    final song = _load('intro');
    expect(song.key.fifths, 1);
    expect(musicAccidentalCount(song.parts, song.key), 1);
  }, skip: musicVerovioSkip);

  test('menor.t5: o sol♯ (sensível) não conta; sem recusa', () {
    final song = _load('menor.t5');
    expect(musicAccidentalCount(song.parts, song.key), 0);
    expect(musicFilter1(song.piece, song.parts, song.key, song.times), isEmpty);
  }, skip: musicVerovioSkip);

  test('recusa.mei: o trinado e a fórmula não recusam (decisão B)', () {
    final song = _load('recusa');
    final rejections = musicFilter1(
      song.piece,
      song.parts,
      song.key,
      song.times,
    );
    expect(rejections, isEmpty);
  }, skip: musicVerovioSkip);

  test('corte.mei: a fórmula 5/8 e a modulação são as duas raras', () {
    final song = _load('corte');
    final rejections = musicFilter1(
      song.piece,
      song.parts,
      song.key,
      song.times,
    );
    expect(rejections.map((r) => r.rule), [MusicRule.reach]);
    expect(rejections.single.detail, contains('compasso 5/8'));
    expect(rejections.single.detail, contains('muda de armadura'));
  }, skip: musicVerovioSkip);

  group('peças montadas à mão', () {
    test('acidente: fá natural em sol maior conta; fá♯ da armadura não', () {
      final piece = _pieceOf([
        _note(step: 3, octave: 4, onset: 0), // fá natural: acidente
        _note(step: 3, octave: 4, onset: 1, alter: 1), // fá♯: da armadura
      ], keyFifths: 1);
      final parts = musicParts(piece);
      expect(musicAccidentalCount(parts, MusicKey(1, minor: false)), 1);
    });

    test('menor: fá♯ e sol♯ (sexto e sétimo elevados) não contam', () {
      final piece = _pieceOf([
        _note(step: 3, octave: 4, onset: 0, alter: 1), // fá♯
        _note(step: 4, octave: 4, onset: 1, alter: 1), // sol♯
        _note(step: 0, octave: 4, onset: 2, alter: 1), // dó♯: conta
      ]);
      final parts = musicParts(piece);
      expect(musicAccidentalCount(parts, MusicKey(0, minor: true)), 1);
    });

    test(
      'extensão: dó4 a dó6 são 15 graus (2 linhas); o mi6 pede 3 linhas',
      () {
        final low = musicParts(
          _pieceOf([
            _note(step: 0, octave: 4, onset: 0),
            _note(step: 0, octave: 6, onset: 1),
          ]),
        );
        expect(musicMelodyRange(low), 15);
        expect(musicMaxLedgerLines(low), 2);

        final high = musicParts(
          _pieceOf([
            _note(step: 0, octave: 5, onset: 0),
            _note(step: 2, octave: 6, onset: 1, measure: 1), // mi6
          ]),
        );
        expect(musicMaxLedgerLines(high), 3);
      },
    );

    test('extensão de 17 graus é uma rara: sozinha não recusa (LP23.2)', () {
      final piece = _pieceOf([
        _note(step: 0, octave: 4, onset: 0),
        _note(step: 0, octave: 6, onset: 1),
        _note(step: 2, octave: 6, onset: 4, measure: 1), // mi6: 3 linhas
      ]);
      final parts = musicParts(piece);
      final key = MusicKey(0, minor: false);
      final times = MusicTimes(
        startMs: const {},
        endMs: const {},
        tempoBpm: 60,
      );
      final rares = musicRaresOf(piece, parts, key, times);
      expect(rares.map((r) => r.rare), [MusicRare.range]);
      expect(rares.single.detail, 'extensão de 17 graus');
      expect(musicFilter1(piece, parts, key, times), isEmpty);
      expect(musicMaxLedgerLines(parts), 3, reason: 'as linhas não recusam');
    });

    test(
      'o corte: uma quiáltera passa; a quiáltera com troca de armadura, não',
      () {
        final times = MusicTimes(
          startMs: const {},
          endMs: const {},
          tempoBpm: 60,
        );
        final key = MusicKey(0, minor: false);
        MusicPiece withTuplet({int keyChanges = 0}) => MusicPiece(
          measures: const [
            MusicMeasure(label: '1', start: 0, length: 4, meter: '4/4'),
            MusicMeasure(label: '2', start: 4, length: 4, meter: '4/4'),
          ],
          notes: const [
            MusicNote(
              id: 'baixo',
              measure: 0,
              staff: 2,
              layer: 1,
              onset: 0,
              length: 4,
              dur: 4,
              step: 0,
              octave: 2,
            ),
            MusicNote(
              id: 'q',
              measure: 0,
              staff: 1,
              layer: 1,
              onset: 0,
              length: 1,
              dur: 8,
              step: 0,
              octave: 4,
              tuplet: true,
            ),
            MusicNote(
              id: 'm',
              measure: 1,
              staff: 1,
              layer: 1,
              onset: 4,
              length: 4,
              dur: 4,
              step: 2,
              octave: 4,
            ),
          ],
          keyFifths: 0,
          keyChanges: keyChanges,
          meters: const ['4/4'],
        );

        final one = withTuplet();
        final onePart = musicParts(one);
        expect(musicFilter1(one, onePart, key, times), isEmpty);

        final two = withTuplet(keyChanges: 1);
        final twoParts = musicParts(two);
        final rejections = musicFilter1(two, twoParts, key, times);
        expect(rejections.map((r) => r.rule), [MusicRule.reach]);
        expect(
          rejections.single.detail,
          'quiáltera (compasso 1) e muda de armadura',
        );
      },
    );
  });
}
