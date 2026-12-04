import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/app/interface_scale.dart';
import 'package:zywny_ui/zywny_ui.dart';

/// O tamanho da interface (as configurações, "Tela"): com 1.0 nada muda; com
/// outro fator, os tokens e o texto do Material seguem juntos.
void main() {
  testWidgets('com 1.0 a filha sai como entrou', (tester) async {
    ZywnyTokens? tokens;
    TextScaler? escalador;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: InterfaceScale(
          factor: 1.0,
          child: Builder(
            builder: (context) {
              tokens = context.zt;
              escalador = MediaQuery.textScalerOf(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(tokens, same(ZywnyTokens.classic));
    expect(escalador?.scale(1), 1.0);
  });

  testWidgets('com 1.5 os tokens e o texto do Material crescem juntos', (
    tester,
  ) async {
    ZywnyTokens? tokens;
    TextScaler? escalador;
    double? icone;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: InterfaceScale(
          factor: 1.5,
          child: Builder(
            builder: (context) {
              tokens = context.zt;
              escalador = MediaQuery.textScalerOf(context);
              icone = IconTheme.of(context).size;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(tokens?.space.m, 18);
    expect(tokens?.radius.l, 24);
    expect(tokens?.text.body.fontSize, 15 * 1.5);
    expect(tokens?.layout.minTouchTarget, 48 * 1.5);
    expect(tokens?.layout.maxContentWidth, 720);
    expect(escalador, TextScaler.linear(1.5));
    expect(icone, 24 * 1.5);
  });
}
