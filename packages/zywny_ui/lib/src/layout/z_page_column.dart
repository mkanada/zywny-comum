import 'package:flutter/material.dart';

import '../tokens/zywny_tokens.dart';
import 'z_safe_sides.dart';

/// O corpo de uma tela de lista ou formulário: os lados seguros ([ZSafeSides])
/// e, em tela larga, uma coluna centrada de no máximo
/// `context.zt.layout.maxContentWidth` (720), para campos, botões e linhas não
/// irem de ponta a ponta (UX21 E7).
class ZPageColumn extends StatelessWidget {
  /// Põe [child] na coluna de conteúdo, dentro dos lados seguros.
  const ZPageColumn({super.key, required this.child});

  /// O conteúdo da tela (a lista, o formulário).
  final Widget child;

  @override
  Widget build(BuildContext context) => ZSafeSides(
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: context.zt.layout.maxContentWidth,
        ),
        // O `SizedBox.expand` dá ao filho a largura justa (`min(largura, 720)`)
        // e a altura toda, como antes: um `ListView` ou uma `Column` com
        // `MainAxisAlignment.center` se comportam igual.
        child: SizedBox.expand(child: child),
      ),
    ),
  );
}
