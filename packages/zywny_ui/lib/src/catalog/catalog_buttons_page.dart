import 'package:flutter/material.dart';

import '../feedback/z_banner.dart';
import '../layout/z_gap.dart';
import '../tokens/zywny_space.dart';
import 'z_catalog_specimen.dart';

/// A página Botões do catálogo: os três tipos de botão ligados e desligados, as
/// versões com ícone e a regra de quantos botões principais cabem na tela.
class CatalogButtonsPage extends StatelessWidget {
  /// A página Botões.
  const CatalogButtonsPage({super.key});

  @override
  Widget build(BuildContext context) => ZCatalogPage(
    children: [
      const ZBanner(
        message:
            'Um botão principal por tela (FilledButton); os outros contornados '
            'ou de texto. Ação que não se desfaz pede confirmação.',
      ),
      const ZGap(ZSpace.xl),
      ..._filled(),
      ..._outlined(),
      ..._text(),
    ],
  );

  /// O botão preenchido ligado, desligado e com ícone.
  List<Widget> _filled() => [
    ZCatalogSpecimen(
      name: 'FilledButton',
      child: FilledButton(onPressed: () {}, child: const Text('Começar')),
    ),
    const ZCatalogSpecimen(
      name: 'FilledButton (desligado)',
      child: FilledButton(onPressed: null, child: Text('Começar')),
    ),
    ZCatalogSpecimen(
      name: 'FilledButton.icon',
      child: FilledButton.icon(
        onPressed: () {},
        icon: const Icon(Icons.play_arrow),
        label: const Text('Tocar'),
      ),
    ),
  ];

  /// O botão contornado ligado, desligado e com ícone.
  List<Widget> _outlined() => [
    ZCatalogSpecimen(
      name: 'OutlinedButton',
      child: OutlinedButton(onPressed: () {}, child: const Text('Depois')),
    ),
    const ZCatalogSpecimen(
      name: 'OutlinedButton (desligado)',
      child: OutlinedButton(onPressed: null, child: Text('Depois')),
    ),
    ZCatalogSpecimen(
      name: 'OutlinedButton.icon',
      child: OutlinedButton.icon(
        onPressed: () {},
        icon: const Icon(Icons.refresh),
        label: const Text('Repetir'),
      ),
    ),
  ];

  /// O botão de texto e o botão de ícone com dica.
  List<Widget> _text() => [
    ZCatalogSpecimen(
      name: 'TextButton',
      child: TextButton(onPressed: () {}, child: const Text('Ver tudo')),
    ),
    ZCatalogSpecimen(
      name: 'IconButton',
      child: IconButton(
        onPressed: () {},
        tooltip: 'Fechar',
        icon: const Icon(Icons.close),
      ),
    ),
  ];
}
