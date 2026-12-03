import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

void main() {
  testWidgets('mostra o valor e o rótulo', (tester) async {
    await pumpZ(tester, const ZStatTile(value: '12', label: 'minutos hoje'));
    expect(find.text('12'), findsOneWidget);
    expect(find.text('minutos hoje'), findsOneWidget);
  });

  testWidgets('o valor usa text.display', (tester) async {
    await pumpZ(tester, const ZStatTile(value: '12', label: 'minutos hoje'));
    final valor = tester.widget<Text>(find.text('12'));
    expect(valor.style, ZywnyTokens.classic.text.display);
  });

  testWidgets('a semântica é uma só: "12 minutos hoje"', (tester) async {
    final semantica = tester.ensureSemantics();
    await pumpZ(tester, const ZStatTile(value: '12', label: 'minutos hoje'));
    expect(find.bySemanticsLabel('12 minutos hoje'), findsOneWidget);
    semantica.dispose();
  });

  testWidgets('golden: dois números lado a lado', (tester) async {
    await pumpZ(
      tester,
      const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ZStatTile(
              value: '12',
              label: 'minutos hoje',
              icon: Icons.timer_outlined,
            ),
          ),
          ZGap.horizontal(ZSpace.m),
          Expanded(
            child: ZStatTile(value: '3 de 5', label: 'rodadas limpas'),
          ),
        ],
      ),
      size: const Size(400, 200),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_stat_tile.png'),
    );
  });
}
