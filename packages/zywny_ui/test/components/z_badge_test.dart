import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

/// A caixa do selo (a de 48×48).
Container _caixa(WidgetTester tester) => tester.widget<Container>(
  find
      .descendant(of: find.byType(ZBadge), matching: find.byType(Container))
      .first,
);

/// O `BoxDecoration` da caixa do selo.
BoxDecoration _decoracao(WidgetTester tester) =>
    _caixa(tester).decoration! as BoxDecoration;

/// O `Text` do selo.
Text _texto(WidgetTester tester) => tester.widget<Text>(
  find.descendant(of: find.byType(ZBadge), matching: find.byType(Text)).first,
);

void main() {
  _parte1();
  _parte2();
}

void _parte1() {
  final c = ZywnyTokens.classic.colors;

  testWidgets('mede 48×48', (tester) async {
    await pumpZ(tester, const ZBadge(text: '7c'));
    expect(tester.getSize(find.byType(ZBadge)), const Size(48, 48));
  });

  testWidgets('strong: fundo accent, texto onAccent', (tester) async {
    await pumpZ(tester, const ZBadge(text: '7c', tone: ZBadgeTone.strong));
    expect(_decoracao(tester).color, c.accent);
    expect(_decoracao(tester).border, isNull);
    expect(_texto(tester).style!.color, c.onAccent);
  });

  testWidgets('soft: fundo accentSoft, texto accentDark', (tester) async {
    await pumpZ(tester, const ZBadge(text: '12b'));
    expect(_decoracao(tester).color, c.accentSoft);
    expect(_decoracao(tester).border, isNull);
    expect(_texto(tester).style!.color, c.accentDark);
  });

  testWidgets('neutral: fundo chip, borda borderSoft, texto inkCaption', (
    tester,
  ) async {
    await pumpZ(tester, const ZBadge(text: '—', tone: ZBadgeTone.neutral));
    expect(_decoracao(tester).color, c.chip);
    expect(_decoracao(tester).border, isNotNull);
    expect(_decoracao(tester).border!.top.color, c.borderSoft);
    expect(_texto(tester).style!.color, c.inkCaption);
  });

  testWidgets('outline: sem fundo, borda border, texto inkCaption', (
    tester,
  ) async {
    await pumpZ(tester, const ZBadge(text: '?', tone: ZBadgeTone.outline));
    final decoracao = _decoracao(tester);
    expect(decoracao.color, isNull);
    expect(decoracao.border, isNotNull);
    expect(decoracao.border!.top.color, c.border);
    expect(_texto(tester).style!.color, c.inkCaption);
  });
}

void _parte2() {
  testWidgets('golden: os quatro tons em linha', (tester) async {
    await pumpZ(
      tester,
      const Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ZBadge(text: '7c', tone: ZBadgeTone.strong),
          ZGap.horizontal(ZSpace.s),
          ZBadge(text: '12b'),
          ZGap.horizontal(ZSpace.s),
          ZBadge(text: '—', tone: ZBadgeTone.neutral),
          ZGap.horizontal(ZSpace.s),
          ZBadge(text: '?', tone: ZBadgeTone.outline),
        ],
      ),
      size: const Size(400, 120),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_badge.png'),
    );
  });
}
