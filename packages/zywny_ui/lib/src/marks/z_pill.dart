import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';
import 'z_tone.dart';

/// A pastilha de situação: "conectado", "em teste", "feito", "erro". No lugar
/// de `PhoneStatusPill`, `MidiStatusPill`, `TrailTitleChip`… (a migração é do
/// DS07+).
class ZPill extends StatelessWidget {
  /// A pastilha com o rótulo e o tom indicados.
  const ZPill({
    super.key,
    required this.label,
    this.tone = ZTone.neutral,
    this.icon,
  });

  /// O texto da pastilha.
  final String label;

  /// O tom da situação.
  final ZTone tone;

  /// Um ícone no lugar do ponto; `null` mostra o ponto de 8.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final cores = zToneColors(t.colors, tone);
    final icone = icon;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space.m,
        vertical: t.space.xs,
      ),
      decoration: BoxDecoration(
        color: cores.background,
        borderRadius: BorderRadius.circular(t.radius.pill),
        border: Border.all(color: cores.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null)
            Icon(icone, size: t.space.l, color: cores.dot)
          else
            Container(
              width: t.space.s,
              height: t.space.s,
              decoration: BoxDecoration(
                color: cores.dot,
                shape: BoxShape.circle,
              ),
            ),
          ZGap.horizontal(ZSpace.xs),
          // Com a fonte grande num telefone o rótulo quebra em vez de estourar.
          Flexible(
            child: Text(label, style: t.text.label.copyWith(color: cores.text)),
          ),
        ],
      ),
    );
  }
}
