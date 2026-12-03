import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

void main() {
  _parte1();
  _parte2();
}

void _parte1() {
  testWidgets('mostra o título, a legenda e o filho', (tester) async {
    await pumpZ(
      tester,
      const ZSection(
        title: 'Treinos',
        caption: 'Escolha por onde começar',
        child: Text('conteúdo'),
      ),
    );
    expect(find.text('Treinos'), findsOneWidget);
    expect(find.text('Escolha por onde começar'), findsOneWidget);
    expect(find.text('conteúdo'), findsOneWidget);
  });

  testWidgets('sem caption, nenhum Text de legenda', (tester) async {
    await pumpZ(
      tester,
      const ZSection(title: 'Treinos', child: Text('conteúdo')),
    );
    final textos = tester.widgetList<Text>(find.byType(Text)).toList();
    expect(textos.length, 2);
    expect(
      textos.any((texto) => texto.style == ZywnyTokens.classic.text.caption),
      isFalse,
    );
  });

  testWidgets('o título é cabeçalho para o leitor de tela', (tester) async {
    await pumpZ(
      tester,
      const ZSection(title: 'Treinos', child: Text('conteúdo')),
    );
    final no = tester.getSemantics(find.text('Treinos'));
    expect(no.flagsCollection.isHeader, isTrue);
  });
}

void _parte2() {
  testWidgets('o trailing aparece à direita do título', (tester) async {
    await pumpZ(
      tester,
      ZSection(
        title: 'Treinos',
        trailing: TextButton(onPressed: () {}, child: const Text('Ver tudo')),
        child: const Text('conteúdo'),
      ),
    );
    final titulo = tester.getTopLeft(find.text('Treinos')).dx;
    final trailing = tester.getTopLeft(find.byType(TextButton)).dx;
    expect(trailing, greaterThan(titulo));
  });

  testWidgets('o título usa o estilo text.section dos tokens', (tester) async {
    await pumpZ(
      tester,
      const ZSection(title: 'Treinos', child: Text('conteúdo')),
    );
    final estilo = tester.widget<Text>(find.text('Treinos')).style;
    expect(estilo, ZywnyTokens.classic.text.section);
  });

  testWidgets('golden: a seção com legenda e trailing', (tester) async {
    await pumpZ(
      tester,
      ZSection(
        title: 'Treinos',
        caption: 'Escolha por onde começar',
        trailing: TextButton(onPressed: () {}, child: const Text('Ver tudo')),
        child: Container(height: 40, color: ZClassicPalette.card),
      ),
      size: const Size(400, 200),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_section.png'),
    );
  });
}
