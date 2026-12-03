import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../structure/z_card.dart';
import '../structure/z_list_row.dart';
import '../structure/z_section.dart';
import '../structure/z_setting_row.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';
import 'z_catalog_specimen.dart';

/// A página Estrutura do catálogo: a seção, o cartão, a linha de lista, a linha
/// de configuração, o vão e a coluna da página.
class CatalogStructurePage extends StatelessWidget {
  /// A página Estrutura.
  const CatalogStructurePage({super.key});

  @override
  Widget build(BuildContext context) => ZCatalogPage(
    children: [
      ..._cards(context),
      ..._sections(context),
      ..._listRows(context),
      ..._settingRows(context),
      ..._gaps(context),
      ..._pageColumn(context),
    ],
  );

  /// As quatro variantes do cartão, uma com o toque.
  List<Widget> _cards(BuildContext context) {
    final t = context.zt;
    return [
      ZCatalogSpecimen(
        name: 'ZCard.plain',
        child: ZCard.plain(child: Text('Sem borda.', style: t.text.body)),
      ),
      ZCatalogSpecimen(
        name: 'ZCard',
        child: ZCard(
          onTap: () {},
          child: Text('Com a borda suave.', style: t.text.body),
        ),
      ),
      ZCatalogSpecimen(
        name: 'ZCard.highlighted',
        child: ZCard.highlighted(
          child: Text('Em destaque.', style: t.text.body),
        ),
      ),
      ZCatalogSpecimen(
        name: 'ZCard.dashed',
        child: ZCard.dashed(child: Text('Um lugar vazio.', style: t.text.body)),
      ),
    ];
  }

  /// A seção sem legenda, com legenda e com um widget à direita.
  List<Widget> _sections(BuildContext context) {
    final t = context.zt;
    return [
      ZCatalogSpecimen(
        name: 'ZSection',
        child: ZSection(
          title: 'Sem legenda',
          child: Text('O título serifado e o conteúdo.', style: t.text.body),
        ),
      ),
      ZCatalogSpecimen(
        name: 'ZSection (caption)',
        child: ZSection(
          title: 'Com legenda',
          caption: 'A linha de explicação embaixo do título.',
          child: Text('O conteúdo da seção.', style: t.text.body),
        ),
      ),
      ZCatalogSpecimen(
        name: 'ZSection (trailing)',
        child: ZSection(
          title: 'Com trailing',
          trailing: Text('12', style: t.text.label),
          child: Text('Um número à direita do título.', style: t.text.body),
        ),
      ),
    ];
  }

  /// A linha de lista só com o título, completa e escolhida.
  List<Widget> _listRows(BuildContext context) {
    final t = context.zt;
    return [
      ZCatalogSpecimen(
        name: 'ZListRow',
        child: const ZListRow(title: 'Escala de dó maior'),
      ),
      ZCatalogSpecimen(
        name: 'ZListRow (subtitle, leading, trailing)',
        child: ZListRow(
          title: 'Escala de dó maior',
          subtitle: '3 de 5 rodadas limpas',
          leading: Icon(Icons.music_note_outlined, color: t.colors.iconQuiet),
          trailing: Icon(Icons.chevron_right, color: t.colors.iconQuiet),
        ),
      ),
      ZCatalogSpecimen(
        name: 'ZListRow (selected: true)',
        child: const ZListRow(title: 'Escala de sol maior', selected: true),
      ),
    ];
  }

  /// A chave ligada e desligada, o deslizador e a escolha.
  List<Widget> _settingRows(BuildContext context) => [
    ZCatalogSpecimen(
      name: 'ZSettingRow.toggle (ligado)',
      child: ZSettingRow.toggle(
        title: 'Metrônomo',
        value: true,
        onToggle: (_) {},
      ),
    ),
    ZCatalogSpecimen(
      name: 'ZSettingRow.toggle (desligado)',
      child: ZSettingRow.toggle(
        title: 'Metrônomo',
        value: false,
        onToggle: (_) {},
      ),
    ),
    ZCatalogSpecimen(
      name: 'ZSettingRow.slider',
      child: ZSettingRow.slider(
        title: 'Espera entre as notas',
        sliderValue: 2.5,
        min: 0,
        max: 5,
        divisions: 10,
        valueLabel: '2,5 s',
        onSlide: (_) {},
      ),
    ),
    ZCatalogSpecimen(
      name: 'ZSettingRow.choice',
      child: ZSettingRow.choice(
        title: 'Onde praticar',
        options: const ['Celular', 'Teclado', 'Os dois'],
        selected: 2,
        onChoose: (_) {},
      ),
    ),
  ];

  /// Três degraus do vão, cada um entre duas caixas.
  List<Widget> _gaps(BuildContext context) => [
    for (final step in const [ZSpace.xs, ZSpace.s, ZSpace.l])
      ZCatalogSpecimen(
        name: 'ZGap(ZSpace.${step.name})',
        child: _boxesWithGap(context, step),
      ),
  ];

  /// Duas caixas separadas pelo degrau [step].
  Widget _boxesWithGap(BuildContext context, ZSpace step) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [_box(context), ZGap(step), _box(context)],
  );

  /// Uma caixa de exemplo no tamanho do menor alvo de toque.
  Widget _box(BuildContext context) {
    final t = context.zt;
    return Container(
      width: t.layout.minTouchTarget,
      height: t.layout.minTouchTarget,
      decoration: BoxDecoration(
        color: t.colors.accentSoft,
        borderRadius: BorderRadius.circular(t.radius.s),
      ),
    );
  }

  /// A coluna da página, explicada por texto.
  List<Widget> _pageColumn(BuildContext context) => [
    ZCatalogSpecimen(
      name: 'ZPageColumn',
      child: Text(
        'O corpo da tela fica na coluna de 720 desta página; em tela estreita, '
        'ocupa a largura toda.',
        style: context.zt.text.body,
      ),
    ),
  ];
}
