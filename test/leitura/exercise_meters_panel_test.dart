// EX08 — `test/leitura/exercise_meters_panel_test.dart`: o resumo da rodada mostra um
// cartão por medidor pedido, o compasso leva à página dele, e "Ouvir o que
// toquei" chama a volta da gravação.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round.dart';
import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';
import 'package:zywny_comum/leitura/course/ui/exercise_widgets.dart';
import 'package:zywny_comum/practice/meter_result.dart';
import 'package:zywny_course_format/course_model.dart';

void main() {
  final meters = [
    const MeterResult(
      id: 'legato',
      value: 70,
      target: 85,
      passed: false,
      sentence: '7 de 10 ligações limpas; 3 borradas (c. 3).',
      measures: [2],
    ),
    const MeterResult(
      id: 'dynamics',
      value: double.nan,
      target: 80,
      sentence: 'seu teclado não manda a força da tecla',
    ),
  ];

  Future<int> pumpPanel(
    WidgetTester tester, {
    VoidCallback? onListenBack,
    bool playingBack = false,
    List<int>? seen,
  }) async {
    var listened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ExerciseResultPanel(
              result: RoundResult(
                hits: 95,
                total: 100,
                meters: {for (final m in meters) m.id: m},
              ),
              verdict: const PassVerdict(
                roundPassed: false,
                streak: 0,
                exercisePassed: false,
                reason: 'legato: 70% de 85%',
              ),
              onRetry: () {},
              onBack: () {},
              retryLabel: 'Tentar de novo',
              backLabel: 'Voltar à lição',
              onMeasure: (index) => seen?.add(index),
              meters: meters,
              pass: const PassCriteria(legato: 85, dynamics: true),
              onListenBack: onListenBack ?? () => listened++,
              playingBack: playingBack,
              onListenWritten: () {},
            ),
          ),
        ),
      ),
    );
    return listened;
  }

  testWidgets('um cartão por medidor pedido, com a meta e o número', (
    tester,
  ) async {
    await pumpPanel(tester);

    expect(find.byKey(const ValueKey('medidor-legato')), findsOneWidget);
    expect(find.byKey(const ValueKey('medidor-dynamics')), findsOneWidget);
    expect(find.text('legato'), findsOneWidget);
    expect(find.text('dinâmica'), findsOneWidget);
    expect(find.text('70%'), findsOneWidget);
    expect(find.text('mínimo 85%'), findsOneWidget);
    // Sem dado, o número é um traço e o medidor não reprova (ícone neutro).
    expect(find.text('—'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.remove_circle_outline), findsOneWidget);
    expect(find.text('seu teclado não manda a força da tecla'), findsOneWidget);
  });

  testWidgets('o compasso do medidor leva à página dele', (tester) async {
    final seen = <int>[];
    await pumpPanel(tester, seen: seen);

    await tester.tap(find.byKey(const ValueKey('legato-compasso-2')));
    await tester.pump();

    expect(seen, [2]);
  });

  testWidgets('"Ouvir o que toquei" chama a volta; tocando, vira "Parar"', (
    tester,
  ) async {
    final listened = await pumpPanel(tester);
    expect(listened, 0);

    await tester.tap(find.byKey(const ValueKey('ouvir-o-que-toquei')));
    await tester.pump();
    expect(find.text('Ouvir o que toquei'), findsOneWidget);

    await pumpPanel(tester, playingBack: true);
    expect(find.text('Parar'), findsOneWidget);
    expect(find.text('Ouvir o que toquei'), findsNothing);
  });

  testWidgets('sem medidor pedido, o resumo não tem cartão', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExerciseResultPanel(
            result: const RoundResult(hits: 9, total: 10),
            verdict: const PassVerdict(
              roundPassed: true,
              streak: 1,
              exercisePassed: true,
              reason: '90% (mínimo 90%)',
            ),
            onRetry: () {},
            onBack: () {},
            retryLabel: 'Outra',
            backLabel: 'Voltar',
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('ouvir-o-que-toquei')), findsNothing);
    expect(find.textContaining('medidor-'), findsNothing);
  });
}
