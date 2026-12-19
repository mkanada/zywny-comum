// LM06, LP23.2 e LP23 (decisão B): as regras de notação do filtro 1, nas
// partituras de teste (lidas pelo Verovio, LM02) e no nome das classes de altura.
// Desde o LP23.2 a fórmula, o fim, a figura curta e a quiáltera não recusam; desde
// a decisão B, a apojatura e o ornamento também não. Sobra a pauta sem nota.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_filter1.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';

import 'music_support.dart';

/// As recusas do filtro 1 para o MEI [name], com a convenção da melodia e do
/// baixo (ou a escolha [choice]).
List<MusicRejection> _filter(
  String name, {
  MusicPartChoice choice = const MusicPartChoice(),
}) {
  final piece = musicOfFixture(name).piece;
  final parts = musicParts(piece, choice: choice);
  return musicFilter1Notation(piece, parts);
}

Iterable<MusicRejection> _rule(
  List<MusicRejection> rejections,
  MusicRule rule,
) => rejections.where((rejection) => rejection.rule == rule);

void main() {
  test('as partituras que o aluno segue passam (sem recusa)', () {
    for (final name in ['ode.t-2', 'menor.t5', 'intro']) {
      expect(_filter(name), isEmpty, reason: name);
    }
  }, skip: musicVerovioSkip);

  test(
    'recusa: 6/8, semicolcheia, acorde e o trinado não recusam (decisão B)',
    () {
      final rejections = _filter('recusa');

      // LP23.2: a fórmula, a figura curta e o fim deixaram de recusar; a
      // melodia é a nota mais alta, então o acorde e as duas vozes também não.
      expect(rejections, isEmpty);
    },
    skip: musicVerovioSkip,
  );

  test('o trinado: a nota que o leva é a dele (a rodada não a cobra)', () {
    final piece = musicOfFixture('recusa').piece;
    expect(piece.ornamented, hasLength(1));
    final note = piece.notes.firstWhere((n) => n.id == piece.ornamented.single);
    expect(note.step, 3, reason: 'o fá5 do compasso 1');
    expect(note.octave, 5);
  }, skip: musicVerovioSkip);

  test('a apojatura não recusa: a nota dela não entra na melodia', () {
    final piece = MusicPiece(
      measures: const [
        MusicMeasure(label: '1', start: 0, length: 4, meter: '4/4'),
        MusicMeasure(label: '2', start: 4, length: 4, meter: '4/4'),
      ],
      notes: const [
        MusicNote(
          id: 'b',
          measure: 0,
          staff: 2,
          layer: 1,
          onset: 0,
          length: 4,
          dur: 2,
          step: 0,
          octave: 3,
        ),
        MusicNote(
          id: 'g',
          measure: 1,
          staff: 1,
          layer: 1,
          onset: 4,
          length: 0,
          dur: 8,
          step: 1,
          octave: 4,
          grace: true,
        ),
        MusicNote(
          id: 'n',
          measure: 1,
          staff: 1,
          layer: 1,
          onset: 4,
          length: 4,
          dur: 4,
          step: 0,
          octave: 4,
        ),
      ],
      keyFifths: 0,
      meters: const ['4/4'],
    );
    final parts = musicParts(piece);
    expect(musicFilter1Notation(piece, parts), isEmpty);
    expect(parts.melody.expand((event) => event.notes).map((n) => n.id), [
      'n',
    ], reason: 'a apojatura não é evento da melodia (LM04)');
  });

  test(
    'recusa.mei com a melodia na layer 1: o acorde sol4 + dó5 não recusa',
    () {
      final rejections = _filter(
        'recusa',
        choice: const MusicPartChoice(melody: MusicLineChoice(1, 1)),
      );
      final voices = _rule(rejections, MusicRule.voices).map((r) => r.detail);
      expect(voices.any((detail) => detail.contains('melodia')), isFalse);
    },
    skip: musicVerovioSkip,
  );

  test('musicPcName: os nomes com ♯ e ♭ como o app mostra', () {
    expect(musicPcName(0), 'dó');
    expect(musicPcName(1), 'dó♯');
    expect(musicPcName(3), 'mi♭');
    expect(musicPcName(10), 'si♭');
    expect(musicPcName(11), 'si');
    expect(musicPcName(13), 'dó♯', reason: 'a classe vem em módulo 12');
  });
}
