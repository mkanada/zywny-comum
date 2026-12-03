import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';

/// Uma seção da tela: o título serifado (`text.section`, 18), a legenda opcional
/// (`text.caption`) e o conteúdo. No lugar dos `_SectionHeader`/`_GroupHeader` de
/// cada tela.
class ZSection extends StatelessWidget {
  /// Cria a seção com o [title] obrigatório e o resto opcional.
  const ZSection({
    super.key,
    required this.title,
    this.caption,
    this.trailing,
    required this.child,
  });

  /// O título (lido como cabeçalho pelo leitor de tela).
  final String title;

  /// A linha de explicação embaixo do título; `null` não mostra.
  final String? caption;

  /// Um widget à direita do título (um botão de texto, um número); opcional.
  final Widget? trailing;

  /// O conteúdo da seção.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: t.text.section),
              ),
            ),
            ?trailing,
          ],
        ),
        if (caption != null) ...[
          const ZGap(ZSpace.xxs),
          Text(caption!, style: t.text.caption),
        ],
        const ZGap(ZSpace.s),
        child,
      ],
    );
  }
}
