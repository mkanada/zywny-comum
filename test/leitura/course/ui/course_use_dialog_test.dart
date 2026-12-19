// UX16, N12: o "Use este exercício" mostra o bloco com a lista de ids da parte do aluno
// recolhida numa linha, e "Mostrar tudo" a abre. Copiar leva o bloco inteiro, com a
// lista. O Cubit do diálogo é `CourseUseCubit` (`course_use_cubit.dart`).
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/course_use.dart';
import 'package:zywny_comum/leitura/course/ui/course_use_cubit.dart';
import 'package:zywny_comum/leitura/course/ui/course_use_dialog.dart';

const _cheio =
    '```zywny-exercise\n'
    'id: folha\n'
    'type: play-score\n'
    'student: ["g-aaa1 g-bbb2 g-ccc3", "g-ddd4"]\n'
    '```';

const _recolhido =
    '```zywny-exercise\n'
    'id: folha\n'
    'type: play-score\n'
    'student: [… 4 notas da parte do aluno]\n'
    '```';

const _uso = CourseUse(
  text: _cheio,
  shortText: _recolhido,
  notes: ['Copie o arquivo media/folha.musicxml para a pasta media/ da lição.'],
);

/// Abre o diálogo de [uso] a partir de um botão.
Future<void> _abre(WidgetTester tester, CourseUse uso) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showCourseUseDialog(context, uso),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

/// O texto que o bloco mostra na tela (o `SelectableText` do diálogo).
String _mostrado(WidgetTester tester) =>
    tester.widget<SelectableText>(find.byType(SelectableText)).data!;

void main() {
  blocTest<CourseUseCubit, CourseUseState>(
    'Mostrar tudo e Recolher alternam a lista de ids; começa recolhida',
    build: CourseUseCubit.new,
    act: (cubit) {
      cubit.alternar();
      cubit.alternar();
    },
    expect: () => const [CourseUseState(mostrarTudo: true), CourseUseState()],
  );

  testWidgets('o bloco aparece com a lista recolhida; "Mostrar tudo" abre os '
      'ids e "Recolher" volta', (tester) async {
    await _abre(tester, _uso);
    expect(_mostrado(tester), _recolhido);
    expect(find.text('Mostrar tudo'), findsOneWidget);
    expect(
      find.textContaining('Copiar e Compartilhar levam o bloco inteiro'),
      findsOneWidget,
    );

    await tester.tap(find.text('Mostrar tudo'));
    await tester.pump();
    expect(_mostrado(tester), _cheio);
    expect(find.text('Recolher'), findsOneWidget);

    await tester.tap(find.text('Recolher'));
    await tester.pump();
    expect(_mostrado(tester), _recolhido);
  });

  testWidgets(
    'Copiar leva o bloco inteiro, com a lista de ids, mesmo recolhido',
    (tester) async {
      final copiado = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copiado.add((call.arguments as Map)['text'] as String);
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await _abre(tester, _uso);
      expect(_mostrado(tester), _recolhido);

      await tester.tap(find.text('Copiar'));
      await tester.pump();
      expect(copiado, [_cheio]);
    },
  );

  testWidgets(
    'deitado (UX18, N23): o diálogo usa a altura da tela e rola uma vez só',
    (tester) async {
      // 914 x 411 dp: o celular deitado.
      tester.view.physicalSize = const Size(914, 411) * 2.625;
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await _abre(tester, _uso);

      // Uma rolagem só dentro do diálogo (o AlertDialog tinha duas: a dele e a
      // do corpo).
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      // O diálogo ocupa quase toda a altura (o AlertDialog deitado tinha 331 dp).
      expect(
        tester.getSize(find.byType(Dialog)).height,
        greaterThanOrEqualTo(380),
      );
      // Os botões ficam à vista.
      expect(
        tester.getRect(find.text('Fechar')).bottom,
        lessThanOrEqualTo(411),
      );
      // A nota do bloco fica na rolagem (abaixo da dobra); a rolagem única a alcança.
      await tester.ensureVisible(find.textContaining('Copie o arquivo'));
      await tester.pump();
      expect(
        tester.getRect(find.textContaining('Copie o arquivo')).bottom,
        lessThanOrEqualTo(411),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'sem lista recolhida, o diálogo não tem "Mostrar tudo" e mostra o '
    'bloco como ele é',
    (tester) async {
      await _abre(
        tester,
        const CourseUse(text: _cheio, notes: ['Só uma nota.']),
      );
      expect(_mostrado(tester), _cheio);
      expect(find.text('Mostrar tudo'), findsNothing);
      expect(find.textContaining('pode ficar recolhida'), findsNothing);
    },
  );
}
