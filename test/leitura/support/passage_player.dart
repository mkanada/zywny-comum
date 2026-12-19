import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_round.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_comum/practice/practice_mode.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'practice_fakes.dart';
import 'render_helper.dart';

/// Uma tecla do aluno: a altura e o instante em que ela é apertada, em ms
/// musicais.
typedef Press = ({int pitch, double atMs});

/// O que um pianista perfeito toca na pauta do aluno: cada nota no tempo dela, e a
/// ligadura uma vez só. [skip] são os ids (`xml:id`) das notas que ele não toca, como
/// as que o app toca (`ScoreRound.appNotes`).
List<Press> pianistPresses(
  ScoreRoundRunner runner, {
  Set<String> skip = const {},
}) {
  final track = PerformanceTrack.fromDocument(runner.document);
  final staves = runner.practice.hand.studentStaves;
  return [
    for (final e in track.events)
      if (staves.contains(e.staff) && !skip.contains(e.id))
        (pitch: e.pitch, atMs: e.onMs),
  ];
}

/// Carrega [round] num `ScoreRoundRunner` de teste (Verovio de verdade, relógio
/// falso), toca [presses] (de [pianistPresses], ou feitas à mão) e devolve o
/// resultado, o executor (para ler o `practice.report`) e o motor, para ver o
/// que o app tocou (`ScoreRound.appNotes`).
Future<({RoundResult? result, ScoreRoundRunner runner, FakeSoundEngine engine})>
playPresses(
  ScoreRound round,
  List<Press> Function(ScoreRoundRunner runner) presses, {
  double rhythmToleranceMs = kDefaultRhythmToleranceMs,
}) async {
  final engine = FakeSoundEngine();
  final midi = FakeMidiInput();
  addTearDown(midi.dispose);
  final runner = ScoreRoundRunner(
    clock: SystemClock(),
    midiInput: midi,
    engine: engine,
    renderer: LibverovioRenderer(),
    autoTick: false,
    rhythmToleranceMs: rhythmToleranceMs,
  );
  addTearDown(runner.dispose);
  await runner.load(round);
  final future = runner.start();
  var done = false;
  unawaited(future.whenComplete(() => done = true));
  for (final press in presses(runner)) {
    if (done) break;
    _advanceTo(engine, runner, press.atMs);
    // O carimbo exato do instante: o relógio anda em passos de 5 ms.
    final scheduler = runner.scheduler;
    final at =
        engine.now +
        (press.atMs - scheduler.musicalAtDevice(engine.now)) /
            1000 /
            scheduler.speed;
    midi.press(press.pitch, atSeconds: at);
    await pumpEventQueue();
    midi.release(press.pitch, atSeconds: at);
    await pumpEventQueue();
  }
  final range = runner.practice.range;
  _advanceTo(engine, runner, (range?.endMs ?? runner.track.durationMs) + 500);
  return (result: await future, runner: runner, engine: engine);
}

/// Um passo do pianista que segura (ND09): o índice do passo, e os instantes do
/// motor (`FakeSoundEngine.now`, em segundos) em que as teclas foram apertadas e
/// soltas. [early] é a soltura de propósito, antes de a cápsula encher.
typedef HoldSpan = ({
  int stepIndex,
  double pressAt,
  double releaseAt,
  bool early,
});

/// Toca [round] passo a passo, como o aluno que segura cada nota (ND09): aperta
/// as alturas do passo atual e espera a cápsula encher (a música anda com o
/// freio no fim dela). Nos passos de [releaseEarlyAt] solta as teclas quando a
/// música passa de [earlyFraction] da cápsula (a soltura cedo, que volta ao
/// começo da nota), e aperta de novo, uma vez por passo. Devolve o resultado,
/// o executor, o motor e um [HoldSpan] por passo.
///
/// Para a rodada não travar, um teto de voltas lança `StateError` dizendo em
/// que passo parou.
Future<
  ({
    RoundResult? result,
    ScoreRoundRunner runner,
    FakeSoundEngine engine,
    List<HoldSpan> holds,
  })
>
playHeld(
  ScoreRound round, {
  Set<int> releaseEarlyAt = const {},
  double earlyFraction = 0.5,
}) async {
  final engine = FakeSoundEngine();
  final midi = FakeMidiInput();
  addTearDown(midi.dispose);
  final runner = ScoreRoundRunner(
    clock: SystemClock(),
    midiInput: midi,
    engine: engine,
    renderer: LibverovioRenderer(),
    autoTick: false,
  );
  addTearDown(runner.dispose);
  await runner.load(round);
  final future = runner.start();
  final practice = runner.practice;
  final scheduler = runner.scheduler;
  final holds = <HoldSpan>[];
  final released = <int>{};
  var guard = 0;
  void tooLong(int index) {
    if (guard++ > 2000000) {
      throw StateError(
        'o pianista que segura não acabou; parou no passo $index',
      );
    }
  }

  void press(Set<int> pitches) {
    for (final p in pitches) {
      midi.press(p, atSeconds: engine.now);
    }
  }

  void release(Set<int> pitches) {
    for (final p in pitches) {
      midi.release(p, atSeconds: engine.now);
    }
  }

  while (true) {
    final step = practice.currentStep.state;
    if (step == null) break;
    tooLong(step.index);
    _advanceTo(engine, runner, step.onMs);
    final pitches = {for (final e in step.notes) e.pitch};
    final early =
        releaseEarlyAt.contains(step.index) && !released.contains(step.index);
    final pressAt = engine.now;
    press(pitches);
    await pumpEventQueue();
    final held = practice.currentStep.state;
    if (held == null || held.index != step.index) {
      // Sem duração: o passo fechou na hora. Solta e segue.
      release(pitches);
      await pumpEventQueue();
      holds.add((
        stepIndex: step.index,
        pressAt: pressAt,
        releaseAt: engine.now,
        early: false,
      ));
      continue;
    }
    final start = held.holdStartMs;
    final end = held.holdEndMs;
    if (start == null || end == null) {
      throw StateError('o passo ${step.index} não ficou segurado');
    }
    final cut = start + earlyFraction * (end - start);
    while (true) {
      tooLong(step.index);
      final now = practice.currentStep.state;
      if (now == null || now.index != step.index) {
        // A cápsula encheu e o passo fechou: solta as teclas antes do passo
        // seguinte, senão a tecla presa bloqueia a nota de mesma altura dele.
        release(pitches);
        await pumpEventQueue();
        holds.add((
          stepIndex: step.index,
          pressAt: pressAt,
          releaseAt: engine.now,
          early: false,
        ));
        break;
      }
      if (early && scheduler.positionMs >= cut) {
        release(pitches);
        await pumpEventQueue();
        holds.add((
          stepIndex: step.index,
          pressAt: pressAt,
          releaseAt: engine.now,
          early: true,
        ));
        released.add(step.index);
        break;
      }
      engine.now += 0.005;
      scheduler.pump();
      practice.debugTickHold();
    }
  }
  // Fim da passagem: se o último passo fechou pela cápsula, o `_finishRange`
  // já parou o agendador (não há relógio para andar até o fim do trecho).
  final range = practice.range;
  if (scheduler.isRunning) {
    _advanceTo(engine, runner, (range?.endMs ?? runner.track.durationMs) + 500);
  }
  return (result: await future, runner: runner, engine: engine, holds: holds);
}

void _advanceTo(FakeSoundEngine engine, ScoreRoundRunner runner, double ms) {
  var guard = 0;
  while (runner.scheduler.positionMs < ms) {
    engine.now += 0.005;
    runner.scheduler.pump();
    if (guard++ > 1000000) throw StateError('o relógio não chegou a $ms ms');
  }
}
