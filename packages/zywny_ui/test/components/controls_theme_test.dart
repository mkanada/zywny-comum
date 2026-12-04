import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

/// Os botões e controles como o `buildAppTheme` os desenha hoje (DS00).
Widget _controles() => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    FilledButton(onPressed: () {}, child: const Text('Principal')),
    const ZGap(ZSpace.s),
    const FilledButton(onPressed: null, child: Text('Principal desligado')),
    const ZGap(ZSpace.s),
    OutlinedButton(onPressed: () {}, child: const Text('Secundário')),
    const ZGap(ZSpace.s),
    TextButton(onPressed: () {}, child: const Text('De texto')),
    const ZGap(ZSpace.s),
    FilledButton.icon(
      onPressed: () {},
      icon: const Icon(Icons.play_arrow),
      label: const Text('Tocar'),
    ),
    const ZGap(ZSpace.s),
    Row(
      children: [
        Switch(value: true, onChanged: (_) {}),
        Switch(value: false, onChanged: (_) {}),
      ],
    ),
    const ZGap(ZSpace.s),
    Slider(value: 0.4, onChanged: (_) {}),
    const ZGap(ZSpace.s),
    SegmentedButton<int>(
      segments: const [
        ButtonSegment(value: 0, label: Text('Um')),
        ButtonSegment(value: 1, label: Text('Dois')),
      ],
      selected: const {0},
      onSelectionChanged: (_) {},
    ),
    const ZGap(ZSpace.s),
    const TextField(decoration: InputDecoration(labelText: 'Nome')),
    const ZGap(ZSpace.s),
    Checkbox(value: true, onChanged: (_) {}),
  ],
);

/// A cor do `Material` do `FilledButton` com o texto [texto].
Color? _corDoBotao(WidgetTester tester, String texto) => tester
    .widget<Material>(
      find
          .descendant(
            of: find.widgetWithText(FilledButton, texto),
            matching: find.byType(Material),
          )
          .first,
    )
    .color;

void main() {
  testWidgets('o botão principal continua no accent do tema', (tester) async {
    await pumpZ(tester, _controles(), size: const Size(400, 640));
    expect(_corDoBotao(tester, 'Principal'), ZClassicPalette.accent);
  });

  test('o título dos diálogos é o text.title dos tokens, com a altura de antes', () {
    expect(
      buildAppTheme().dialogTheme.titleTextStyle,
      ZywnyTokens.classic.text.title.copyWith(height: 1.45),
    );
  });

  testWidgets('o corpo do diálogo fica na mesma distância do topo de antes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: AlertDialog(
            title: Text('Título de teste'),
            content: Text('Corpo de teste'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Corpo de teste')).dy -
          tester.getTopLeft(find.byType(AlertDialog)).dy,
      closeTo(314, 0.01),
    );
  });

  testWidgets('golden: os botões e controles de hoje', (tester) async {
    await pumpZ(tester, _controles(), size: const Size(400, 640));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/botoes_e_controles.png'),
    );
  });
}
