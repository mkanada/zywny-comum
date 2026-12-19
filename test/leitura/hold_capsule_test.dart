// ND06: a cápsula do modo "notas com duração" (ND00), sem partitura. Testa a
// conta do tamanho, o retângulo, o pintor (com o matcher `paints`) e que o
// enchimento repinta sem reconstruir o pai.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/ui/hold_capsule.dart';
import 'package:zywny_comum/practice/practice_colors.dart';

const _outline = Color(0xFF333333);

void main() {
  group('holdCapsuleLength', () {
    test('a semínima tem 2,5 cabeças', () {
      expect(holdCapsuleLength(headWidth: 10, quarters: 1), 25);
    });

    test('a mínima tem 4 cabeças', () {
      expect(holdCapsuleLength(headWidth: 10, quarters: 2), 40);
    });

    test('a semibreve tem 7 cabeças', () {
      expect(holdCapsuleLength(headWidth: 10, quarters: 4), 70);
    });

    test('o teto de 7 cabeças vale também para 8 semínimas', () {
      expect(holdCapsuleLength(headWidth: 10, quarters: 8), 70);
    });
  });

  group('holdCapsuleRect', () {
    test('começa antes do centro da cabeça e centrada na altura dela', () {
      final rect = holdCapsuleRect(Rect.fromLTWH(10, 20, 10, 8), 25);
      // Os valores de referência do ND06 são de ponto flutuante (19,2 e 9,6):
      // compara com tolerância, não com igualdade exata.
      expect(rect.left, closeTo(9, 1e-9));
      expect(rect.top, closeTo(19.2, 1e-9));
      expect(rect.width, closeTo(25, 1e-9));
      expect(rect.height, closeTo(9.6, 1e-9));
    });
  });

  group('HoldCapsulePainter', () {
    final head = Rect.fromLTWH(10, 20, 10, 8);

    // O matcher `paints` lê o que o pintor desenha quando ele roda dentro de um
    // `CustomPaint` (não aceita o `CustomPainter` solto).
    Future<void> pumpPainter(WidgetTester tester, double value) =>
        tester.pumpWidget(
          Center(
            child: SizedBox(
              width: 200,
              height: 100,
              child: CustomPaint(
                painter: HoldCapsulePainter(
                  head: head,
                  length: 25,
                  fill: () => value,
                  fillColor: kPracticeCorrectColor,
                  outlineColor: _outline,
                  repaint: ValueNotifier<double>(value),
                ),
              ),
            ),
          ),
        );

    testWidgets('com enchimento 0 pinta só o contorno', (tester) async {
      await pumpPainter(tester, 0);
      expect(
        find.byType(CustomPaint),
        paints..rrect(style: PaintingStyle.stroke),
      );
      expect(find.byType(CustomPaint), isNot(paints..clipRect()));
      expect(
        find.byType(CustomPaint),
        isNot(paints..rrect(style: PaintingStyle.fill)),
      );
    });

    testWidgets(
      'com enchimento 0,5 pinta o contorno e um enchimento na metade',
      (tester) async {
        await pumpPainter(tester, 0.5);
        final rect = holdCapsuleRect(head, 25);
        final filled = Rect.fromLTRB(
          rect.left,
          rect.top,
          rect.left + 0.5 * rect.width,
          rect.bottom,
        );
        expect(
          find.byType(CustomPaint),
          paints
            ..clipRect(rect: filled)
            ..rrect(
              style: PaintingStyle.fill,
              color: kPracticeCorrectColor.withValues(alpha: 0.6),
            )
            ..rrect(style: PaintingStyle.stroke, color: _outline),
        );
      },
    );
  });

  testWidgets('mudar o enchimento repinta a cápsula sem reconstruir o pai', (
    tester,
  ) async {
    final fill = ValueNotifier<double>(0);
    var builds = 0;
    final head = Rect.fromLTWH(10, 20, 10, 8);

    await tester.pumpWidget(
      Builder(
        builder: (context) {
          builds++;
          return Center(
            child: SizedBox(
              width: 200,
              height: 100,
              child: HoldCapsule(
                head: head,
                length: 25,
                fill: () => fill.value,
                repaint: fill,
                fillColor: kPracticeCorrectColor,
                outlineColor: _outline,
              ),
            ),
          );
        },
      ),
    );
    expect(builds, 1);

    fill.value = 0.5;
    await tester.pump();

    // O pai não foi reconstruído: só o pintor da cápsula foi refeito.
    expect(builds, 1);
    expect(
      find.byType(CustomPaint),
      paints
        ..clipRect()
        ..rrect(style: PaintingStyle.fill),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cápsula dentro de uma caixa pequena não dá erro de layout', (
    tester,
  ) async {
    await tester.pumpWidget(
      Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: HoldCapsule(
            head: Rect.fromLTWH(5, 5, 10, 8),
            length: 25,
            fill: () => 0.3,
            repaint: ValueNotifier<double>(0.3),
            fillColor: kPracticeCorrectColor,
            outlineColor: _outline,
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(HoldCapsule), findsOneWidget);
  });
}
