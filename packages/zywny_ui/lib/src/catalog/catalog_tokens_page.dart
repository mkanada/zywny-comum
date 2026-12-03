import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../structure/z_section.dart';
import '../tokens/zywny_colors.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';
import 'z_catalog_specimen.dart';

/// A página Tokens do catálogo: as cores, os espaços, os raios e o layout,
/// cada um com o nome do token.
class CatalogTokensPage extends StatelessWidget {
  /// A página Tokens.
  const CatalogTokensPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return ZCatalogPage(
      children: [
        ZSection(title: 'Cores', child: _column(_colors(t))),
        const ZGap(ZSpace.xl),
        ZSection(title: 'Espaços', child: _column(_spaces(t))),
        const ZGap(ZSpace.xl),
        ZSection(title: 'Raios', child: _column(_radii(t))),
        const ZGap(ZSpace.xl),
        ZSection(title: 'Layout', child: _column(_layout(t))),
      ],
    );
  }

  /// A coluna dos exemplares de uma seção, todos com a largura da página.
  Column _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );

  /// Um exemplar por cor, com o hexadecimal ao lado.
  List<Widget> _colors(ZywnyTokens t) => [
    for (final (name, color) in _colorsOf(t.colors))
      ZCatalogSpecimen(
        name: name,
        child: Row(
          children: [
            Container(
              width: t.layout.minTouchTarget,
              height: t.layout.minTouchTarget,
              decoration: BoxDecoration(
                color: color,
                border: Border.all(color: t.colors.borderSoft),
                borderRadius: BorderRadius.circular(t.radius.s),
              ),
            ),
            ZGap.horizontal(ZSpace.m),
            Text(_hex(color), style: t.text.caption),
          ],
        ),
      ),
  ];

  /// As cores na ordem do `z_palette.dart`.
  List<(String, Color)> _colorsOf(ZywnyColors c) => [
    ('colors.ink', c.ink),
    ('colors.inkCaption', c.inkCaption),
    ('colors.inkMuted', c.inkMuted),
    ('colors.iconQuiet', c.iconQuiet),
    ('colors.accent', c.accent),
    ('colors.accentDark', c.accentDark),
    ('colors.accentSoft', c.accentSoft),
    ('colors.onAccent', c.onAccent),
    ('colors.good', c.good),
    ('colors.ok', c.ok),
    ('colors.bad', c.bad),
    ('colors.lowScore', c.lowScore),
    ('colors.scoreNever', c.scoreNever),
    ('colors.background', c.background),
    ('colors.card', c.card),
    ('colors.surface', c.surface),
    ('colors.panelSide', c.panelSide),
    ('colors.chip', c.chip),
    ('colors.border', c.border),
    ('colors.borderSoft', c.borderSoft),
    ('colors.borderPanel', c.borderPanel),
    ('colors.scrim', c.scrim),
    ('colors.shadow', c.shadow),
  ];

  /// Um exemplar por degrau: a barra com a largura do degrau e o valor.
  List<Widget> _spaces(ZywnyTokens t) => [
    for (final step in ZSpace.values)
      ZCatalogSpecimen(
        name: 'space.${step.name}',
        child: Row(
          children: [
            Container(
              width: t.space.of(step),
              height: t.space.m,
              color: t.colors.accent,
            ),
            ZGap.horizontal(ZSpace.s),
            Text('${t.space.of(step).toInt()}', style: t.text.caption),
          ],
        ),
      ),
  ];

  /// Um exemplar por raio: a mesma caixa com o canto do token.
  List<Widget> _radii(ZywnyTokens t) => [
    for (final (name, radius) in _radiiOf(t))
      ZCatalogSpecimen(
        name: name,
        child: Container(
          width: t.space.xxl * 3,
          height: t.space.xxl + t.space.s,
          decoration: BoxDecoration(
            color: t.colors.accentSoft,
            border: Border.all(color: t.colors.accent),
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
  ];

  /// Os raios na ordem do `zywny_radius.dart`.
  List<(String, double)> _radiiOf(ZywnyTokens t) => [
    ('radius.s', t.radius.s),
    ('radius.m', t.radius.m),
    ('radius.l', t.radius.l),
    ('radius.pill', t.radius.pill),
  ];

  /// Um exemplar por medida de layout, com o valor e o sentido.
  List<Widget> _layout(ZywnyTokens t) => [
    ZCatalogSpecimen(
      name: 'layout.maxContentWidth',
      child: Text(
        '${t.layout.maxContentWidth.toInt()}: a largura máxima do conteúdo',
        style: t.text.body,
      ),
    ),
    ZCatalogSpecimen(
      name: 'layout.minTouchTarget',
      child: Text(
        '${t.layout.minTouchTarget.toInt()}: o menor alvo de toque',
        style: t.text.body,
      ),
    ),
  ];
}

/// O hexadecimal no formato `#AARRGGBB`.
String _hex(Color color) =>
    '#${color.toARGB32().toRadixString(16).toUpperCase().padLeft(8, '0')}';
