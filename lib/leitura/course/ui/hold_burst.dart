// ND08: as partículas que saem da cabeça da nota quando o aluno segura até o fim
// da cápsula (ND00). Oito losangos pequenos, em direções fixas e sem sorteio:
// o desenho é o mesmo sempre, então os testes não dependem de semente.
//
// Como a cápsula, pinta **para fora** do retângulo da cabeça; por isso quem o
// põe na partitura não pode recortar (o `Stack` do overlay usa `Clip.none`).
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Quantos losangos saem da cabeça.
const int kHoldBurstCount = 8;

/// Quanto dura a explosão quando o passo fecha (ND08).
const Duration kHoldBurstDuration = Duration(milliseconds: 450);

/// Quão longe cada losango vai no fim da animação, em larguras de cabeça.
const double _travelHeads = 1.6;

/// A diagonal de um losango é este tanto da largura da cabeça.
const double _diagonalHeads = 0.35;

/// Um losango da explosão, no sistema de coordenadas do widget.
class HoldBurstPiece {
  const HoldBurstPiece({
    required this.center,
    required this.halfDiagonal,
    required this.alpha,
  });

  final Offset center;

  /// Metade da diagonal (os vértices ficam a essa distância do centro).
  final double halfDiagonal;

  /// Opacidade, de 0 a 1.
  final double alpha;
}

/// Os losangos da explosão de uma cabeça [head] no instante [t] (0 a 1 da
/// animação). Separado do pintor para ser testado sem pintar: em 0 os oito
/// estão no centro da cabeça, e em 1 a opacidade é zero.
List<HoldBurstPiece> holdBurstPieces(Rect head, double t) {
  final progress = t.clamp(0.0, 1.0);
  final distance = progress * _travelHeads * head.width;
  final halfDiagonal = _diagonalHeads * head.width / 2;
  return [
    for (var k = 0; k < kHoldBurstCount; k++)
      HoldBurstPiece(
        center:
            head.center +
            Offset(
                  math.cos(2 * math.pi * k / kHoldBurstCount),
                  math.sin(2 * math.pi * k / kHoldBurstCount),
                ) *
                distance,
        halfDiagonal: halfDiagonal,
        alpha: 1 - progress,
      ),
  ];
}

/// Desenha a explosão. O construtor passa [animation] como `repaint`: cada
/// quadro repinta só ela.
class HoldBurstPainter extends CustomPainter {
  HoldBurstPainter({
    required this.head,
    required this.color,
    required this.animation,
  }) : super(repaint: animation);

  /// O retângulo da cabeça, no sistema de coordenadas do widget.
  final Rect head;

  /// A cor dos losangos (a de "certa", no uso do ND08).
  final Color color;

  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    for (final piece in holdBurstPieces(head, animation.value)) {
      if (piece.alpha <= 0) continue;
      final c = piece.center;
      final h = piece.halfDiagonal;
      final path = Path()
        ..moveTo(c.dx, c.dy - h)
        ..lineTo(c.dx + h, c.dy)
        ..lineTo(c.dx, c.dy + h)
        ..lineTo(c.dx - h, c.dy)
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = color.withValues(alpha: piece.alpha),
      );
    }
  }

  @override
  bool shouldRepaint(HoldBurstPainter old) =>
      old.head != head || old.color != color || old.animation != animation;
}

/// A explosão como widget. Não tem tamanho próprio: ocupa o `Positioned` da
/// nota, e o [head] é o retângulo da cabeça no sistema dele.
class HoldBurst extends StatelessWidget {
  const HoldBurst({
    super.key,
    required this.head,
    required this.color,
    required this.animation,
  });

  final Rect head;
  final Color color;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: HoldBurstPainter(head: head, color: color, animation: animation),
    );
  }
}
