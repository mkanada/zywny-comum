// LP04: o plano da música (T18). Cada música entra pelo Verovio de verdade
// (`musicVerovioOfFixture`), e a numeração dos compassos vem do `TrailPath` sobre
// o documento renderizado (`logicalMeasureNumbers`), a mesma conta do
// `exerciseRange`. Sem a `libverovio.so`, os testes são pulados.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_meter.dart';
import 'package:zywny_comum/leitura/music_reading/music_song_plan.dart';
import 'package:zywny_comum/leitura/music_reading/music_toolkit.dart';
import 'package:zywny_comum/leitura/music_reading/music_verovio.dart';
import 'package:zywny_comum/leitura/music_track/music_logical_measures.dart';
import 'package:zywny_comum/trail/trail_path.dart';
import 'package:zywny_course_format/course_model.dart';

import '../support/render_helper.dart';
import 'music_fake.dart';
import 'music_support.dart';

/// O texto e a transposição de uma partitura de `fixtures/src/` (`ode.t-2`).
({String base, String? transpose, String text}) _fixtureOf(String spec) {
  final match = RegExp(r'^(.+?)\.t(-?\d+)$').firstMatch(spec);
  final base = match == null ? spec : match.group(1)!;
  final text = File('$musicFixtures/src/$base.musicxml').readAsStringSync();
  return (base: base, transpose: match?.group(2), text: text);
}

/// O Verovio que a trilha lê: `xmlIdSeed: 1` e a transposição, como a rodada
/// desenha (LP00, "O ponto técnico que segura tudo: os ids"). Sem a semente, os
/// ids de cada carga são sorteados e não batem com os do documento renderizado.
MusicVerovio _sourceOf(String spec) {
  final fixture = _fixtureOf(spec);
  final toolkit = openMusicToolkit();
  toolkit.resetOptions();
  final options = {
    'xmlIdSeed': 1,
    if (fixture.transpose != null) 'transpose': fixture.transpose!,
  };
  if (!toolkit.setOptions(jsonEncode(options))) {
    throw StateError('opções do Verovio recusadas');
  }
  if (!toolkit.loadData(fixture.text)) throw StateError('o Verovio recusou');
  return ToolkitMusicVerovio(toolkit);
}

/// O documento renderizado da partitura (com a mesma semente e transposição),
/// para a numeração do `TrailPath`.
Future<ScoreTimeline> _rendered(String spec) async {
  final fixture = _fixtureOf(spec);
  final doc = await renderBytes(
    Uint8List.fromList(utf8.encode(fixture.text)),
    '${fixture.base}.musicxml',
    options: {
      'xmlIdSeed': 1,
      if (fixture.transpose != null) 'transpose': fixture.transpose!,
    },
  );
  return ScoreTimeline(doc);
}

/// A música de [spec] e o plano dela, ou null se o filtro 1 recusa.
Future<({MusicSongPlan? plan, ScoreTimeline timeline})> _planOf(
  String spec,
) async {
  final source = _sourceOf(spec);
  final timeline = await _rendered(spec);
  final plan = musicSongPlan(
    source: source,
    logicalOf: logicalMeasureNumbers(timeline),
  );
  return (plan: plan, timeline: timeline);
}

void main() {
  test(
    'ode.t-2: um trecho, de 1 a 8, a melodia do aluno e o baixo do app',
    skip: musicVerovioSkip,
    () async {
      final (:plan, :timeline) = await _planOf('ode.t-2');
      expect(plan, isNotNull);
      expect(plan!.sections, hasLength(1));
      expect(plan.barsOf(0), (from: 1, to: 8));
      expect(plan.wholeBars, (from: 1, to: 8));
      expect(plan.sectionsFor(1), [
        0,
      ], reason: 'o M1 é só a direita, em semínimas');
      expect(plan.sectionsFor(5), [0]);
      expect(
        plan.hasWhole(5),
        isFalse,
        reason: 'um trecho só não tem o inteiro',
      );

      expect(plan.allNoteIds, hasLength(62));
      final melodyIds = {
        for (final event in plan.parts.melody)
          for (final note in event.notes) note.id,
      };
      expect(melodyIds, hasLength(30));
      final student = plan.studentIdsOf(0, 5);
      expect(student, containsAll(melodyIds));
      final app = plan.appIdsFor(student);
      expect(student.intersection(app), isEmpty);
      expect(student.union(app), plan.allNoteIds);

      // A numeração bate com a da rodada: o exerciseRange aceita os 8 compassos.
      final path = TrailPath.fromTimeline(timeline);
      expect(path.measureCount, 8);
      expect(
        () => exerciseRange(timeline, const MeasureRange(1, 8)),
        returnsNormally,
      );
    },
  );

  test(
    'intro: a introdução conta na numeração, e o trecho começa no 3',
    skip: musicVerovioSkip,
    () async {
      final (:plan, :timeline) = await _planOf('intro');
      expect(plan, isNotNull);
      expect(plan!.piece.introMeasures, 2);
      expect(plan.barsOf(0), (from: 3, to: 6));
      expect(plan.wholeBars, (from: 3, to: 6));

      // A introdução entra nos ids do app (ela não é do aluno).
      expect(plan.allNoteIds, hasLength(20));
      expect(plan.appIdsFor(const {}), plan.allNoteIds);

      // O exerciseRange conta a introdução: o trecho 3 a 6 cai no fim da
      // numeração lógica, do começo do compasso 3 ao fim do compasso 6.
      final path = TrailPath.fromTimeline(timeline);
      expect(path.measureCount, 6);
      final range = exerciseRange(timeline, const MeasureRange(3, 6)).range;
      expect(range.startMs, path.logical[2].startMs);
      expect(range.endMs, path.logical[5].endMs);
    },
  );

  test(
    'menor.t5: a anacruse é o compasso 1 lógico (9 compassos, 8 na rodada)',
    skip: musicVerovioSkip,
    () async {
      final (:plan, :timeline) = await _planOf('menor.t5');
      expect(plan, isNotNull);
      // A peça tem 9 compassos escritos (a anacruse "0" e os de 1 a 8), mas o
      // caminho sem repetições conta 8: a anacruse gruda no compasso 1.
      expect(plan!.piece.measures, hasLength(9));
      final path = TrailPath.fromTimeline(timeline);
      expect(path.measureCount, 8);
      expect(plan.barsOf(0), (from: 1, to: 8));
      expect(plan.wholeBars, (from: 1, to: 8));
      expect(plan.wholeBars.to, path.measureCount);
      expect(
        () => exerciseRange(timeline, const MeasureRange(1, 8)),
        returnsNormally,
      );
    },
  );

  test(
    'corte: duas raras não recusam, e há plano',
    skip: musicVerovioSkip,
    () async {
      final (:plan, timeline: _) = await _planOf('corte');
      expect(plan!.sectionsFor(kMusicFreeLevel), isNotEmpty);
    },
  );

  test(
    'recusa (o trinado): o filtro 1 passa, e há plano',
    skip: musicVerovioSkip,
    () async {
      final (:plan, timeline: _) = await _planOf('recusa');
      expect(plan, isNotNull);
    },
  );

  test('uma música de 20 compassos em dois trechos: o inteiro e o nível', () {
    // Vinte compassos que acabam na tônica (o filtro 1 recusa o fim em fá).
    final melody = [
      ...List.filled(19, 'c4/4 d4/4 e4/4 f4/4'),
      'e4/4 d4/4 c4/2',
    ].join(' | ');
    final bass = List.filled(20, 'c3/1').join(' | ');
    final piece = fakePiece(melody: melody, bass: bass);
    final times = fakeTimes(piece);
    final measurement = musicMeasure(piece, times);
    expect(measurement.sections, hasLength(2));
    final logicalOf = {
      for (var i = 0; i < piece.measures.length; i++)
        piece.measures[i].id: i + 1,
    };
    final allIds = {
      for (final note in piece.notes)
        if (!note.rest) note.id,
    };
    final plan = MusicSongPlan.forTest(piece, measurement, allIds, logicalOf);

    // O corte é o de `musicSections` (o fim de frase que ele escolhe nesta peça):
    // o trecho 2 começa onde o 1 acaba, e a numeração é a do compasso.
    final cut = plan.sections[1].section.first;
    expect(plan.barsOf(0).from, 1);
    expect(plan.barsOf(1).from, cut + 1);
    expect(plan.barsOf(1).to, 20);
    expect(plan.barsOf(0).to, cut);
    expect(plan.wholeBars, (from: 1, to: 20));
    for (var level = 1; level <= 5; level++) {
      final whole = measurement.wholeLevel;
      expect(
        plan.hasWhole(level),
        whole != null && whole <= level,
        reason: 'nível $level',
      );
    }
  });

  test(
    'casas.t-2: a casa 1 não tem número, o plano é null e o motivo é casas',
    skip: musicVerovioSkip,
    () async {
      // LP10, decisão do autor: música com casas de 1.ª e 2.ª passagem é
      // recusada com o motivo; a numeração delas fica para depois.
      final (:plan, :timeline) = await _planOf('casas.t-2');
      expect(plan, isNull);

      final piece = readMusic(_sourceOf('casas.t-2')).piece;
      expect(piece.measures, hasLength(5));
      final logicalOf = logicalMeasureNumbers(timeline);
      // O compasso 4 é a casa 1: o caminho sem repetições o descarta.
      expect(logicalOf[piece.measures[3].id], isNull);
      expect(
        musicNumberingRefusal(piece, logicalOf),
        MusicNumberingRefusal.casas,
      );
      // O caminho conta 4 compassos; a peça toca 8 (as repetições).
      expect(TrailPath.fromTimeline(timeline).measureCount, 4);
    },
  );

  test('numeração que pula um número não liga a peça (salto)', () {
    final piece = fakePiece(
      melody: List.filled(4, 'c4/1').join(' | '),
      bass: List.filled(4, 'c3/1').join(' | '),
    );
    final ids = [for (final measure in piece.measures) measure.id];
    expect(
      musicNumberingRefusal(piece, {
        ids[0]: 1,
        ids[1]: 2,
        ids[2]: 3,
        ids[3]: 4,
      }),
      isNull,
    );
    expect(
      musicNumberingRefusal(piece, {
        ids[0]: 1,
        ids[1]: 2,
        ids[2]: 4,
        ids[3]: 5,
      }),
      MusicNumberingRefusal.salto,
    );
  });
}
