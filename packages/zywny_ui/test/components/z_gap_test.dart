import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

/// Uma caixa de 40×20 na cor de destaque suave, para o golden.
Widget _caixa() =>
    Container(width: 40, height: 20, color: ZClassicPalette.accentSoft);

void main() {
  _parte1();
  _parte2();
}

void _parte1() {
  testWidgets('ZGap(ZSpace.m) numa Column tem altura 12 e largura 0', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [ZGap(ZSpace.m)],
      ),
    );
    expect(tester.getSize(find.byType(ZGap)), const Size(0, 12));
  });

  testWidgets('ZGap.horizontal(ZSpace.l) numa Row tem largura 16', (
    tester,
  ) async {
    await pumpZ(
      tester,
      const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [ZGap.horizontal(ZSpace.l)],
      ),
    );
    expect(tester.getSize(find.byType(ZGap)), const Size(16, 0));
  });

  for (final step in ZSpace.values) {
    testWidgets('ZGap($step) usa o degrau da escala clássica', (tester) async {
      await pumpZ(
        tester,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [ZGap(step)],
        ),
      );
      final v = ZywnySpace.classic.of(step);
      expect(tester.getSize(find.byType(ZGap)), Size(0, v));
    });
  }
}

void _parte2() {
  testWidgets('golden: os degraus xs, m e xl entre caixas', (tester) async {
    await pumpZ(
      tester,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _caixa(),
          const ZGap(ZSpace.xs),
          _caixa(),
          const ZGap(ZSpace.m),
          _caixa(),
          const ZGap(ZSpace.xl),
          _caixa(),
        ],
      ),
      size: const Size(200, 200),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_gap.png'),
    );
  });
}
