import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

void main() {
  _parte1();
  _parte2();
  _parte3();
  _parte4();
}

void _parte1() {
  testWidgets('o fundo e o recorte ficam no Material da própria linha', (
    tester,
  ) async {
    await pumpZ(tester, const ZListRow(title: 'Escala'));
    final tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.tileColor, isNull);
    final material = tester.widget<Material>(
      find
          .ancestor(of: find.byType(ListTile), matching: find.byType(Material))
          .first,
    );
    expect(material.color, ZClassicPalette.surface);
    expect(material.clipBehavior, Clip.antiAlias);
  });

  testWidgets('escolhida: fundo accentSoft e borda accent', (tester) async {
    await pumpZ(tester, const ZListRow(title: 'Escala', selected: true));
    final material = tester.widget<Material>(
      find
          .ancestor(of: find.byType(ListTile), matching: find.byType(Material))
          .first,
    );
    expect(material.color, ZClassicPalette.accentSoft);
    final shape = material.shape! as RoundedRectangleBorder;
    expect(shape.side.color, ZClassicPalette.accent);
    expect(shape.side.style, BorderStyle.solid);
  });
}

void _parte2() {
  testWidgets('mostra título, legenda, leading e trailing', (tester) async {
    await pumpZ(
      tester,
      const ZListRow(
        title: 'Escala maior',
        subtitle: 'Dó a si',
        leading: Icon(Icons.music_note),
        trailing: Icon(Icons.chevron_right),
      ),
    );
    expect(find.text('Escala maior'), findsOneWidget);
    expect(find.text('Dó a si'), findsOneWidget);
    expect(find.byIcon(Icons.music_note), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
  });

  testWidgets('tocar chama onTap', (tester) async {
    var toques = 0;
    await pumpZ(tester, ZListRow(title: 'Escala', onTap: () => toques++));
    await tester.tap(find.text('Escala'));
    await tester.pump();
    expect(toques, 1);
  });

  testWidgets('a linha tem o alvo de toque mínimo de 48', (tester) async {
    await pumpZ(tester, const ZListRow(title: 'Escala'));
    expect(
      tester.getSize(find.byType(ZListRow)).height,
      greaterThanOrEqualTo(48),
    );
  });
}

void _parte3() {
  testWidgets('a linha que rola não pinta por cima do cabeçalho', (
    tester,
  ) async {
    await _pumpListaQueRola(tester);
    final lista = find.byType(ListView);
    await tester.drag(lista, const Offset(0, -200));
    await tester.pump();

    final topoDaLista = tester.getRect(lista).top;
    expect(topoDaLista, 60);
    final linhas = find.byType(ZListRow).hitTestable().evaluate().toList();
    expect(linhas, isNotEmpty);
    for (final linha in linhas) {
      final rect = tester.getRect(find.byWidget(linha.widget));
      expect(rect.top, greaterThanOrEqualTo(topoDaLista));
    }
    // Nenhuma linha é atingida por um toque sobre o cabeçalho.
    final caixas = find
        .byType(ZListRow)
        .evaluate()
        .map((elemento) => elemento.renderObject)
        .toSet();
    final toque = tester.hitTestOnBinding(const Offset(200, 30));
    expect(
      toque.path.where((entrada) => caixas.contains(entrada.target)),
      isEmpty,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_list_row_rolagem.png'),
    );
  });
}

void _parte4() {
  testWidgets('golden: três linhas', (tester) async {
    await pumpZ(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZListRow(title: 'Escala'),
          ZGap(ZSpace.xs),
          ZListRow(
            title: 'Escala maior',
            subtitle: 'Dó a si',
            leading: Icon(Icons.music_note),
            trailing: Icon(Icons.chevron_right),
          ),
          ZGap(ZSpace.xs),
          ZListRow(title: 'Escala escolhida', selected: true),
        ],
      ),
      size: const Size(400, 320),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_list_row.png'),
    );
  });
}

/// A cena da rolagem: o cabeçalho no topo, a lista embaixo, sem a margem do
/// `pumpZ` (o cabeçalho ocupa os 60 primeiros pixels).
Future<void> _pumpListaQueRola(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Scaffold(
        body: Column(
          children: [
            Container(
              height: 60,
              color: ZClassicPalette.panelSide,
              alignment: Alignment.center,
              child: const Text('Cabeçalho'),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < 20; i++) ZListRow(title: 'Linha $i'),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
}
