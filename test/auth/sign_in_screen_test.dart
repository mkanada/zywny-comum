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

  group('UX21 E24: a entrada no celular deitado', () {
    Future<void> pumpEntrada(WidgetTester tester, Size tamanho) async {
      tester.view.physicalSize = tamanho;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: SignInScreen(store: FakeAuthStore.loggedOut())),
      );
      await tester.pump();
    }

    testWidgets('deitado, os quatro botões cabem sem rolar', (tester) async {
      await pumpEntrada(tester, const Size(873, 393));

      for (final rotulo in [
        'Entrar com Google',
        'Entrar com Apple',
        'Entrar com Microsoft',
        'Entrar com GitHub',
      ]) {
        expect(
          tester.getRect(find.text(rotulo)).bottom,
          lessThanOrEqualTo(393),
          reason: rotulo,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('deitado, o título fica à esquerda do botão do Google', (
      tester,
    ) async {
      await pumpEntrada(tester, const Size(873, 393));

      expect(
        tester.getRect(find.text('Entrar no Zywny')).right,
        lessThan(tester.getRect(find.text('Entrar com Google')).left),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('em pé, o título fica acima do botão do Google', (
      tester,
    ) async {
      await pumpEntrada(tester, const Size(393, 873));

      expect(
        tester.getRect(find.text('Entrar no Zywny')).bottom,
        lessThanOrEqualTo(tester.getRect(find.text('Entrar com Google')).top),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('o botão de um provedor é público: delineado, e toca', (
    tester,
  ) async {
    var toques = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SocialProviderButton(
            provider: SocialProvider.apple,
            primary: false,
            busy: false,
            onTap: () => toques++,
          ),
        ),
      ),
    );

    expect(find.text('Entrar com Apple'), findsOne);
    expect(find.byType(OutlinedButton), findsOne);
    await tester.tap(find.byType(OutlinedButton));
    expect(toques, 1);
  });

  testWidgets('o principal é cheio e leva o G do Google', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SocialProviderButton(
            provider: SocialProvider.google,
            primary: true,
            busy: false,
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.byType(FilledButton), findsOne);
    expect(find.text('G'), findsOne);
    expect(find.text('Entrar com Google'), findsOne);
  });
}
