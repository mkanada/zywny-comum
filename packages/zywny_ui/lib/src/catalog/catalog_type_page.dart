import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../structure/z_section.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';
import '../tokens/zywny_type.dart';
import 'z_catalog_specimen.dart';

/// A página Texto do catálogo: um exemplar de cada estilo de [ZywnyType], a
/// escala de tamanhos e um parágrafo de exemplo.
class CatalogTypePage extends StatelessWidget {
  /// A página Texto.
  const CatalogTypePage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return ZCatalogPage(
      children: [
        for (final (name, label, style) in _styles(t.text))
          ZCatalogSpecimen(
            name: name,
            child: Text(
              '$label — ${style.fontSize!.toInt()} · ${_familyOf(style)}',
              style: style,
            ),
          ),
        ZSection(
          title: 'A escala',
          child: Text(
            kZTypeScale.map((s) => s.toInt()).join(' · '),
            style: t.text.body,
          ),
        ),
        const ZGap(ZSpace.xl),
        ZSection(
          title: 'Um parágrafo',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Toque a escala de dó maior com a mão direita, devagar, e '
                'depois com as duas mãos.',
                style: t.text.body,
              ),
              const ZGap(ZSpace.m),
              Text(
                'Toque a escala de dó maior com a mão direita, devagar, e '
                'depois com as duas mãos.',
                style: t.text.caption,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Um par (nome, descrição, estilo) por estilo, na ordem de [ZywnyType].
  List<(String, String, TextStyle)> _styles(ZywnyType text) => [
    ('text.display', 'Destaque', text.display),
    ('text.title', 'Título de tela', text.title),
    ('text.section', 'Título de seção', text.section),
    ('text.body', 'Texto corrido', text.body),
    ('text.bodyStrong', 'Texto corrido em destaque', text.bodyStrong),
    ('text.caption', 'Legenda', text.caption),
    ('text.captionSmall', 'Legenda pequena', text.captionSmall),
    ('text.label', 'Rótulo', text.label),
  ];

  /// O nome legível da família de [style] (o `fontFamily` do google_fonts).
  String _familyOf(TextStyle style) =>
      (style.fontFamily ?? '').startsWith('SourceSerif4')
      ? 'Source Serif 4'
      : 'IBM Plex Sans';
}
