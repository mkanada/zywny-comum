import 'package:flutter/material.dart';

import '../marks/z_badge.dart';
import '../marks/z_pill.dart';
import '../marks/z_stat_tile.dart';
import '../marks/z_tone.dart';
import 'z_catalog_specimen.dart';

/// A página Marcas do catálogo: a pastilha nos cinco tons, o selo nos quatro e
/// a peça de número com e sem ícone.
class CatalogMarksPage extends StatelessWidget {
  /// A página Marcas.
  const CatalogMarksPage({super.key});

  @override
  Widget build(BuildContext context) =>
      ZCatalogPage(children: [..._pills(), ..._badges(), ..._statTiles()]);

  /// Uma pastilha por tom e uma com ícone no lugar do ponto.
  List<Widget> _pills() => [
    for (final (name, label, tone) in const [
      ('ZPill (ZTone.neutral)', 'Sem significado', ZTone.neutral),
      ('ZPill (ZTone.accent)', 'Do app', ZTone.accent),
      ('ZPill (ZTone.good)', 'Conectado', ZTone.good),
      ('ZPill (ZTone.warning)', 'Em teste', ZTone.warning),
      ('ZPill (ZTone.bad)', 'Desconectado', ZTone.bad),
    ])
      ZCatalogSpecimen(
        name: name,
        child: ZPill(label: label, tone: tone),
      ),
    const ZCatalogSpecimen(
      name: 'ZPill (icon)',
      child: ZPill(label: 'Teclado', tone: ZTone.good, icon: Icons.usb),
    ),
  ];

  /// Um selo por tom.
  List<Widget> _badges() => [
    for (final (name, text, tone) in const [
      ('ZBadge (strong)', '7c', ZBadgeTone.strong),
      ('ZBadge (soft)', '7', ZBadgeTone.soft),
      ('ZBadge (neutral)', '9', ZBadgeTone.neutral),
      ('ZBadge (outline)', '8', ZBadgeTone.outline),
    ])
      ZCatalogSpecimen(
        name: name,
        child: ZBadge(text: text, tone: tone),
      ),
  ];

  /// A peça de número sem e com ícone.
  List<Widget> _statTiles() => [
    const ZCatalogSpecimen(
      name: 'ZStatTile',
      child: ZStatTile(value: '12', label: 'minutos hoje'),
    ),
    const ZCatalogSpecimen(
      name: 'ZStatTile (icon)',
      child: ZStatTile(
        value: '3 de 5',
        label: 'rodadas limpas',
        icon: Icons.timer_outlined,
      ),
    ),
  ];
}
