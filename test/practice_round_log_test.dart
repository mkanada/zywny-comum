// TC13 (C2) — o registro da rodada no `PracticeCubit`: `verdictLog` e
// `rungLog` só crescem; a volta da escada não os corta (ao contrário do
// `report`). Mesmo arranjo de test/practice_rewind_test.dart: agendador de
// verdade sobre um motor falso, o relógio andado à mão, a partitura
// erik-satie.vsb.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/metronome.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_audio/score_audio_scheduler.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_comum/practice/practice_controller.dart';
import 'package:zywny_comum/practice/practice_verdict_kind.dart';
import 'package:zywny_comum/practice/round_log.dart';

import 'support/practice_fakes.dart';

VsbDocument _loadDoc() => VsbDocument.fromBytes(
  Uint8List.fromList(File('test/fixtures/erik-satie.vsb').readAsBytesSync()),
);

/// Uma rodada montada (tempo real ou modo espera), como em
/// test/practice_rewind_test.dart: o aviso da escada não acaba sozinho; o teste
/// o encerra com [settle].
class _Rig {
  _Rig({
    required this.mode,
    required this.firstMeasure,
    required this.endMeasure,
  }) {
    final doc = _loadDoc();
    track = PerformanceTrack.fromDocument(doc);
    timeline = ScoreTimeline(doc);
    scheduler = ScoreAudioScheduler(
      clock: SystemClock(),
      engine: engine,
      track: track,
      autoTick: false,
    );
    scheduler
      ..setSpeed(1.0)
      ..beats = metronomeBeats(timeline)
      ..metronomeOn = true;
    scoreController = ScoreCubit(document: doc);
    final measures = timeline.measures;
    practice = PracticeCubit(
      clock: SystemClock(),
      midiInput: midi,
      track: track,
      scheduler: scheduler,
      controller: scoreController,
      hand: Hand.direita,
      mode: mode,
      measureIndexAt: timeline.measureIndexAt,
      passOf: (i) => measures[i].pass,
      range: (
        startMs: measures[firstMeasure].startMs.toDouble(),
        endMs: measures[endMeasure].startMs.toDouble(),
      ),
      onRangeDone: () => dones++,
      rewindOnError: true,
      measureSpanOf: (i) => (
        startMs: measures[i].startMs.toDouble(),
        endMs: measures[i].endMs.toDouble(),
      ),
      onRewind: (measure, startMs) => rewound.add((measure, startMs)),
      repeatNoticeDuration: const Duration(hours: 1),
    );
  }

  final PracticeMode mode;
  final int firstMeasure;
  final int endMeasure;
  final FakeSoundEngine engine = FakeSoundEngine();
  final FakeMidiInput midi = FakeMidiInput();
  late final PerformanceTrack track;
  late final ScoreTimeline timeline;
  late final ScoreAudioScheduler scheduler;
  late final ScoreCubit scoreController;
  late final PracticeCubit practice;
  int dones = 0;

  /// Cada volta da escada, na ordem: o compasso e o instante musical dele.
  final List<(int, double)> rewound = [];

  /// O estado da escada na tela.
  RepeatStatus? get status => practice.state.repeat;

  /// Deixa o aviso acabar e o degrau começar.
  Future<void> settle() {
    practice.debugEndNotice();
    return Future<void>.value();
  }

  void dispose() {
    unawaited(practice.close());
    scoreController.clearAll();
    scoreController.close();
    midi.dispose();
  }

  /// As notas do aluno (mão direita) do compasso [measure].
  List<SoundEvent> notesOf(int measure) {
    final m = timeline.measures[measure];
    return [
      for (final e in track.events)
        if (Hand.direita.studentStaves.contains(e.staff) &&
            !e.ornament &&
            e.onMs >= m.startMs &&
            e.onMs < m.endMs)
          e,
    ];
  }

  /// Anda o relógio até [ms]. Para numa volta (o aviso segura a música).
  void advanceTo(double ms) {
    final voltas = rewound.length;
    var guard = 0;
    while (scheduler.isRunning &&
        rewound.length == voltas &&
        scheduler.positionMs < ms) {
      engine.now += 0.01;
      scheduler.pump();
      practice.debugTick();
      if (guard++ > 200000) throw StateError('não chegou a $ms ms');
    }
  }

  /// Anda até a contagem de um compasso acabar.
  void runCountIn() {
    var guard = 0;
    while (status?.countingIn ?? false) {
      engine.now += 0.01;
      scheduler.pump();
      practice.debugTick();
      if (guard++ > 200000) throw StateError('a contagem não acabou');
    }
  }

  /// Tempo real: toca o compasso [measure] no tempo; [miss] fica sem tocar.
  Future<void> playTimed(int measure, {int? miss}) async {
    final notes = notesOf(measure);
    for (var i = 0; i < notes.length; i++) {
      if (i == miss) continue;
      advanceTo(notes[i].onMs);
      midi.press(notes[i].pitch, atSeconds: engine.now);
      await pumpEventQueue();
    }
  }

  /// Tempo real: anda até o fim do compasso [measure] mais a folga.
  void passEnd(int measure) =>
      advanceTo(timeline.measures[measure].endMs + 400);

  /// Modo espera: toca o passo pendente; [wrongFirst] aperta uma tecla errada
  /// antes.
  Future<void> playStep({bool wrongFirst = false}) async {
    final step = practice.currentStep.state!;
    advanceTo(step.onMs);
    if (wrongFirst) {
      midi.press(20, atSeconds: engine.now);
      await pumpEventQueue();
      midi.release(20, atSeconds: engine.now);
      await pumpEventQueue();
    }
    for (final e in step.notes) {
      midi.press(e.pitch, atSeconds: engine.now);
    }
    await pumpEventQueue();
    for (final e in step.notes) {
      midi.release(e.pitch, atSeconds: engine.now);
    }
    await pumpEventQueue();
  }

  int measureOfStep() =>
      timeline.measureIndexAt(practice.currentStep.state!.onMs);

  /// Modo espera: toca os passos do compasso pendente até ele acabar (ou
  /// voltar).
  Future<void> playWaitMeasure() async {
    final measure = measureOfStep();
    final voltas = rewound.length;
    while (dones == 0 &&
        rewound.length == voltas &&
        practice.currentStep.state != null &&
        measureOfStep() == measure) {
      await playStep();
    }
  }
}

void main() {
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  group('o registro da rodada (TC13)', () {
    late _Rig rig;
    tearDown(() => rig.dispose());

    test('rodada sem erro: um acerto por nota, todos na passada 0, e nenhum '
        'degrau', () async {
      rig = _Rig(mode: PracticeMode.realtime, firstMeasure: 1, endMeasure: 3);
      rig.practice.start();
      await rig.playTimed(1);
      await rig.playTimed(2);
      rig.passEnd(2);
      expect(rig.dones, 1);
      final log = rig.practice.verdictLog;
      // Sem volta, o registro e o resumo contam os mesmos vereditos.
      expect(log, hasLength(rig.practice.report.total));
      expect(log.every((v) => v.kind == PracticeVerdictKind.correct), isTrue);
      expect(log.every((v) => v.attempt == 0), isTrue);
      expect(rig.practice.rungLog, isEmpty);
    });

    test('tecla errada no tempo real: o veredito entra sem eventId e com as '
        'colunas da marca', () async {
      rig = _Rig(mode: PracticeMode.realtime, firstMeasure: 1, endMeasure: 3);
      rig.practice.start();
      final notes = rig.notesOf(1);
      rig.advanceTo(notes[0].onMs);
      rig.midi.press(notes[0].pitch, atSeconds: rig.engine.now);
      await pumpEventQueue();
      rig.midi.press(20, atSeconds: rig.engine.now);
      await pumpEventQueue();
      rig.midi.release(20, atSeconds: rig.engine.now);
      await pumpEventQueue();
      rig.midi.release(notes[0].pitch, atSeconds: rig.engine.now);
      await pumpEventQueue();
      final wrong = rig.practice.verdictLog
          .where((v) => v.kind == PracticeVerdictKind.wrong)
          .toList();
      expect(wrong, hasLength(1));
      expect(wrong.single.pitch, 20);
      expect(wrong.single.eventId, isNull);
      expect(wrong.single.targetIds, isNotEmpty);
      expect(wrong.single.targetIds, rig.practice.wrongMarks.single.targetIds);
    });

    test('compasso que erra e repete: o degrau entra no registro com a '
        'tentativa 1, os vereditos da repetição a levam, e o erro da passada '
        'continua no registro', () async {
      rig = _Rig(mode: PracticeMode.realtime, firstMeasure: 1, endMeasure: 3);
      rig.practice.start();
      await rig.playTimed(1, miss: 0);
      rig.advanceTo(rig.timeline.measures[1].endMs + 400);
      await rig.settle();
      // O degrau "só notas": o aluno acerta o compasso e a escada sobe.
      await rig.playWaitMeasure();
      await rig.settle();
      rig.runCountIn();
      // O último degrau, no andamento da etapa: acerta e a escada acaba.
      await rig.playTimed(1);
      rig.passEnd(1);
      expect(rig.status, isNull);
      expect(rig.practice.rungLog, [
        const LoggedRung(
          measure: 1,
          first: 1,
          last: 1,
          attempt: 1,
          rungIndex: 0,
          rungCount: 2,
        ),
        const LoggedRung(
          measure: 1,
          first: 1,
          last: 1,
          attempt: 2,
          rungIndex: 1,
          rungCount: 2,
          speed: 1.0,
        ),
      ]);
      final log = rig.practice.verdictLog;
      final passada = log.where((v) => v.attempt == 0).toList();
      expect(
        passada.where((v) => v.kind == PracticeVerdictKind.missed),
        hasLength(1),
        reason: 'a nota perdida da passada que errou fica no registro',
      );
      final repetido = log.where((v) => v.attempt == 1).toList();
      expect(repetido, isNotEmpty);
      expect(
        repetido.every(
          (v) => v.kind == PracticeVerdictKind.correct && v.measureIndex == 1,
        ),
        isTrue,
      );
      expect(
        log.where((v) => v.attempt == 2),
        isNotEmpty,
        reason: 'o último degrau também é tentativa',
      );
    });
  });
}
