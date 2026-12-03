import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

/// A caixa de fora da pastilha (a que tem raio e borda).
Container _caixa(WidgetTester tester) => tester.widget<Container>(
  find
      .descendant(of: find.byType(ZPill), matching: find.byType(Container))
      .first,
);

/// O `BoxDecoration` da caixa de fora.
BoxDecoration _decoracao(WidgetTester tester) =>
    _caixa(tester).decoration! as BoxDecoration;

/// O `Text` da pastilha.
Text _texto(WidgetTester tester) => tester.widget<Text>(
  find.descendant(of: find.byType(ZPill), matching: find.byType(Text)).first,
);

/// O ponto de 8 (a caixa redonda de dentro).
Finder _ponto() => find.byWidgetPredicate(
  (widget) =>
      widget is Container &&
      widget.decoration is BoxDecoration &&
      (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
);

void main() {
  final c = ZywnyTokens.classic.colors;

  for (final tom in ZTone.values) {
    testWidgets('$tom: fundo e texto da tabela de tons', (tester) async {
      await pumpZ(tester, ZPill(label: 'situação', tone: tom));
      final cores = zToneColors(c, tom);
      expect(_decoracao(tester).color, cores.background);
      expect(_texto(tester).style!.color, cores.text);
    });
  }

  testWidgets('com icon, aparece o ícone e não o ponto', (tester) async {
    await pumpZ(tester, const ZPill(label: 'conectado', icon: Icons.bluetooth));
    expect(find.byIcon(Icons.bluetooth), findsOneWidget);
    expect(_ponto(), findsNothing);
  });

  testWidgets('sem icon, aparece o ponto', (tester) async {
    await pumpZ(tester, const ZPill(label: 'conectado'));
    expect(_ponto(), findsOneWidget);
  });

  testWidgets('golden: os cinco tons e um com ícone', (tester) async {
    await pumpZ(
      tester,
      const Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ZPill(label: 'neutra'),
          ZPill(label: 'do app', tone: ZTone.accent),
          ZPill(label: 'feito', tone: ZTone.good),
          ZPill(label: 'pendente', tone: ZTone.warning),
          ZPill(label: 'erro', tone: ZTone.bad),
          ZPill(label: 'conectado', icon: Icons.bluetooth),
        ],
      ),
      size: const Size(400, 260),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_pill.png'),
    );
  });
}
