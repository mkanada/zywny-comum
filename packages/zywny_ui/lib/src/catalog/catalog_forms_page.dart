import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';
import 'z_catalog_specimen.dart';

/// A página Formulários do catálogo: os campos de texto, a chave, o
/// deslizador, a escolha segmentada, a caixa de marcar e o rádio.
class CatalogFormsPage extends StatelessWidget {
  /// A página Formulários.
  const CatalogFormsPage({super.key});

  @override
  Widget build(BuildContext context) => ZCatalogPage(
    children: [
      ..._fields(),
      ..._switches(context),
      ..._slider(),
      ..._segmented(),
      ..._checks(context),
      ..._radios(),
    ],
  );

  /// O campo vazio, com texto, com erro e desligado.
  List<Widget> _fields() => [
    const ZCatalogSpecimen(
      name: 'TextField',
      child: TextField(decoration: InputDecoration(labelText: 'Nome')),
    ),
    ZCatalogSpecimen(
      name: 'TextFormField (initialValue)',
      child: TextFormField(
        initialValue: 'Maria',
        decoration: InputDecoration(labelText: 'Nome da aluna'),
      ),
    ),
    const ZCatalogSpecimen(
      name: 'TextField (errorText)',
      child: TextField(
        decoration: InputDecoration(
          labelText: 'Nome',
          errorText: 'Falta o nome.',
        ),
      ),
    ),
    const ZCatalogSpecimen(
      name: 'TextField (enabled: false)',
      child: TextField(
        enabled: false,
        decoration: InputDecoration(labelText: 'Nome'),
      ),
    ),
  ];

  /// A chave ligada e desligada, cada uma com o rótulo ao lado.
  List<Widget> _switches(BuildContext context) => [
    ZCatalogSpecimen(
      name: 'Switch (ligado)',
      child: _withLabel(
        context,
        const Switch(value: true, onChanged: _ignore),
        'Ligado',
      ),
    ),
    ZCatalogSpecimen(
      name: 'Switch (desligado)',
      child: _withLabel(
        context,
        const Switch(value: false, onChanged: _ignore),
        'Desligado',
      ),
    ),
  ];

  /// O deslizador parado no meio do intervalo.
  List<Widget> _slider() => [
    ZCatalogSpecimen(
      name: 'Slider',
      child: Slider(value: 0.5, onChanged: _ignore),
    ),
  ];

  /// A escolha segmentada com a primeira opção marcada.
  List<Widget> _segmented() => [
    ZCatalogSpecimen(
      name: 'SegmentedButton',
      child: SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 0, label: Text('Devagar')),
          ButtonSegment(value: 1, label: Text('No tempo')),
        ],
        selected: const {0},
        showSelectedIcon: false,
        onSelectionChanged: _ignore,
      ),
    ),
  ];

  /// A caixa de marcar marcada e desmarcada, cada uma com o rótulo ao lado.
  List<Widget> _checks(BuildContext context) => [
    ZCatalogSpecimen(
      name: 'Checkbox (marcado)',
      child: _withLabel(
        context,
        const Checkbox(value: true, onChanged: _ignore),
        'Marcado',
      ),
    ),
    ZCatalogSpecimen(
      name: 'Checkbox (desmarcado)',
      child: _withLabel(
        context,
        const Checkbox(value: false, onChanged: _ignore),
        'Desmarcado',
      ),
    ),
  ];

  /// O rádio com a primeira opção escolhida, parado.
  List<Widget> _radios() => [
    const ZCatalogSpecimen(
      name: 'RadioGroup',
      child: RadioGroup<int>(
        groupValue: 0,
        onChanged: _ignore,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [Radio<int>(value: 0), Text('Mão direita')]),
            Row(children: [Radio<int>(value: 1), Text('Mão esquerda')]),
          ],
        ),
      ),
    ),
  ];

  /// O controle com o rótulo ao lado, separado pelo degrau pequeno.
  Widget _withLabel(BuildContext context, Widget control, String label) => Row(
    children: [
      control,
      ZGap.horizontal(ZSpace.s),
      Text(label, style: context.zt.text.body),
    ],
  );
}

/// O retorno de quem só mostra o controle parado: ninguém guarda o valor.
void _ignore(Object? _) {}
