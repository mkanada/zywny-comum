import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../marks/z_tone.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';

/// O tom do aviso fixo (até três).
enum ZBannerTone {
  /// Informação (`accent`).
  info,

  /// Atenção (`ok`).
  warning,

  /// Erro (`bad`).
  error,
}

/// Um aviso fixo na tela (não some sozinho): "Rascunho com 2 problemas",
/// "O teclado desconectou". No lugar de `DraftBanner` e `ShiftBanner` (a
/// migração é do DS07+).
/// Para mensagem que some sozinha, use `showZSnack`.
class ZBanner extends StatelessWidget {
  /// O aviso com a mensagem e o tom indicados.
  const ZBanner({
    super.key,
    required this.message,
    this.tone = ZBannerTone.info,
    this.actionLabel,
    this.onAction,
  });

  /// O texto do aviso.
  final String message;

  /// O tom do aviso.
  final ZBannerTone tone;

  /// O texto do botão; o botão só aparece com [actionLabel] **e** [onAction].
  final String? actionLabel;

  /// O que fazer ao tocar no botão.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    final tom = zToneColors(c, switch (tone) {
      ZBannerTone.info => ZTone.accent,
      ZBannerTone.warning => ZTone.warning,
      ZBannerTone.error => ZTone.bad,
    });
    final rotulo = actionLabel;
    final acao = onAction;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          t.space.l,
          t.space.m,
          t.space.s,
          t.space.m,
        ),
        decoration: BoxDecoration(
          color: tom.background,
          borderRadius: BorderRadius.circular(t.radius.m),
          border: Border.all(color: tom.border),
        ),
        child: Row(
          children: [
            Icon(_icone(tone), color: tom.dot, size: t.space.xl),
            ZGap.horizontal(ZSpace.m),
            Expanded(child: Text(message, style: t.text.body)),
            if (rotulo != null && acao != null)
              TextButton(onPressed: acao, child: Text(rotulo)),
          ],
        ),
      ),
    );
  }
}

/// O ícone de cada tom.
IconData _icone(ZBannerTone tone) => switch (tone) {
  ZBannerTone.info => Icons.info_outline,
  ZBannerTone.warning => Icons.warning_amber_rounded,
  ZBannerTone.error => Icons.error_outline,
};
