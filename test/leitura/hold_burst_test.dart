// ND08 — `test/leitura/hold_burst_test.dart`: as partículas de quando a cápsula enche.
// A conta (os losangos em cada instante) é testada sem pintar; o widget só
// precisa pintar nas duas pontas da animação sem erro.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/ui/hold_burst.dart';

void main() {
  const head = Rect.fromLTWH(10, 20, 10, 8);

  test('com a animação em 0, os oito losangos estão no centro da cabeça', () {
    final pieces = holdBurstPieces(head, 0);
    expect(pieces, hasLength(kHoldBurstCount));
    for (final piece in pieces) {
      expect(piece.center, head.center);
      expect(piece.alpha, 1);
    }
  });

  test('em 1 não sobra opacidade e os losangos andaram 1,6 cabeça', () {
    final pieces = holdBurstPieces(head, 1);
    for (final piece in pieces) {
      expect(piece.alpha, 0);
      expect(
        (piece.center - head.center).distance,
        closeTo(1.6 * head.width, 1e-9),
      );
    }
  });

  test('no meio, os oito saem em direções diferentes (de 45 em 45 graus)', () {
    final centers = {
      for (final piece in holdBurstPieces(head, 0.5))
        (
          piece.center.dx.toStringAsFixed(6),
          piece.center.dy.toStringAsFixed(6),
        ),
    };
    expect(centers, hasLength(kHoldBurstCount));
  });

  testWidgets('o widget pinta no começo e no fim da animação sem erro', (
    tester,
  ) async {
    final controller = AnimationController(
      vsync: tester,
      duration: kHoldBurstDuration,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: HoldBurst(
              head: const Rect.fromLTWH(80, 80, 20, 16),
              color: Colors.green,
              animation: controller,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(HoldBurst), findsOneWidget);
    controller.forward();
    await tester.pumpAndSettle();
    expect(controller.isCompleted, isTrue);
    expect(tester.takeException(), isNull);
  });
}
