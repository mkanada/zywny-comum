import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

/// Um botão que abre o aviso, para o toque da pessoa.
Widget _tela({String? actionLabel, VoidCallback? onAction}) => Builder(
  builder: (context) => FilledButton(
    onPressed: () => showZSnack(
      context,
      'Música acrescentada.',
      actionLabel: actionLabel,
      onAction: onAction,
    ),
    child: const Text('Mostrar'),
  ),
);

void main() {
  _parte1();
  _parte2();
  _parte3();
}

void _parte1() {
  testWidgets('o texto aparece depois do toque e o aviso é flutuante', (
    tester,
  ) async {
    await pumpZ(tester, _tela());
    await tester.tap(find.text('Mostrar'));
    await tester.pump();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Música acrescentada.'), findsOneWidget);
    final tema = Theme.of(tester.element(find.byType(SnackBar)));
    expect(tema.snackBarTheme.behavior, SnackBarBehavior.floating);
  });

  testWidgets('chamar duas vezes deixa só a última à vista', (tester) async {
    var vezes = 0;
    await pumpZ(
      tester,
      Builder(
        builder: (context) => FilledButton(
          onPressed: () => showZSnack(
            context,
            vezes++ == 0 ? 'Música acrescentada.' : 'Música apagada.',
          ),
          child: const Text('Mostrar'),
        ),
      ),
    );
    await tester.tap(find.text('Mostrar'));
    await tester.pumpAndSettle();
    expect(find.text('Música acrescentada.'), findsOneWidget);
    await tester.tap(find.text('Mostrar'));
    await tester.pumpAndSettle();
    expect(find.text('Música acrescentada.'), findsNothing);
    expect(find.text('Música apagada.'), findsOneWidget);
  });
}

void _parte2() {
  testWidgets(
    'com actionLabel e onAction, tocar em Desfazer chama o callback',
    (tester) async {
      var toques = 0;
      await pumpZ(
        tester,
        _tela(actionLabel: 'Desfazer', onAction: () => toques++),
      );
      await tester.tap(find.text('Mostrar'));
      await tester.pumpAndSettle();
      expect(find.text('Desfazer'), findsOneWidget);
      await tester.tap(find.text('Desfazer'));
      await tester.pump();
      expect(toques, 1);
    },
  );

  testWidgets('só actionLabel, sem onAction: nenhum SnackBarAction', (
    tester,
  ) async {
    await pumpZ(tester, _tela(actionLabel: 'Desfazer'));
    await tester.tap(find.text('Mostrar'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBarAction), findsNothing);
  });
}

void _parte3() {
  testWidgets('golden: a mensagem com a ação Desfazer', (tester) async {
    // O `contentTextStyle` do tema não tem família (no aparelho vale a fonte
    // do sistema). No teste, sem família, o Ahem desenha quadrados: o golden
    // usa a Roboto que o `flutter_test_config` carrega, sem tocar no tema.
    tester.view.physicalSize = const Size(400, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tema = buildAppTheme();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tema.copyWith(
          snackBarTheme: tema.snackBarTheme.copyWith(
            contentTextStyle: tema.snackBarTheme.contentTextStyle!.copyWith(
              fontFamily: 'Roboto',
            ),
          ),
        ),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: _tela(actionLabel: 'Desfazer', onAction: _nada),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Mostrar'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_snack.png'),
    );
  });
}

/// A ação vazia do golden: só desenha o botão.
void _nada() {}
