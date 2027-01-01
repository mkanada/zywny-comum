// ND07 e ND08 — `test/leitura/hold_capsule_layer_test.dart`: a cápsula do modo "notas com
// duração" sobre uma partitura de verdade (o Verovio desenha; sem a
// `libverovio.so`, o teste pula). Uma partitura por arquivo de teste de widget:
// todos os casos usam a mesma `ScoreView`, numa só sequência.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';
import 'package:zywny_comum/leitura/course/ui/hold_burst.dart';
import 'package:zywny_comum/leitura/course/ui/hold_capsule.dart';
import 'package:zywny_comum/leitura/course/ui/hold_capsule_layer.dart';
import 'package:zywny_comum/practice/practice_session.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_course_format/course_model.dart' show PlayMode;

import 'support/practice_fakes.dart';
import 'support/render_helper.dart';

typedef _Rig = ({
  ScoreRoundRunner runner,
  FakeMidiInput midi,
  FakeSoundEngine engine,
});

/// Uma rodada `mode: hold` de quatro semínimas (dó a fá, uma por tempo), já
/// carregada: o Verovio renderiza, então roda fora da zona falsa do teste.
Future<_Rig> _loadHoldRound() async {
  final notes = [
    for (final step in ['C', 'D', 'E', 'F'])
      '<note><pitch><step>$step</step><octave>4</octave></pitch>'
          '<duration>1</duration><type>quarter</type></note>',
  ].join();
  final xml =
      '<?xml version="1.0" encoding="UTF-8"?><score-partwise version="4.0">'
      '<part-list><score-part id="P1"><part-name>P</part-name></score-part>'
      '</part-list><part id="P1"><measure number="1"><attributes>'
      '<divisions>1</divisions><key><fifths>0</fifths></key>'
      '<time><beats>4</beats><beat-type>4</beat-type></time>'
      '<clef><sign>G</sign><line>2</line></clef></attributes>'
      '$notes</measure></part></score-partwise>';
  final round = ScoreRound(
    bytes: utf8.encode(xml),
    fileName: 'score.musicxml',
    mode: PlayMode.hold,
    hand: Hand.ambas,
  );
  final engine = FakeSoundEngine();
  final midi = FakeMidiInput();
  final runner = ScoreRoundRunner(
    clock: SystemClock(),
    midiInput: midi,
    engine: engine,
    renderer: LibverovioRenderer(),
    autoTick: false,
  );
  await runner.load(round);
  return (runner: runner, midi: midi, engine: engine);
}

/// Anda o relógio falso até o [targetMs] (ms musicais). O freio do passo para
/// a música no fim da nota; por isso o laço tem um limite.
void _advance(
  ScoreRoundRunner runner,
  FakeSoundEngine engine,
  double targetMs,
) {
  var guard = 0;
  while (runner.scheduler.positionMs < targetMs) {
    engine.now += 0.005;
    runner.scheduler.pump();
    if (guard++ > 200000) {
      throw StateError('o relógio não chegou a $targetMs ms');
    }
  }
}

/// Aperta as notas do [step] (o teclado falso), e deixa a sessão processar.
Future<void> _press(WidgetTester tester, _Rig rig, PracticeStep step) async {
  await tester.runAsync(() async {
    for (final note in step.notes) {
      rig.midi.press(note.pitch, atSeconds: rig.engine.now);
    }
    await pumpEventQueue();
  });
  await tester.pump();
}

/// Solta as notas do [step] (o teclado falso), e deixa a sessão processar.
Future<void> _release(WidgetTester tester, _Rig rig, PracticeStep step) async {
  await tester.runAsync(() async {
    for (final note in step.notes) {
      rig.midi.release(note.pitch, atSeconds: rig.engine.now);
    }
    await pumpEventQueue();
  });
  await tester.pump();
}

/// O enchimento que o pintor da cápsula está desenhando agora.
double _fillOf(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(HoldCapsule),
      matching: find.byType(CustomPaint),
    ),
  );
  return (paint.painter! as HoldCapsulePainter).fill();
}

Finder _overlayOf(String id) => find.byKey(ValueKey<String>('overlay:$id'));

Finder _capsuleOn(String id) =>
    find.descendant(of: _overlayOf(id), matching: find.byType(HoldCapsule));

Finder _burstOn(String id) =>
    find.descendant(of: _overlayOf(id), matching: find.byType(HoldBurst));

/// A partitura com a cápsula. [calm] liga o `disableAnimations` do sistema (ND08,
/// as partículas e o esvaziar somem). O `Builder` mantém a mesma árvore nas duas
/// versões, então a tela (e a partitura) não se refaz ao trocar.
Widget _app(ScoreRoundRunner runner, {required bool calm}) {
  final document = runner.document;
  return MaterialApp(
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: calm),
        child: Scaffold(
          body: SizedBox(
            width: 900,
            height: 600,
            child: HoldCapsuleLayer(
              practice: runner.practice,
              scheduler: runner.scheduler,
              timeline: runner.timeline,
              document: document,
              builder: (ids, overlay) => ScoreView(
                document: document,
                controller: runner.controller,
                overlayIds: ids,
                overlayBuilder: overlay,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

  testWidgets('a cápsula sai da nota que o aluno segura, enche com a música, solta as '
      'partículas ao fechar, esvazia ao soltar cedo e some com as animações '
      'desligadas', (tester) async {
    final rig = (await tester.runAsync(_loadHoldRound))!;
    final runner = rig.runner;

    await tester.pumpWidget(_app(runner, calm: false));

    // Antes de apertar: nenhuma cápsula na partitura.
    expect(find.byType(HoldCapsule), findsNothing);

    unawaited(runner.start());

    // ND07: a 1.ª nota, a cápsula na cabeça dela, enchendo com a música.
    final first = runner.practice.currentStep.state!;
    await _press(tester, rig, first);
    expect(find.byType(HoldCapsule), findsNWidgets(first.notes.length));
    for (final note in first.notes) {
      expect(_capsuleOn(note.id), findsOneWidget);
    }
    // A cápsula só existe depois do aperto: o começo e o fim vêm do passo já
    // segurado, não do que estava na tela antes.
    final held = runner.practice.currentStep.state!;
    final start = held.holdStartMs!;
    final end = held.holdEndMs!;
    expect(_fillOf(tester), closeTo(0, 0.05));

    // No meio da cápsula, a barra está pela metade (a música anda com ela).
    _advance(runner, rig.engine, (start + end) / 2);
    await tester.pump(const Duration(milliseconds: 16));
    expect(_fillOf(tester), closeTo(0.5, 0.05));

    // Quase cheia: a barra segue a música.
    _advance(runner, rig.engine, start + (end - start) * 0.9);
    await tester.pump(const Duration(milliseconds: 16));
    expect(_fillOf(tester), closeTo(0.9, 0.05));

    // ND07: cheia, o relógio da cápsula fecha a nota e a cápsula sai da 1.ª.
    // ND08: a nota solta as partículas, que somem depois dos 450 ms (a
    // animação começa no quadro seguinte ao fechamento, então a conta é larga).
    _advance(runner, rig.engine, end);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(HoldCapsule), findsNothing);
    expect(find.byType(HoldBurst), findsNWidgets(first.notes.length));
    for (final note in first.notes) {
      expect(_burstOn(note.id), findsOneWidget);
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(HoldBurst), findsNothing);

    // 2.ª nota: a cápsula volta, agora na cabeça dela.
    _advance(runner, rig.engine, runner.practice.currentStep.state!.onMs);
    final second = runner.practice.currentStep.state!;
    await _press(tester, rig, second);
    expect(find.byType(HoldCapsule), findsNWidgets(second.notes.length));
    for (final note in second.notes) {
      expect(_capsuleOn(note.id), findsOneWidget);
    }
    // O passo que segura é o da sessão agora: o `second` de cima é o de antes do
    // aperto, que ainda não tem a cápsula (`holdStartMs` nulo).
    final held2 = runner.practice.currentStep.state!;
    final secondStart = held2.holdStartMs!;
    final secondEnd = held2.holdEndMs!;

    // ND08, soltou na metade: a cápsula fica, esvaziando do enchimento que
    // tinha (0,5) até zero em 250 ms; depois some, sem partículas.
    _advance(runner, rig.engine, (secondStart + secondEnd) / 2);
    await tester.pump(const Duration(milliseconds: 16));
    await _release(tester, rig, second);
    expect(find.byType(HoldCapsule), findsNWidgets(second.notes.length));
    expect(_fillOf(tester), closeTo(0.5, 0.08));
    await tester.pump(const Duration(milliseconds: 125));
    expect(_fillOf(tester), closeTo(0.25, 0.08));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(HoldCapsule), findsNothing);
    expect(find.byType(HoldBurst), findsNothing);

    // ND08, apertou de novo antes de acabar: uma cápsula só na nota, enchendo
    // do zero (a que esvaziava sai).
    // A nota foi solta e a música voltou ao começo dela: o aperto de novo
    // precisa vir antes de a música andar até a metade outra vez.
    await _press(tester, rig, second);
    _advance(runner, rig.engine, (secondStart + secondEnd) / 2);
    await tester.pump(const Duration(milliseconds: 16));
    await _release(tester, rig, second);
    await tester.pump(const Duration(milliseconds: 50));
    await _press(tester, rig, second);
    expect(find.byType(HoldCapsule), findsNWidgets(second.notes.length));
    for (final note in second.notes) {
      expect(_capsuleOn(note.id), findsOneWidget);
    }
    expect(_fillOf(tester), closeTo(0, 0.05));

    // Segurou até o fim de novo: a 2.ª nota solta as partículas.
    _advance(runner, rig.engine, secondEnd);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(HoldCapsule), findsNothing);
    expect(find.byType(HoldBurst), findsNWidgets(second.notes.length));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(HoldBurst), findsNothing);

    // ND08, com as animações desligadas: a cápsula só some, sem partículas
    // nem esvaziar. A 3.ª nota é a de teste: solta e fecha sem animação.
    await tester.pumpWidget(_app(runner, calm: true));
    _advance(runner, rig.engine, runner.practice.currentStep.state!.onMs);
    final third = runner.practice.currentStep.state!;
    await _press(tester, rig, third);
    expect(find.byType(HoldCapsule), findsNWidgets(third.notes.length));
    final thirdHeld = runner.practice.currentStep.state!;
    _advance(
      runner,
      rig.engine,
      (thirdHeld.holdStartMs! + thirdHeld.holdEndMs!) / 2,
    );
    await _release(tester, rig, third);
    expect(find.byType(HoldCapsule), findsNothing);
    expect(find.byType(HoldBurst), findsNothing);

    // Segura a 3.ª até o fim: fecha sem partículas, porque as animações estão
    // desligadas.
    await _press(tester, rig, third);
    final thirdAgain = runner.practice.currentStep.state!;
    _advance(runner, rig.engine, thirdAgain.holdEndMs!);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(HoldCapsule), findsNothing);
    expect(find.byType(HoldBurst), findsNothing);

    _advance(runner, rig.engine, runner.practice.currentStep.state!.onMs);
    final fourth = runner.practice.currentStep.state!;
    await _press(tester, rig, fourth);
    expect(find.byType(HoldCapsule), findsNWidgets(fourth.notes.length));
    final fourthHeld = runner.practice.currentStep.state!;
    _advance(runner, rig.engine, fourthHeld.holdEndMs!);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(HoldCapsule), findsNothing);
    expect(find.byType(HoldBurst), findsNothing);

    // Desmonta a partitura e solta a rodada dentro do teste: os timers do
    // controlador e as animações da partitura não podem ficar pendentes.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    runner.dispose();
    rig.midi.dispose();
  }, skip: !verovioAvailable);
}
