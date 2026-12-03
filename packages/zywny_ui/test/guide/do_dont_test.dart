// As figuras do guia (o `README.md`): cada teste mostra um "fazer" ou um
// "não fazer". O lado "não fazer" tem número solto de propósito: é o que ele
// mostra para não copiar.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

/// Tira a foto da tela inteira e guarda em `test/guide/goldens/[arquivo]`.
Future<void> _golden(WidgetTester tester, String arquivo) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('goldens/$arquivo'),
);

/// Como o `pumpZ`, mas com a fonte do sistema no texto do `SnackBar`: o
/// `snackBarTheme` do tema não traz família, e sem família o teste desenha
/// quadrados (o `z_snack_test` explica). As outras figuras usam o `pumpZ`.
Future<void> _pumpParaSnack(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 220);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final tema = buildAppTheme();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: tema.copyWith(
        snackBarTheme: tema.snackBarTheme.copyWith(
          contentTextStyle: tema.snackBarTheme.contentTextStyle!.copyWith(
            fontFamily: 'Roboto',
          ),
        ),
      ),
      home: const Scaffold(body: SizedBox.expand()),
    ),
  );
  await tester.pump();
}

void main() {
  _parte1();
  _parte2();
  _parte3();
  _parte4();
}

void _parte1() {
  testWidgets('fazer: um botão principal por tela', (tester) async {
    await pumpZ(
      tester,
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FilledButton(onPressed: () {}, child: const Text('Salvar')),
          const ZGap.horizontal(ZSpace.s),
          OutlinedButton(onPressed: () {}, child: const Text('Cancelar')),
        ],
      ),
      size: const Size(400, 220),
    );
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(OutlinedButton), findsOneWidget);
    await _golden(tester, 'fazer_um_principal.png');
  });

  testWidgets('não fazer: dois botões principais', (tester) async {
    await pumpZ(
      tester,
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FilledButton(onPressed: () {}, child: const Text('Salvar')),
          const ZGap.horizontal(ZSpace.s),
          FilledButton(onPressed: () {}, child: const Text('Cancelar')),
        ],
      ),
      size: const Size(400, 220),
    );
    expect(find.byType(FilledButton), findsNWidgets(2));
    await _golden(tester, 'nao_fazer_dois_principais.png');
  });
}

void _parte2() {
  testWidgets('fazer: um ZCard com uma ZSection dentro', (tester) async {
    await pumpZ(
      tester,
      const ZCard(
        child: ZSection(
          title: 'Treinos',
          caption: 'Escolha por onde começar',
          child: Text('Escalas, arpejos e acordes.'),
        ),
      ),
      size: const Size(400, 220),
    );
    expect(find.byType(ZCard), findsOneWidget);
    expect(find.byType(ZSection), findsOneWidget);
    await _golden(tester, 'fazer_zcard.png');
  });

  testWidgets('não fazer: um Card solto, com números à mão', (tester) async {
    await pumpZ(
      tester,
      Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        color: const Color(0xFFF7F7F7),
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Text('Treinos', style: TextStyle(fontSize: 17)),
        ),
      ),
      size: const Size(400, 220),
    );
    expect(find.byType(Card), findsOneWidget);
    await _golden(tester, 'nao_fazer_card_solto.png');
  });
}

void _parte3() {
  testWidgets('fazer: confirmar antes de uma ação destrutiva', (tester) async {
    await pumpZ(
      tester,
      Builder(
        builder: (context) => FilledButton(
          onPressed: () => showZConfirm(
            context,
            const ZConfirm(
              title: 'Apagar a música?',
              message: 'O progresso dela some.',
              confirmLabel: 'Apagar',
              destructive: true,
            ),
          ),
          child: const Text('Apagar'),
        ),
      ),
      size: const Size(400, 400),
    );
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await _golden(tester, 'fazer_confirmar_destrutivo.png');
  });

  testWidgets('fazer: um aviso fixo com ação', (tester) async {
    await pumpZ(
      tester,
      ZBanner(
        tone: ZBannerTone.warning,
        message: 'O teclado desconectou.',
        actionLabel: 'Conectar',
        onAction: () {},
      ),
      size: const Size(400, 220),
    );
    expect(find.byType(ZBanner), findsOneWidget);
    expect(find.text('Conectar'), findsOneWidget);
    await _golden(tester, 'fazer_banner.png');
  });
}

void _parte4() {
  testWidgets('não fazer: SnackBar para um estado que dura', (tester) async {
    await _pumpParaSnack(tester);
    showZSnack(tester.element(find.byType(Scaffold)), 'O teclado desconectou.');
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    await _golden(tester, 'nao_fazer_snack_para_estado.png');
  });
}
