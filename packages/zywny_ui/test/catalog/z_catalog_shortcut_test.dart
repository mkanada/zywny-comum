import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

/// O app de mentira com o atalho no `builder:` do `MaterialApp`.
Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      builder: (context, child) => ZCatalogShortcut(child: child!),
      home: const Scaffold(body: Focus(autofocus: true, child: Text('casa'))),
    ),
  );
  await tester.pumpAndSettle();
}

/// Manda Ctrl+Shift+D pelo teclado.
Future<void> _atalho(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Ctrl+Shift+D abre o catálogo e o voltar volta a casa', (
    tester,
  ) async {
    await _pump(tester);
    await _atalho(tester);
    expect(find.byType(ZCatalogScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('casa'), findsOneWidget);
    expect(find.byType(ZCatalogScreen), findsNothing);
  });

  testWidgets('Ctrl+D sem Shift não abre o catálogo', (tester) async {
    await _pump(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(ZCatalogScreen), findsNothing);
  });

  testWidgets('openZCatalogBelow sem Navigator abaixo não lança', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openZCatalogBelow(context),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
