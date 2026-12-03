import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

/// A pergunta do golden e dos testes.
const _apagar = ZConfirm(
  title: 'Apagar a música?',
  message: 'O progresso dela some.',
  confirmLabel: 'Apagar',
  destructive: true,
);

/// Abre o diálogo pelo botão e guarda a resposta em [aoFechar].
Future<void> _abrir(
  WidgetTester tester,
  ZConfirm confirm,
  void Function(bool) aoFechar,
) async {
  await pumpZ(
    tester,
    Builder(
      builder: (context) => FilledButton(
        onPressed: () async => aoFechar(await showZConfirm(context, confirm)),
        child: const Text('Abrir'),
      ),
    ),
    size: const Size(400, 400),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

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
  testWidgets('tocar em Apagar devolve true', (tester) async {
    bool? resultado;
    await _abrir(tester, _apagar, (valor) => resultado = valor);
    await tester.tap(find.widgetWithText(FilledButton, 'Apagar'));
    await tester.pumpAndSettle();
    expect(resultado, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('tocar em Cancelar devolve false', (tester) async {
    bool? resultado;
    await _abrir(tester, _apagar, (valor) => resultado = valor);
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();
    expect(resultado, isFalse);
  });

  testWidgets('fechar tocando fora devolve false', (tester) async {
    bool? resultado;
    await _abrir(tester, _apagar, (valor) => resultado = valor);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(resultado, isFalse);
  });

  testWidgets('sem message, o conteúdo do diálogo é nulo', (tester) async {
    await _abrir(
      tester,
      const ZConfirm(title: 'Apagar a música?', confirmLabel: 'Apagar'),
      (_) {},
    );
    final dialogo = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialogo.content, isNull);
  });

  testWidgets('destructive: o confirmar sai em bad', (tester) async {
    await _abrir(tester, _apagar, (_) {});
    expect(_corDoBotao(tester, 'Apagar'), ZClassicPalette.bad);
  });

  testWidgets('sem destructive: o confirmar sai em accent', (tester) async {
    await _abrir(
      tester,
      const ZConfirm(title: 'Apagar a música?', confirmLabel: 'Apagar'),
      (_) {},
    );
    expect(_corDoBotao(tester, 'Apagar'), ZClassicPalette.accent);
  });

  testWidgets('golden: a pergunta destrutiva', (tester) async {
    await _abrir(tester, _apagar, (_) {});
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_confirm.png'),
    );
  });
}
