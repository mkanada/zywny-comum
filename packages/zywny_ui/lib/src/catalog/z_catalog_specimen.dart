import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../layout/z_page_column.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';

/// Um exemplar do catálogo: o nome do widget (em letra pequena) e o widget.
class ZCatalogSpecimen extends StatelessWidget {
  /// O exemplar com o [name] escrito em cima do [child].
  const ZCatalogSpecimen({super.key, required this.name, required this.child});

  /// O nome como se escreve no código: `ZCard.outlined`, `text.caption`.
  final String name;

  /// O widget mostrado.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Padding(
      padding: EdgeInsets.only(bottom: t.space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(name, style: t.text.captionSmall),
          const ZGap(ZSpace.xs),
          child,
        ],
      ),
    );
  }
}

/// Uma página do catálogo: rola, com a coluna de 720 e 16 de margem.
class ZCatalogPage extends StatelessWidget {
  /// A página com os [children] na ordem.
  const ZCatalogPage({super.key, required this.children});

  /// O conteúdo da página.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ZPageColumn(
    child: ListView(
      padding: EdgeInsets.all(context.zt.space.l),
      children: children,
    ),
  );
}
