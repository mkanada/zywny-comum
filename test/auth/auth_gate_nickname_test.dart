import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_auth/zywny_auth.dart';
import 'package:zywny_comum/auth/auth_gate.dart';
import 'package:zywny_comum/ui/theme.dart';

/// Deixa o portão ler a sessão guardada (o stream do fake).
Future<void> _esperar(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  testWidgets('a pergunta do apelido, sem texto próprio, diz o padrão sem '
      '"tutor" nem "professor"', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: AuthGate(
          store: FakeAuthStore.loggedIn(),
          requireNickname: true,
          child: const Text('app'),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.text('Como você quer ser chamado?'), findsOne);
    expect(find.text(kNicknameDefaultSubtitle), findsOne);
    expect(find.text(kNicknameDefaultAcceptance), findsOne);
    expect(find.textContaining('tutor'), findsNothing);
    expect(find.textContaining('professor'), findsNothing);
  });

  testWidgets('cada app diz o próprio subtítulo e o próprio aceite', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: AuthGate(
          store: FakeAuthStore.loggedIn(),
          requireNickname: true,
          nicknameSubtitle: 'A',
          nicknameAcceptance: 'B',
          child: const Text('app'),
        ),
      ),
    );
    await _esperar(tester);

    expect(find.text('Como você quer ser chamado?'), findsOne);
    expect(find.text('A'), findsOne);
    expect(find.text('B'), findsOne);
    expect(find.text(kNicknameDefaultSubtitle), findsNothing);
    expect(find.text(kNicknameDefaultAcceptance), findsNothing);
  });
}
