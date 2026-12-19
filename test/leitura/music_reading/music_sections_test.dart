// LM08: os trechos (`musicSections`) e o fim de frase (`musicPhraseEndsAt`):
// a partitura de teste, o corte em 20 e 40 compassos, a repetição e a pausa.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_sections.dart';

import 'music_support.dart';

import 'music_fake.dart';

/// Uma peça de [bars] compassos, o baixo com uma semibreve por compasso.
MusicPiece _pieceOf(List<String> bars) => fakePiece(
  melody: bars.join(' | '),
  bass: List.filled(bars.length, 'c3/1').join(' | '),
);

/// Vinte ou quarenta compassos de semínimas; os de [endsLong] acabam numa mínima.
List<String> _plainBars(int count, {Set<int> endsLong = const {}}) => [
  for (var i = 0; i < count; i++)
    endsLong.contains(i) ? 'c4/4 d4/4 e4/2' : 'c4/4 d4/4 e4/4 f4/4',
];

/// A peça com a barra de repetição que fecha o compasso [index].
MusicPiece _withRepeatEnd(MusicPiece piece, int index) => MusicPiece(
  measures: [
    for (var i = 0; i < piece.measures.length; i++)
      MusicMeasure(
        label: piece.measures[i].label,
        start: piece.measures[i].start,
        length: piece.measures[i].length,
        meter: piece.measures[i].meter,
        repeatEnd: i == index,
      ),
  ],
  notes: piece.notes,
  keyFifths: piece.keyFifths,
  meters: piece.meters,
);

List<List<int>> _pairs(List<MusicSection> sections) => [
  for (final section in sections) [section.first, section.last],
];

List<List<int>> _cut(MusicPiece piece) =>
    _pairs(musicSections(piece, musicParts(piece)));

void main() {
  test('ode.t-2.mei é um trecho só, [0, 7]', () {
    final piece = musicOfFixture('ode.t-2').piece;
    expect(piece.measures.length, 8);
    expect(_cut(piece), [
      [0, 7],
    ]);
  }, skip: musicVerovioSkip);

  test('20 compassos: [0, 11] e [12, 19] (o 15 deixaria sobra de 4)', () {
    final piece = _pieceOf(_plainBars(20, endsLong: {7, 11, 15}));
    expect(_cut(piece), [
      [0, 11],
      [12, 19],
    ]);
  });

  test(
    '40 compassos com só o último em mínima: [0, 15], [16, 31], [32, 39]',
    () {
      final piece = _pieceOf(_plainBars(40, endsLong: {39}));
      expect(_cut(piece), [
        [0, 15],
        [16, 31],
        [32, 39],
      ]);
    },
  );

  test('sem fim de frase que deixe sobra boa, corta no maior da faixa', () {
    // Mínimas em 14 e 15: o 15 e o 14 deixariam sobra de 4 e 5 compassos.
    final piece = _pieceOf(_plainBars(20, endsLong: {14, 15}));
    expect(_cut(piece), [
      [0, 15],
      [16, 19],
    ]);
  });

  test('uma barra de repetição que fecha o compasso é fim de frase', () {
    final piece = _withRepeatEnd(_pieceOf(_plainBars(20)), 9);
    expect(_cut(piece), [
      [0, 9],
      [10, 19],
    ]);
  });

  test('a barra de repetição que a seguinte abre também é fim de frase', () {
    final bars = _pieceOf(_plainBars(20));
    final piece = MusicPiece(
      measures: [
        for (var i = 0; i < bars.measures.length; i++)
          MusicMeasure(
            label: bars.measures[i].label,
            start: bars.measures[i].start,
            length: bars.measures[i].length,
            meter: bars.measures[i].meter,
            repeatStart: i == 10,
          ),
      ],
      notes: bars.notes,
      keyFifths: bars.keyFifths,
      meters: bars.meters,
    );
    final parts = musicParts(piece);
    expect(musicPhraseEndsAt(piece, parts, 9), isTrue);
    expect(musicPhraseEndsAt(piece, parts, 8), isFalse);
    expect(_cut(piece), [
      [0, 9],
      [10, 19],
    ]);
  });

  test(
    'um compasso que acaba em pausa é fim de frase; um de semínimas não',
    () {
      final piece = _pieceOf([
        'c4/4 d4/4 e4/4 r/4',
        'c4/4 d4/4 e4/4 f4/4',
        'c4/4 d4/4 e4/4 f4/4',
      ]);
      final parts = musicParts(piece);
      expect(musicPhraseEndsAt(piece, parts, 0), isTrue);
      expect(musicPhraseEndsAt(piece, parts, 1), isFalse);
      expect(musicPhraseEndsAt(piece, parts, 2), isTrue);
    },
  );

  test('a mínima só fecha a frase se acaba no fim do compasso', () {
    // A mínima no tempo 3 acaba no fim; a do tempo 1 não (o tempo 3 é uma
    // semínima).
    final piece = _pieceOf(['c4/4 d4/4 e4/2', 'c4/2 d4/4 e4/4', 'c4/1']);
    final parts = musicParts(piece);
    expect(musicPhraseEndsAt(piece, parts, 0), isTrue);
    expect(musicPhraseEndsAt(piece, parts, 1), isFalse);
    expect(musicPhraseEndsAt(piece, parts, 2), isTrue);
  });

  test('a semibreve que acaba no fim do compasso fecha a frase', () {
    final piece = _pieceOf(['c4/1', 'c4/4 d4/4 e4/4 f4/4']);
    expect(musicPhraseEndsAt(piece, musicParts(piece), 0), isTrue);
  });

  test(
    'os trechos cobrem todos os compassos, sem buraco, e nenhum passa de 16',
    () {
      for (var count = 1; count <= 60; count++) {
        final piece = _pieceOf(
          _plainBars(count, endsLong: {for (var i = 4; i < count; i += 5) i}),
        );
        final sections = musicSections(piece, musicParts(piece));
        expect(sections.first.first, 0, reason: 'n = $count');
        expect(sections.last.last, count - 1, reason: 'n = $count');
        for (var i = 1; i < sections.length; i++) {
          expect(
            sections[i].first,
            sections[i - 1].last + 1,
            reason: 'n = $count',
          );
        }
        for (final section in sections) {
          expect(section.length, lessThanOrEqualTo(16), reason: 'n = $count');
        }
      }
    },
  );

  test('um trecho contém os eventos do seu intervalo de compassos', () {
    final piece = _pieceOf(_plainBars(3));
    const section = MusicSection(1, 1);
    expect(section.length, 1);
    expect(section.contains(piece, 4), isTrue);
    expect(section.contains(piece, 7.5), isTrue);
    expect(section.contains(piece, 8), isFalse);
    expect(section.contains(piece, 3.5), isFalse);
  });

  test('peça sem compasso não tem trecho', () {
    const piece = MusicPiece(measures: [], notes: [], keyFifths: 0, meters: []);
    expect(musicSections(piece, musicParts(piece)), isEmpty);
  });
}
