// ND06: a cápsula do modo "notas com duração" (ND00). É a cápsula do Duolingo
// ao lado da cabeça de uma nota: o contorno fica sempre à vista e o enchimento
// cresce da esquerda para a direita enquanto o aluno segura a tecla.
//
// Este arquivo não sabe nada da partitura nem do controlador: o retângulo da
// cabeça chega pronto (o ND07 o tira do `score_bridge`) e o enchimento é um
// `ValueListenable` de 0 a 1 (o ND07 o liga à posição do agendador). Assim o
// enchimento repinta só a cápsula, sem reconstruir a partitura.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Quanto a cápsula cresce por semínima (em cabeças de nota). A semínima tem
/// 2,5 cabeças; a mínima, 4; a semibreve, 7 (o teto).
const double _headsPerQuarter = 1.5;

/// A cápsula não passa de sete cabeças: sem o teto, a semibreve cobriria a
/// nota seguinte na partitura.
const double _maxHeads = 7;

/// O tamanho da cápsula, em pixels. A duração aparece no tamanho: a nota longa
/// tem a cápsula maior, então o aluno vê quanto ela dura antes de segurar.
///
/// [quarters] é a duração da nota em semínimas (1 para a semínima, 2 para a
/// mínima, 4 para a semibreve).
double holdCapsuleLength({
  required double headWidth,
  required double quarters,
}) {
  final heads = math.min(1 + _headsPerQuarter * quarters, _maxHeads);
  return headWidth * heads;
}

/// O retângulo da cápsula, dado o retângulo da cabeça. A cabeça fica dentro do
/// começo da cápsula (como no Duolingo): a cápsula começa um pouco antes do
/// centro da cabeça e tem a altura da cabeça com folga.
Rect holdCapsuleRect(Rect head, double length) {
  final center = head.center;
  final height = head.height * 1.2;
  return Rect.fromLTWH(
    center.dx - 0.6 * head.width,
    center.dy - height / 2,
    length,
    height,
  );
}

/// Desenha a cápsula: o contorno sempre, e o enchimento até `fill()` (de 0 a 1).
///
/// O enchimento vem do estado do Cubit ([HoldCapsuleCubit]): o pintor o lê ao
/// desenhar, e [repaint] (um `BlocRepaint` do Cubit) avisa a cada mudança. Assim
/// cada tique repinta só este pintor, sem refazer o widget nem a partitura.
class HoldCapsulePainter extends CustomPainter {
  HoldCapsulePainter({
    required this.head,
    required this.length,
    required this.fill,
    required this.fillColor,
    required this.outlineColor,
    required Listenable repaint,
  }) : super(repaint: repaint);

  /// O retângulo da cabeça, no sistema de coordenadas do widget.
  final Rect head;

  /// A largura da cápsula (vem de [holdCapsuleLength]).
  final double length;

  /// Quanto da cápsula está cheio, de 0 (vazia) a 1 (cheia), lido ao desenhar.
  final double Function() fill;

  /// A cor do enchimento (a de "certa", no uso do ND07).
  final Color fillColor;

  /// A cor do contorno.
  final Color outlineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = holdCapsuleRect(head, length);
    // Raio igual à metade da altura: as pontas ficam redondas, como a cápsula.
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    );

    final value = fill().clamp(0.0, 1.0);
    if (value > 0) {
      // O enchimento é o mesmo retângulo redondo, cortado à esquerda do ponto
      // que a barra atingiu. O corte é reto, para o aluno ver a linha avançar.
      final filled = Rect.fromLTRB(
        rect.left,
        rect.top,
        rect.left + value * rect.width,
        rect.bottom,
      );
      canvas.save();
      canvas.clipRect(filled);
      canvas.drawRRect(
        rrect,
        Paint()..color = fillColor.withValues(alpha: 0.6),
      );
      canvas.restore();
    }

    // O contorno é desenhado por último, por cima do enchimento, para que a
    // borda continue visível mesmo com a cápsula cheia.
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = head.height * 0.12
        ..color = outlineColor,
    );
  }

  @override
  bool shouldRepaint(HoldCapsulePainter old) =>
      old.head != head ||
      old.length != length ||
      old.fill != fill ||
      old.fillColor != fillColor ||
      old.outlineColor != outlineColor;
}

/// A cápsula como widget. Não tem tamanho próprio: ocupa o `Positioned` (ou o
/// retângulo da nota, pelo `overlayBuilder` da partitura) e pinta **para fora**
/// dele, à direita, porque o `CustomPaint` não recorta. O [head] é o retângulo
/// da cabeça no sistema do widget. [fill] lê o enchimento e [repaint] avisa
/// quando ele muda (ver [HoldCapsulePainter]).
class HoldCapsule extends StatelessWidget {
  const HoldCapsule({
    super.key,
    required this.head,
    required this.length,
    required this.fill,
    required this.repaint,
    required this.fillColor,
    required this.outlineColor,
  });

  final Rect head;
  final double length;
  final double Function() fill;
  final Listenable repaint;
  final Color fillColor;
  final Color outlineColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: HoldCapsulePainter(
        head: head,
        length: length,
        fill: fill,
        fillColor: fillColor,
        outlineColor: outlineColor,
        repaint: repaint,
      ),
    );
  }
}
