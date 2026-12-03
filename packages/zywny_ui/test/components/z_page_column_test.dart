import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

const _chaveDoFilho = Key('conteudo');

Widget _filho() => Container(key: _chaveDoFilho, color: ZClassicPalette.card);

/// Monta [child] numa tela de [size], no tema dos tokens, sem margem (a tela
/// inteira é do conteúdo), com o [padding] do sistema dado pelo `MediaQuery`.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required Size size,
  EdgeInsets padding = EdgeInsets.zero,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(padding: padding),
          child: child,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('em tela de 1200×800 o filho tem largura 720', (tester) async {
    await _pump(
      tester,
      ZPageColumn(child: _filho()),
      size: const Size(1200, 800),
    );
    expect(tester.getSize(find.byKey(_chaveDoFilho)).width, 720);
  });

  testWidgets('em tela de 400×800 o filho tem largura 400', (tester) async {
    await _pump(
      tester,
      ZPageColumn(child: _filho()),
      size: const Size(400, 800),
    );
    expect(tester.getSize(find.byKey(_chaveDoFilho)).width, 400);
  });

  testWidgets('o recuo do fim vale e o do topo não (o topo é da AppBar)', (
    tester,
  ) async {
    await _pump(
      tester,
      ZPageColumn(child: _filho()),
      size: const Size(400, 800),
      padding: const EdgeInsets.only(top: 40, bottom: 30),
    );
    final rect = tester.getRect(find.byKey(_chaveDoFilho));
    expect(rect.top, 0);
    expect(rect.bottom, 770);
  });

  testWidgets('golden: a coluna de conteúdo em tela larga', (tester) async {
    tester.view.physicalSize = const Size(900, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: Scaffold(
          body: ZPageColumn(child: Container(color: ZClassicPalette.card)),
        ),
      ),
    );
    await tester.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/z_page_column.png'),
    );
  });
}
