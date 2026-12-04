import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

/// A caixa do aviso.
Container _caixa(WidgetTester tester) => tester.widget<Container>(
  find
      .descendant(of: find.byType(ZBanner), matching: find.byType(Container))
      .first,
);

/// O `BoxDecoration` da caixa do aviso.
BoxDecoration _decoracao(WidgetTester tester) =>
    _caixa(tester).decoration! as BoxDecoration;

void main() {
  _parte1();
  _parte2();
  _parte3();
}

void _parte1() {
  final c = ZywnyTokens.classic.colors;

  testWidgets('info: ícone info_outline e borda accent', (tester) async {
    await pumpZ(tester, const ZBanner(message: 'Rascunho salvo.'));
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
    expect(_decoracao(tester).border!.top.color, c.accent);
    expect(_decoracao(tester).color, c.accentSoft);
  });

  testWidgets('warning: ícone warning_amber_rounded e borda okTint', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const ZBanner(
        message: 'O teclado desconectou.',
        tone: ZBannerTone.warning,
      ),
    );
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(_decoracao(tester).border!.top.color, c.okTint);
  });

  testWidgets('error: ícone error_outline e borda badTint', (tester) async {
    await pumpZ(
      tester,
      const ZBanner(message: 'Não abriu.', tone: ZBannerTone.error),
    );
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(_decoracao(tester).border!.top.color, c.badTint);
  });

  testWidgets('só actionLabel, sem onAction: nenhum TextButton', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const ZBanner(message: 'O teclado desconectou.', actionLabel: 'Conectar'),
    );
    expect(find.byType(TextButton), findsNothing);
  });
}

void _parte2() {
  testWidgets('actionLabel e onAction: tocar chama onAction uma vez', (
    tester,
  ) async {
    var toques = 0;
    await pumpZ(
      tester,
      ZBanner(
        message: 'O teclado desconectou.',
        actionLabel: 'Conectar',
        onAction: () => toques++,
      ),
    );
    expect(find.text('Conectar'), findsOneWidget);
    await tester.tap(find.text('Conectar'));
    await tester.pump();
    expect(toques, 1);
  });

  testWidgets('é região viva', (tester) async {
    await pumpZ(tester, const ZBanner(message: 'Rascunho salvo.'));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.liveRegion == true,
      ),
      findsOneWidget,
    );
  });
}

void _parte3() {
  testWidgets('golden: os três tons', (tester) async {
    await pumpZ(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZBanner(message: 'Rascunho salvo neste aparelho.'),
          ZGap(ZSpace.s),
          ZBanner(
            message: 'O teclado desconectou.',
            tone: ZBannerTone.warning,
            actionLabel: 'Conectar',
            onAction: _nada,
          ),
          ZGap(ZSpace.s),
          ZBanner(
            message: 'Não deu para abrir o arquivo.',
            tone: ZBannerTone.error,
          ),
        ],
      ),
      size: const Size(400, 300),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_banner.png'),
    );
  });
}

/// A ação vazia do golden: só desenha o botão.
void _nada() {}
