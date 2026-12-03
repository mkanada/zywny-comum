import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';

/// Um número grande com o rótulo: os minutos de hoje, as rodadas limpas.
class ZStatTile extends StatelessWidget {
  /// A peça com o valor, o rótulo e o ícone opcional.
  const ZStatTile({
    super.key,
    required this.value,
    required this.label,
    this.icon,
  });

  /// O número já formatado ("12", "3 de 5").
  final String value;

  /// O que o número conta ("minutos hoje").
  final String label;

  /// O ícone acima do número; `null` não mostra ícone.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    final icone = icon;
    return Semantics(
      label: '$value $label',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.all(t.space.l),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(t.radius.l),
          border: Border.all(color: c.borderSoft),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icone != null) ...[
              Icon(icone, size: t.space.xl, color: c.accent),
              const ZGap(ZSpace.xs),
            ],
            Text(value, style: t.text.display),
            Text(label, style: t.text.caption),
          ],
        ),
      ),
    );
  }
}
