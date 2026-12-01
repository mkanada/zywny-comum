import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_auth/zywny_auth.dart';
import 'package:zywny_comum/auth/auth_gate.dart';
import 'package:zywny_comum/auth/sign_in_screen.dart';

/// Deixa o portão ler a sessão guardada (o stream do fake).
Future<void> _esperar(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  testWidgets('sem conta, a entrada mostra o subtítulo padrão, sem "tutor"', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          store: FakeAuthStore.loggedOut(),
          child: const SizedBox(),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.text('Entrar no Zywny'), findsOne);
    expect(find.text(kSignInDefaultSubtitle), findsOne);
    expect(
      kSignInDefaultSubtitle,
      'Entre com sua conta para guardar seu progresso.',
    );
    expect(find.textContaining('tutor'), findsNothing);
  });

  testWidgets('cada app diz o próprio subtítulo, e não o padrão', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          store: FakeAuthStore.loggedOut(),
          signInSubtitle: 'X',
          child: const SizedBox(),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.text('Entrar no Zywny'), findsOne);
    expect(find.text('X'), findsOne);
    expect(find.text(kSignInDefaultSubtitle), findsNothing);
  });
}
