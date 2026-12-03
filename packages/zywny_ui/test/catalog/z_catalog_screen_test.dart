import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

/// Monta o catálogo numa tela de [size] (pixel 1), no tema dos tokens.
Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const ZCatalogScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Abre a aba do [grupo], trazendo a aba à vista na barra rolável.
Future<void> _abreAba(WidgetTester tester, String grupo) async {
  final aba = find.widgetWithText(Tab, grupo);
  await tester.ensureVisible(aba);
  await tester.pumpAndSettle();
  await tester.tap(aba);
  await tester.pumpAndSettle();
}

/// Rola a página aberta até o [alvo] ficar à vista.
Future<void> _rolarAte(WidgetTester tester, Finder alvo) async {
  await tester.dragUntilVisible(
    alvo,
    find.byType(ListView).last,
    const Offset(0, -120),
  );
  await tester.pumpAndSettle();
}

/// Passa por todas as abas, rolando cada página até o fim.
Future<void> _percorre(WidgetTester tester, Size size) async {
  await _pump(tester, size);
  for (final group in kZCatalogGroups) {
    await _abreAba(tester, group);
    final listas = find.byType(ListView);
    if (listas.evaluate().isNotEmpty) {
      await tester.drag(listas.last, const Offset(0, -3000));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull, reason: group);
  }
}

void main() {
  _parte1();
  _parte2();
  _parte3();
  _parte4();
}

void _parte1() {
  testWidgets('abre com as sete abas, na ordem dos grupos', (tester) async {
    await _pump(tester, const Size(400, 800));
    expect(find.byType(Tab), findsNWidgets(kZCatalogGroups.length));
    for (final group in kZCatalogGroups) {
      expect(find.widgetWithText(Tab, group), findsOneWidget);
    }
  });

  testWidgets('cada aba rola até o fim em pé (400×800)', (tester) async {
    await _percorre(tester, const Size(400, 800));
  });

  testWidgets('cada aba rola até o fim deitado (800×400)', (tester) async {
    await _percorre(tester, const Size(800, 400));
  });

  testWidgets('a página de tokens mostra os nomes e o hexadecimal', (
    tester,
  ) async {
    await _pump(tester, const Size(400, 800));
    expect(find.text('colors.ink'), findsOneWidget);
    expect(find.text('#FF1C1D20'), findsOneWidget);
  });

  testWidgets('a página de texto mostra o primeiro estilo e a escala', (
    tester,
  ) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Texto');
    expect(find.text('text.display'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(find.text('12 · 13 · 15 · 18 · 22 · 28 · 40'), findsOneWidget);
  });
}

void _parte2() {
  testWidgets('a aba Estrutura mostra os cartões, a linha e a escolha', (
    tester,
  ) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Estrutura');
    expect(find.text('ZCard.dashed'), findsOneWidget);
    expect(find.byType(ZCard), findsNWidgets(4));
    await _rolarAte(tester, find.text('ZListRow'));
    expect(find.text('ZListRow'), findsOneWidget);
    await _rolarAte(tester, find.text('ZSettingRow.choice'));
    expect(find.text('ZSettingRow.choice'), findsOneWidget);
  });

  testWidgets('a aba Marcas mostra as cinco pastilhas e os quatro selos', (
    tester,
  ) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Marcas');
    expect(
      find.byWidgetPredicate((w) => w is ZPill && w.icon == null),
      findsNWidgets(5),
    );
    expect(
      find.byWidgetPredicate((w) => w is ZPill && w.icon != null),
      findsOneWidget,
    );
    await _rolarAte(tester, find.text('ZBadge (outline)'));
    expect(find.byType(ZBadge), findsNWidgets(4));
  });

  testWidgets('a aba Retorno mostra a mensagem curta e o diálogo', (
    tester,
  ) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Retorno');
    await _rolarAte(tester, find.text('Mostrar mensagem curta'));
    await tester.tap(find.text('Mostrar mensagem curta'));
    await tester.pumpAndSettle();
    expect(find.text('Música acrescentada.'), findsOneWidget);
  });
}

void _parte3() {
  testWidgets('a aba Retorno abre o diálogo destrutivo e cancela', (
    tester,
  ) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Retorno');
    await _rolarAte(tester, find.text('Perguntar (destrutivo)'));
    await tester.tap(find.text('Perguntar (destrutivo)'));
    await tester.pumpAndSettle();
    expect(find.text('Apagar'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Apagar'), findsNothing);
  });

  testWidgets('a aba Formulários mostra o campo com o erro', (tester) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Formulários');
    await _rolarAte(tester, find.text('Falta o nome.'));
    expect(
      find.ancestor(
        of: find.text('Falta o nome.'),
        matching: find.byType(TextField),
      ),
      findsOneWidget,
    );
  });

  testWidgets('golden: a primeira tela da aba Tokens', (tester) async {
    await _pump(tester, const Size(400, 800));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/catalogo_tokens.png'),
    );
  });

  testWidgets('golden: a primeira tela da aba Estrutura', (tester) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Estrutura');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/catalogo_estrutura.png'),
    );
  });
}

void _parte4() {
  testWidgets('golden: a primeira tela da aba Marcas', (tester) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Marcas');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/catalogo_marcas.png'),
    );
  });

  testWidgets('golden: a primeira tela da aba Retorno', (tester) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Retorno');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/catalogo_retorno.png'),
    );
  });

  testWidgets('golden: a primeira tela da aba Botões', (tester) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Botões');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/catalogo_botoes.png'),
    );
  });

  testWidgets('golden: a primeira tela da aba Formulários', (tester) async {
    await _pump(tester, const Size(400, 800));
    await _abreAba(tester, 'Formulários');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/catalogo_formularios.png'),
    );
  });
}
