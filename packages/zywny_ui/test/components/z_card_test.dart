import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

/// O `Material` de dentro do cartão.
Material _material(WidgetTester tester) => tester.widget<Material>(
  find
      .descendant(of: find.byType(ZCard), matching: find.byType(Material))
      .first,
);

/// O lado da forma do cartão.
BorderSide _lado(WidgetTester tester) =>
    (_material(tester).shape! as RoundedRectangleBorder).side;

void main() {
  _parte1();
  _parte2();
}

void _parte1() {
  testWidgets('plain: superfície, sem borda', (tester) async {
    await pumpZ(tester, const ZCard.plain(child: Text('conteúdo')));
    expect(_material(tester).color, ZywnyTokens.classic.colors.surface);
    expect(_lado(tester).style, BorderStyle.none);
  });

  testWidgets('outlined: superfície com a borda suave', (tester) async {
    await pumpZ(tester, const ZCard(child: Text('conteúdo')));
    final c = ZywnyTokens.classic.colors;
    expect(_material(tester).color, c.surface);
    expect(_lado(tester).color, c.borderSoft);
    expect(_lado(tester).style, BorderStyle.solid);
  });

  testWidgets('highlighted: accentSoft com borda accent', (tester) async {
    await pumpZ(tester, const ZCard.highlighted(child: Text('conteúdo')));
    final c = ZywnyTokens.classic.colors;
    expect(_material(tester).color, c.accentSoft);
    expect(_lado(tester).color, c.accent);
    expect(_lado(tester).style, BorderStyle.solid);
  });

  testWidgets('dashed: sem fundo e com a borda tracejada', (tester) async {
    await pumpZ(tester, const ZCard.dashed(child: Text('conteúdo')));
    final pinturas = tester.widgetList<CustomPaint>(
      find.descendant(
        of: find.byType(ZCard),
        matching: find.byType(CustomPaint),
      ),
    );
    expect(
      pinturas.any((pintura) => pintura.foregroundPainter != null),
      isTrue,
    );
  });

  testWidgets('o padding padrão é 16 em volta do filho', (tester) async {
    const chave = Key('filho');
    await pumpZ(tester, const ZCard(child: SizedBox(key: chave, height: 20)));
    final borda = tester.getTopLeft(find.byType(ZCard));
    final filho = tester.getTopLeft(find.byKey(chave));
    expect(filho.dx - borda.dx, 16);
    expect(filho.dy - borda.dy, 16);
  });
}

void _parte2() {
  testWidgets('com onTap, tocar chama o callback uma vez', (tester) async {
    var toques = 0;
    await pumpZ(
      tester,
      ZCard(
        onTap: () => toques++,
        child: const SizedBox(key: Key('filho'), height: 40),
      ),
    );
    expect(find.byType(InkWell), findsOneWidget);
    await tester.tap(find.byType(ZCard));
    expect(toques, 1);
  });

  testWidgets('sem onTap, o cartão não tem InkWell', (tester) async {
    await pumpZ(tester, const ZCard(child: Text('conteúdo')));
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('golden: as quatro variantes em coluna', (tester) async {
    await pumpZ(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZCard.plain(child: Text('ZCard.plain')),
          ZGap(ZSpace.m),
          ZCard(child: Text('ZCard.outlined')),
          ZGap(ZSpace.m),
          ZCard.highlighted(child: Text('ZCard.highlighted')),
          ZGap(ZSpace.m),
          ZCard.dashed(child: Text('ZCard.dashed')),
        ],
      ),
      size: const Size(400, 520),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_card.png'),
    );
  });
}
