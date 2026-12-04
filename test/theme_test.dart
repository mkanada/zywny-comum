// U18 — o tema é o do app, não o que o Material deriva da semente.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

void main() {
  test('o primário é o azul do app e as superfícies são as do app', () {
    final scheme = buildAppTheme().colorScheme;
    expect(scheme.primary, ZClassicPalette.accent);
    expect(scheme.onPrimary, Colors.white);
    expect(scheme.surface, ZClassicPalette.surface);
    expect(scheme.error, ZClassicPalette.bad);
    expect(scheme.outline, ZClassicPalette.border);
    expect(scheme.primaryContainer, ZClassicPalette.accentSoft);
  });

  testWidgets('diálogo branco e botão principal azul', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Titulo'),
                actions: [
                  FilledButton(onPressed: () {}, child: const Text('Ok')),
                ],
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    final dialog = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(dialog.color, ZClassicPalette.surface);
    final button = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(FilledButton),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(button.color, ZClassicPalette.accent);
  });

  testWidgets('a barra é creme e o título, serifado de 22 (UX21 E6)', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(appBar: AppBar(title: const Text('Alunos'))),
      ),
    );
    final barra = tester.widget<Material>(
      find
          .descendant(of: find.byType(AppBar), matching: find.byType(Material))
          .first,
    );
    expect(barra.color, ZClassicPalette.panelSide);
    final estilo = DefaultTextStyle.of(tester.element(find.text('Alunos')))
        .style;
    expect(estilo.fontSize, 22);
    expect(estilo.fontFamily, serifDisplay(fontSize: 22).fontFamily);
  });
}
