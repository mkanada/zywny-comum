// LM12: o veredito do filtro 3 (`musicFilter3`) e o medidor (`musicMeasure`):
// as partituras de teste (ode.t-2, menor.t5 e recusa, lidas pelo Verovio) e
// peças de `fakePiece` para a
// espera e a fração. O aluno de cada peça é o do LM11 (`musicStudentRuns`).
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_filter3.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_meter.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_runs.dart';
import 'package:zywny_comum/leitura/music_reading/music_sections.dart';
import 'package:zywny_comum/leitura/music_reading/music_timemap.dart';

import 'music_support.dart';

import 'music_fake.dart';

MusicPiece _piece(String name) => musicOfFixture(name).piece;

MusicTimes _times(String name) => musicOfFixture(name).times;

/// As faltas de um veredito, como conjunto (a ordem não importa aqui).
Set<MusicLack> _lacks(MusicFilter3 verdict) => {
  for (final shortfall in verdict.shortfalls) shortfall.lack,
};

/// O veredito de um trecho num nível (a peça é a do trecho inteiro, uma seção).
MusicFilter3 _levelOf(MusicMeasurement measure, int level, {int section = 0}) =>
    measure.sections[section].byLevel[level]!;

/// O veredito do filtro 3 do trecho inteiro de [piece], com os trechos dados.
MusicFilter3 _verdictWith(MusicPiece piece, List<MusicRun> runs) {
  final parts = musicParts(piece);
  final whole = MusicSection(0, piece.measures.length - 1);
  return musicFilter3(piece, parts, whole, runs);
}

void main() {
  test('ode.t-2: passa no filtro 1, é um trecho e serve já no M1', () {
    final measure = musicMeasure(_piece('ode.t-2'), _times('ode.t-2'));
    expect(measure.passesFilter1, isTrue);
    expect(measure.sections, hasLength(1));
    expect(measure.firstLevel, 1);
    expect(measure.wholeLevel, 1);
  }, skip: musicVerovioSkip);

  test(
    'ode.t-2: o M1 e o M2 não pedem o fim (a nota final longa é do app)',
    () {
      final measure = musicMeasure(_piece('ode.t-2'), _times('ode.t-2'));
      expect(_lacks(_levelOf(measure, 1)), isNot(contains(MusicLack.ending)));
      expect(_lacks(_levelOf(measure, 2)), isNot(contains(MusicLack.ending)));
    },
    skip: musicVerovioSkip,
  );

  test(
    'ode.t-2: no M5 o aluno toca 100% da melodia, em um trecho que serve',
    () {
      final measure = musicMeasure(_piece('ode.t-2'), _times('ode.t-2'));
      final m5 = _levelOf(measure, 5);
      expect(m5.passed, isTrue);
      expect(m5.share, 1.0);
      expect(m5.runs.where((run) => run.hand == 1), hasLength(1));
      expect(m5.runs.any((run) => run.finalTonic), isTrue);
    },
    skip: musicVerovioSkip,
  );

  test('menor.t5: serve a partir do M1 (só a direita, em semínimas)', () {
    final piece = _piece('menor.t5');
    final measure = musicMeasure(piece, _times('menor.t5'));
    expect(measure.passesFilter1, isTrue);
    expect(measure.firstLevel, 1);
    expect(_levelOf(measure, 1).passed, isTrue);
    expect(
      _levelOf(measure, 1).runs.every((run) => run.hand == 1),
      isTrue,
      reason: 'no M1 a esquerda é toda do app',
    );
    expect(_levelOf(measure, 2).passed, isTrue);
  }, skip: musicVerovioSkip);

  test('menor.t5: no M5 a tônica do baixo é do aluno, '
      'e a anacruse não é', () {
    final piece = _piece('menor.t5');
    final measure = musicMeasure(piece, _times('menor.t5'));
    final m2 = _levelOf(measure, 5);
    final anacrusis = piece.notes.where(
      (note) => note.measure == 0 && note.staff == 1 && note.attack,
    );
    expect(anacrusis, isNotEmpty, reason: 'o menor.t5 tem anacruse na melodia');
    for (final note in anacrusis) {
      expect(m2.studentIds, isNot(contains(note.id)));
    }
    expect(m2.runs.where((run) => run.finalTonic), hasLength(1));
  }, skip: musicVerovioSkip);

  test('corte: duas raras, e passa no filtro 1, com todo trecho no livre', () {
    final measure = musicMeasure(_piece('corte'), _times('corte'));
    expect(measure.passesFilter1, isTrue);
    expect(measure.sections, isNotEmpty);
    for (final section in measure.sections) {
      expect(section.byLevel[kMusicFreeLevel]!.passed, isTrue);
    }
  }, skip: musicVerovioSkip);

  test('espera: no M3 o aluno fica 5 compassos sem tocar (do 2.º ao 6.º)', () {
    final piece = fakePiece(
      melody:
          'c4/4 d4/4 e4/4 f4/4 | r/1 | r/1 | r/1 | r/1 | r/1 | '
          'e4/4 d4/4 c4/2',
      bass: 'r/1 | r/1 | r/1 | r/1 | r/1 | r/1 | r/2 c3/2',
    );
    final measure = musicMeasure(piece, fakeTimes(piece));
    final m2 = _levelOf(measure, 3);
    expect(_lacks(m2), {MusicLack.wait});
    expect(m2.maxWait, 5.0);
    expect(
      m2.shortfalls.single.detail,
      '5 compassos sem tocar (compassos 2–6)',
    );
    // No nível livre (o da trilha) a espera não tira o trecho.
    expect(_levelOf(measure, kMusicFreeLevel).passed, isTrue);
  });

  test(
    'fração: num trecho de 12 compassos sem o aluno, falta a fração; o trecho '
    'final, que é dele, não falta',
    () {
      final piece = fakePiece(
        melody:
            '${List.filled(12, 'r/1').join(' | ')} | '
            '${List.filled(7, 'c4/4 d4/4 e4/4 d4/4').join(' | ')} | c4/1',
        bass: '${List.filled(19, 'r/1').join(' | ')} | c3/1',
      );
      final measure = musicMeasure(piece, fakeTimes(piece));
      expect(measure.sections, hasLength(2));
      final first = _levelOf(measure, 3, section: 0);
      expect(first.share, 0);
      expect(_lacks(first), contains(MusicLack.share));
      final last = _levelOf(measure, 3, section: 1);
      expect(_lacks(last), isNot(contains(MusicLack.share)));
      expect(last.share, 1.0);
    },
  );

  test(
    'um trecho só do aluno que cobre metade da melodia vale (sem a regra dos '
    'dois trechos)',
    () {
      final piece = fakePiece(
        melody:
            'c4/4 d4/4 e4/4 d4/4 | c4/4 d4/4 e4/4 d4/4 | '
            'c4/4 d4/4 e4/4 d4/4 | c4/1',
        bass: 'r/1 | r/1 | r/1 | c3/1',
      );
      // Um trecho só, com todos os ataques da melodia (a tônica é do baixo).
      final notes = piece.notes
          .where((note) => note.staff == 1 && note.attack)
          .toList();
      final verdict = _verdictWith(piece, [MusicRun(1, notes)]);
      expect(verdict.share, 1.0);
      expect(_lacks(verdict), isNot(contains(MusicLack.runs)));
      expect(_lacks(verdict), isEmpty);
    },
  );

  test(
    'com um trecho só que cobre menos da metade, falta a regra dos trechos',
    () {
      final piece = fakePiece(
        melody:
            'c4/4 d4/4 e4/4 d4/4 | c4/4 d4/4 e4/4 d4/4 | '
            'c4/4 d4/4 e4/4 d4/4 | c4/1',
        bass: 'r/1 | r/1 | r/1 | c3/1',
      );
      final notes = piece.notes
          .where((note) => note.staff == 1 && note.attack)
          .take(4)
          .toList();
      final verdict = _verdictWith(piece, [MusicRun(1, notes)]);
      expect(verdict.share, closeTo(4 / 13, 1e-9));
      expect(_lacks(verdict), contains(MusicLack.runs));
    },
  );
}
