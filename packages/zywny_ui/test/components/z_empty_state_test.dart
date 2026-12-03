import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

void main() {
  _parte1();
  _parte2();
}

void _parte1() {
  final c = ZywnyTokens.classic.colors;

  testWidgets('mostra o ícone e a frase', (tester) async {
    await pumpZ(
      tester,
      const ZEmptyState(
        icon: Icons.library_music_outlined,
        message: 'Ainda não há músicas na sua coleção.',
      ),
    );
    expect(find.byIcon(Icons.library_music_outlined), findsOneWidget);
    expect(find.text('Ainda não há músicas na sua coleção.'), findsOneWidget);
    final texto = tester.widget<Text>(
      find.text('Ainda não há músicas na sua coleção.'),
    );
    expect(texto.style!.color, c.inkCaption);
  });

  testWidgets('sem ação: nenhum FilledButton', (tester) async {
    await pumpZ(
      tester,
      const ZEmptyState(
        icon: Icons.library_music_outlined,
        message: 'Ainda não há músicas.',
      ),
    );
    expect(find.byType(FilledButton), findsNothing);
  });
}

void _parte2() {
  testWidgets('com ação: tocar chama onAction', (tester) async {
    var toques = 0;
    await pumpZ(
      tester,
      ZEmptyState(
        icon: Icons.library_music_outlined,
        message: 'Ainda não há músicas.',
        actionLabel: 'Acrescentar uma pasta',
        onAction: () => toques++,
      ),
    );
    expect(find.text('Acrescentar uma pasta'), findsOneWidget);
    await tester.tap(find.text('Acrescentar uma pasta'));
    await tester.pump();
    expect(toques, 1);
  });

  testWidgets('golden: lista vazia com ação', (tester) async {
    await pumpZ(
      tester,
      const ZEmptyState(
        icon: Icons.library_music_outlined,
        message: 'Ainda não há músicas na sua coleção.',
        actionLabel: 'Acrescentar uma pasta',
        onAction: _nada,
      ),
      size: const Size(400, 360),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_empty_state.png'),
    );
  });
}

/// A ação vazia do golden: só desenha o botão.
void _nada() {}
