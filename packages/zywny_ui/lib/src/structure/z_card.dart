import 'package:flutter/material.dart';

import '../tokens/zywny_tokens.dart';

/// O traço da borda tracejada.
const double _dash = 6;

/// O vão entre dois traços da borda tracejada.
const double _gap = 4;

/// O jeito do cartão (DS00): até quatro.
enum ZCardVariant {
  /// Fundo branco, sem borda.
  plain,

  /// Fundo branco com a borda suave (o cartão mais comum dos apps).
  outlined,

  /// Destaque: fundo azul-claro (`accentSoft`) com borda `accent`.
  highlighted,

  /// Lugar vazio: sem fundo, borda tracejada (`border`).
  dashed,
}

/// O cartão do app. Com [onTap], o cartão inteiro é tocável (tinta recortada no
/// raio).
class ZCard extends StatelessWidget {
  /// O cartão na variante indicada ([ZCardVariant.outlined] se omitida).
  const ZCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.variant = ZCardVariant.outlined,
  });

  /// O cartão sem borda.
  const ZCard.plain({super.key, required this.child, this.onTap, this.padding})
    : variant = ZCardVariant.plain;

  /// O cartão de destaque.
  const ZCard.highlighted({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
  }) : variant = ZCardVariant.highlighted;

  /// O cartão de lugar vazio, com a borda tracejada.
  const ZCard.dashed({super.key, required this.child, this.onTap, this.padding})
    : variant = ZCardVariant.dashed;

  /// O conteúdo do cartão.
  final Widget child;

  /// O toque no cartão inteiro; `null` deixa o cartão sem toque.
  final VoidCallback? onTap;

  /// O recuo de dentro; `null` usa `space.l` (16) em volta.
  final EdgeInsetsGeometry? padding;

  /// O jeito do cartão.
  final ZCardVariant variant;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    final (color, side) = switch (variant) {
      ZCardVariant.plain => (c.surface, BorderSide.none),
      ZCardVariant.outlined => (c.surface, BorderSide(color: c.borderSoft)),
      ZCardVariant.highlighted => (c.accentSoft, BorderSide(color: c.accent)),
      ZCardVariant.dashed => (Colors.transparent, BorderSide.none),
    };
    final conteudo = Padding(
      padding: padding ?? EdgeInsets.all(t.space.l),
      child: child,
    );
    final material = Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.radius.l),
        side: side,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? conteudo : InkWell(onTap: onTap, child: conteudo),
    );
    if (variant != ZCardVariant.dashed) {
      return material;
    }
    return CustomPaint(
      foregroundPainter: _DashedBorderPainter(
        color: c.border,
        radius: t.radius.l,
      ),
      child: material,
    );
  }
}

/// A borda tracejada da variante `dashed`: recebe a cor e o raio prontos, sem
/// ler o tema.
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  /// A cor dos traços.
  final Color color;

  /// O raio dos cantos.
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + _dash), paint);
        d += _dash + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
