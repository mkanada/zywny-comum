// EX22 — a linha "Para a próxima" no painel do resultado: aparece quando a
// origem a dá, e some quando não há rodada do reforço daquele compasso.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_round.dart';
import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';
import 'package:zywny_comum/leitura/course/ui/exercise_widgets.dart';

const _line =
    'Para a próxima: comece a ♩ 64, o andamento em que o compasso 5 saiu limpo';

Future<void> _pump(WidgetTester tester, String? startLine) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: ExerciseResultPanel(
            result: const RoundResult(
              hits: 9,
              total: 10,
              tempo: 64,
              measureErrors: {4: 2},
            ),
            verdict: const PassVerdict(
              roundPassed: false,
              streak: 0,
              exercisePassed: false,
              reason: '♩ 64 de meta 96',
            ),
            startLine: startLine,
            retryLabel: 'Outra rodada',
            backLabel: 'Voltar',
            onRetry: () {},
            onBack: () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('a linha aparece no resumo quando a origem a dá', (tester) async {
    await _pump(tester, _line);
    expect(find.text(_line), findsOneWidget);
  });

  testWidgets('sem a linha (sem rodada do reforço), o resumo não a mostra', (
    tester,
  ) async {
    await _pump(tester, null);
    expect(find.textContaining('Para a próxima'), findsNothing);
    expect(find.text('♩ 64 de meta 96'), findsOneWidget);
  });
}
