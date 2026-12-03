import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';

/// A lista vazia: o ícone, a frase e, se houver, a ação ("Ainda não há
/// músicas. Acrescentar uma pasta").
class ZEmptyState extends StatelessWidget {
  /// O estado vazio com o ícone e a frase indicados.
  const ZEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  /// O ícone que ilustra o vazio.
  final IconData icon;

  /// A frase do vazio.
  final String message;

  /// O texto do botão; o botão só aparece com [actionLabel] **e** [onAction].
  final String? actionLabel;

  /// O que fazer ao tocar no botão.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    final rotulo = actionLabel;
    final acao = onAction;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(t.space.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: t.space.xxl + t.space.l, color: c.inkCaption),
            ZGap(ZSpace.m),
            Text(
              message,
              textAlign: TextAlign.center,
              style: t.text.body.copyWith(color: c.inkCaption),
            ),
            if (rotulo != null && acao != null) ...[
              ZGap(ZSpace.l),
              FilledButton(onPressed: acao, child: Text(rotulo)),
            ],
          ],
        ),
      ),
    );
  }
}
