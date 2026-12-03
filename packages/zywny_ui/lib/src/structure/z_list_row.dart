import 'package:flutter/material.dart';

import '../tokens/zywny_tokens.dart';

/// Uma linha de lista: título, legenda, à esquerda e à direita. O fundo e o
/// toque ficam no `Material` da própria linha (não no fundo pintado pelo
/// `Tile`, fora do recorte da rolagem), para a linha que rola não pintar por
/// cima do cabeçalho (UX21 E3).
class ZListRow extends StatelessWidget {
  /// Cria a linha com o [title] obrigatório e o resto opcional.
  const ZListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
  });

  /// O título da linha.
  final String title;

  /// A legenda embaixo do título; `null` não mostra.
  final String? subtitle;

  /// Um widget à esquerda do título (um ícone, uma nota); opcional.
  final Widget? leading;

  /// Um widget à direita do título (uma seta, um número); opcional.
  final Widget? trailing;

  /// O toque na linha; `null` deixa a linha sem toque.
  final VoidCallback? onTap;

  /// Escolhida: fundo `accentSoft` e borda `accent`.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    return Material(
      color: selected ? c.accentSoft : c.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.radius.s),
        side: selected ? BorderSide(color: c.accent) : BorderSide.none,
      ),
      child: ListTile(
        onTap: onTap,
        minTileHeight: t.layout.minTouchTarget,
        contentPadding: EdgeInsetsDirectional.fromSTEB(
          t.space.l,
          t.space.xs,
          t.space.s,
          t.space.xs,
        ),
        leading: leading,
        trailing: trailing,
        title: Text(title, style: t.text.bodyStrong),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, style: t.text.caption),
      ),
    );
  }
}
