import 'package:flutter/material.dart';
import 'package:zywny_ui/zywny_ui.dart';

/// O botão de abrir a revisão nos resumos (da etapa e do treino livre) e,
/// com notas fora do tempo ([hasSides]), o que o lado da fantasma quer
/// dizer — a partitura em revisão não tem legenda própria.
List<Widget> reviewButton({
  required bool hasSides,
  required VoidCallback onPressed,
}) => [
  OutlinedButton(onPressed: onPressed, child: const Text('Rever na partitura')),
  if (hasSides)
    Builder(
      builder: (context) {
        final t = context.zt;
        return Padding(
          padding: EdgeInsets.only(top: t.space.xs, bottom: t.space.xs),
          child: Text(
            'Na partitura, a nota tocada antes do tempo fica à esquerda da '
            'certa; a tocada depois, à direita.',
            style: t.text.captionSmall,
            textAlign: TextAlign.center,
          ),
        );
      },
    ),
];
