// LP11: a parte do aluno na tela da leitura pela música (T18). A rodada `q50` da
// Ode no M5 passa pelo Verovio de verdade: as notas do aluno saem em azul, as do
// app em cinza, e a faixa de cada trecho do aluno vai à partitura desenhada. Sem
// a `libverovio.so`, os testes do Verovio são pulados (`musicVerovioSkip`).
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_course_format/course_model.dart' show PlayMode;
import 'package:zywny_comum/leitura/course/exercise/exercise_round.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';
import 'package:zywny_comum/leitura/course/ui/student_part_colors.dart';
import 'package:zywny_comum/leitura/music_reading/music_song_plan.dart';

import 'package:zywny_comum/leitura/music_reading/music_toolkit.dart';

import 'package:zywny_comum/leitura/music_track/music_logical_measures.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/music_track/music_round.dart';
import 'package:zywny_comum/practice/practice_colors.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_clock/zywny_clock.dart';

import '../music_reading/music_support.dart';
import '../support/practice_fakes.dart';
import '../support/render_helper.dart';

/// A `ode.t-2` com a semente e a transposição que a rodada usa, e o plano dela
/// (o mesmo que a rodada da etapa de 50% monta).
Future<({MusicSongPlan plan, Uint8List bytes})> _odePlan() async {
  final text = musicFixtureText('ode');
  final bytes = Uint8List.fromList(utf8.encode(text));
  final options = {'xmlIdSeed': 1, 'transpose': '-2'};
  final toolkit = openMusicToolkit();
  toolkit.resetOptions();
  if (!toolkit.setOptions(jsonEncode(options))) {
    throw StateError('opções do Verovio recusadas');
  }
  if (!toolkit.loadData(text)) throw StateError('o Verovio recusou');
  final doc = await renderBytes(bytes, 'ode.musicxml', options: options);
  final plan = musicSongPlan(
    source: ToolkitMusicVerovio(toolkit),
    logicalOf: logicalMeasureNumbers(ScoreTimeline(doc)),
  );
  if (plan == null) throw StateError('a ode não tem plano');
  return (plan: plan, bytes: bytes);
}

/// Carrega [round] num executor de teste (Verovio de verdade, relógio falso),
/// sem tocar.
Future<ScoreRoundRunner> _load(ScoreRound round) async {
  final midi = FakeMidiInput();
  addTearDown(midi.dispose);
  final runner = ScoreRoundRunner(
    clock: SystemClock(),
    midiInput: midi,
    engine: FakeSoundEngine(),
    renderer: LibverovioRenderer(),
    autoTick: false,
  );
  addTearDown(runner.dispose);
  await runner.load(round);
  return runner;
}

/// O id da cena de [id] (o que a tela consulta), ou o próprio id.
String _sceneOf(ScoreRoundRunner runner, String id) =>
    runner.document.sceneIdOf(id) ?? id;

/// A rodada da melodia no trecho 0, na etapa de 50% (um item da trilha, LP24.8).
ScoreRound _q50Round(MusicSongPlan plan, Uint8List bytes) => switch (musicRound(
  plan: plan,
  file: (bytes: bytes, fileName: 'ode.musicxml', transpose: '-2', minor: false),
  item: const MusicItem(
    layer: MusicItemLayer.melody,
    section: 0,
    stage: MusicStage.s50,
  ),
)) {
  MusicItemRoundReady(:final round) => round,
  MusicItemRoundRefused(:final reason) => throw StateError(reason.text),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a rodada q50 pinta o aluno na cor dele e o app de cinza', () async {
    final (:plan, :bytes) = await _odePlan();
    final round = _q50Round(plan, bytes);
    expect(round.studentRuns, isNotEmpty);
    expect(round.appNotes, isNotEmpty);

    final runner = await _load(round);
    final student = {for (final run in round.studentRuns) ...run};
    for (final id in student) {
      expect(
        runner.controller.colors[_sceneOf(runner, id)],
        kStudentPartColor,
        reason: id,
      );
    }
    for (final id in round.appNotes) {
      expect(
        runner.controller.colors[_sceneOf(runner, id)],
        kStudentAppNotesColor,
        reason: id,
      );
    }
  }, skip: musicVerovioSkip);

  test('os ids do aluno existem na partitura desenhada', () async {
    final (:plan, :bytes) = await _odePlan();
    final round = _q50Round(plan, bytes);
    final runner = await _load(round);
    for (final run in round.studentRuns) {
      for (final id in run) {
        expect(runner.document.geometry.elementOf(id), isNotNull, reason: id);
      }
    }
  }, skip: musicVerovioSkip);

  test(
    'a faixa tem um retângulo por trecho do aluno, e o "você" está nele',
    () async {
      final (:plan, :bytes) = await _odePlan();
      final round = _q50Round(plan, bytes);
      final runner = await _load(round);
      final bands = runner.bands!.bands;
      expect(bands.length, round.studentRuns.length);

      final rects = scoreBandRects(
        runner.document.pages[0],
        0,
        runner.document.geometry,
        bands,
      );
      expect(rects, isNotEmpty);
      expect(
        rects.any((r) => r.label == kStudentBandLabel),
        isTrue,
        reason: 'o aviso "você" tem de sair num retângulo',
      );
    },
    skip: musicVerovioSkip,
  );

  test('uma rodada sem studentRuns não tem faixa nem cor de repouso', () async {
    final (plan: _, :bytes) = await _odePlan();
    final round = ScoreRound(
      bytes: bytes,
      fileName: 'ode.musicxml',
      mode: PlayMode.realtime,
      hand: Hand.ambas,
    );
    expect(round.studentRuns, isEmpty);

    final runner = await _load(round);
    // O controlador existe (a escada de repetição põe a faixa nele depois), mas
    // sem compasso que repete nem trecho do aluno ele está vazio.
    expect(runner.bands!.bands, isEmpty);
    for (final e in PerformanceTrack.fromDocument(runner.document).events) {
      final color = runner.controller.colors[_sceneOf(runner, e.id)];
      expect(color, isNot(kStudentPartColor), reason: e.id);
      expect(color, isNot(kPracticeAppHandColor), reason: e.id);
    }
  }, skip: musicVerovioSkip);

  test(
    'o cinza das notas do app é um pouco mais claro que o da mão do app',
    () {
      expect(kStudentAppNotesColor, isNot(kPracticeAppHandColor));
      expect(kStudentAppNotesColor.r, greaterThan(kPracticeAppHandColor.r));
      expect(kStudentAppNotesColor.g, greaterThan(kPracticeAppHandColor.g));
      expect(kStudentAppNotesColor.b, greaterThan(kPracticeAppHandColor.b));
      // Pouca coisa: ainda é um cinza, bem longe do branco.
      expect(kStudentAppNotesColor.r, lessThan(0.85));
    },
  );

  test(
    'o destaque das notas do app é o do aluno, mais suave (não o cinza)',
    () {
      const highlight = Color(0xFF1E6FD9);
      final soft = softenedHighlight(highlight);
      expect(soft, isNot(highlight));
      expect(soft, isNot(kPracticeAppHandColor));
      // Mesma matiz, só mais clara: cada canal sobe em direção ao branco.
      expect(soft.r, greaterThan(highlight.r));
      expect(soft.g, greaterThan(highlight.g));
      expect(soft.b, greaterThanOrEqualTo(highlight.b));
      expect(
        HSLColor.fromColor(soft).hue,
        closeTo(HSLColor.fromColor(highlight).hue, 3),
      );
    },
  );
}
