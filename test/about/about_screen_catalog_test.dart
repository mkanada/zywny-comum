import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/about/about_screen.dart';
import 'package:zywny_ui/zywny_ui.dart';

void main() {
  Future<void> abrirComSeteToques(
    WidgetTester tester, {
    required String version,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: AboutScreen(
          loadVersion: () async => version,
          openLicenses: (_, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      await tester.tap(find.byKey(kAboutCatalogTapKey));
      await tester.pump();
    }
    expect(find.byType(ZCatalogScreen), findsNothing);
    await tester.tap(find.byKey(kAboutCatalogTapKey));
    await tester.pumpAndSettle();
    expect(find.byType(ZCatalogScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Sobre o Zywny'), findsOneWidget);
  }

  // DS04: sete toques no cabeçalho do "Sobre" abrem o catálogo do design system.
  testWidgets('sete toques no cabeçalho abrem o catálogo', (tester) async {
    await abrirComSeteToques(tester, version: 'Versão 1.0.3 (4)');
  });

  testWidgets('os sete toques abrem o catálogo mesmo sem a versão', (
    tester,
  ) async {
    await abrirComSeteToques(tester, version: '');
  });

  // Arrastar a partir do cabeçalho rola na hora e não conta toque: o alvo
  // dos sete toques é um `Listener`, fora da arena de gestos.
  testWidgets('arrastar no cabeçalho rola e não conta toque', (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: AboutScreen(
          loadVersion: () async => 'Versão 1.0.3 (4)',
          openLicenses: (_, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rolagem = tester.state<ScrollableState>(find.byType(Scrollable).last);
    for (var i = 0; i < 7; i++) {
      await tester.timedDrag(
        find.byKey(kAboutCatalogTapKey),
        const Offset(0, -40),
        const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();
      rolagem.position.jumpTo(0);
      await tester.pump();
    }
    expect(find.byType(ZCatalogScreen), findsNothing);
    final gesto = await tester.startGesture(
      tester.getCenter(find.byKey(kAboutCatalogTapKey)),
    );
    await gesto.moveBy(const Offset(0, -10));
    await gesto.moveBy(const Offset(0, -10));
    await gesto.moveBy(const Offset(0, -10));
    await gesto.up();
    await tester.pumpAndSettle();
    expect(
      rolagem.position.pixels,
      greaterThan(25),
      reason: 'a rolagem acompanha o dedo desde o começo, sem esperar a folga',
    );
  });
}
