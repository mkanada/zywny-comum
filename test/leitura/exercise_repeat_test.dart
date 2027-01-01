// LP25 — A camada da escada de repetição na partitura (`ExerciseRepeatLayer`):
// o aviso de "Errou" e o de "Acertou" com o texto grande, e a faixa com o
// compasso, o degrau e a contagem. Só desenha o estado; o tempo é do controlador
// (testado em test/practice_rewind_test.dart).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/leitura/course/ui/exercise_repeat.dart';
import 'package:zywny_comum/practice/repeat_ladder.dart';

Widget _host(_Escada status, {String? label, bool echo = false}) {
  return MaterialApp(
    home: Scaffold(
      body: Stack(
        children: [
          // Como em `ExerciseRoundBody`: a camada ocupa a partitura inteira.
          Positioned.fill(
            child: ExerciseRepeatLayer(
              status: status,
              measureLabel: (_) => label,
              phone: false,
              echo: echo,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Muda a escada e deixa a tela vê-la: a tela recebe pelo `stream` (um passo depois),
/// então o `pump` a mais é o que a mostra.
Future<void> _muda(
  WidgetTester tester,
  _Escada status,
  RepeatStatus? estado,
) async {
  status.mudar(estado);
  await tester.pump();
  await tester.pump();
}

/// A escada do teste: um Cubit que o teste muda com [mudar] (o `emit` é protegido).
class _Escada extends Cubit<RepeatStatus?> {
  _Escada(super.initial);

  void mudar(RepeatStatus? status) => emit(status);
}

RepeatStatus _state({
  RepeatNotice notice = RepeatNotice.none,
  RepeatRung rung = const RepeatRung.wait(),
  int rungIndex = 0,
  int rungCount = 3,
  bool countingIn = false,
  RepeatListen listen = RepeatListen.none,
}) => RepeatStatus(
  measure: 4,
  rung: rung,
  rungIndex: rungIndex,
  rungCount: rungCount,
  notice: notice,
  countingIn: countingIn,
  listen: listen,
);

void main() {
  group('o nome do degrau', () {
    test('só notas, ou o andamento em porcentagem', () {
      expect(repeatRungLabel(const RepeatRung.wait()), 'só notas');
      expect(repeatRungLabel(const RepeatRung.tempo(0.5)), '50%');
      expect(repeatRungLabel(const RepeatRung.tempo(0.9)), '90%');
      expect(repeatRungLabel(const RepeatRung.tempo(1.0)), '100%');
    });
  });

  group('a camada da escada', () {
    testWidgets('sem escada, nada aparece', (tester) async {
      final status = _Escada(null);
      await tester.pumpWidget(_host(status, label: '5'));
      expect(find.textContaining('compasso'), findsNothing);
      expect(find.textContaining('Errou'), findsNothing);
    });

    testWidgets('errou: o aviso grande com o número do compasso e o que vem', (
      tester,
    ) async {
      final status = _Escada(_state(notice: RepeatNotice.missed));
      await tester.pumpWidget(_host(status, label: '5'));
      expect(find.text('Errou o compasso 5'), findsOneWidget);
      expect(find.text('Vamos repetir, primeiro só as notas.'), findsOneWidget);
      expect(find.textContaining('Repete de novo'), findsNothing);
    });

    testWidgets(
      'errou numa etapa de um degrau só: o texto não diz "primeiro"',
      (tester) async {
        final status = _Escada(
          _state(notice: RepeatNotice.missed, rungCount: 1),
        );
        await tester.pumpWidget(_host(status, label: '5'));
        expect(find.text('Vamos repetir, só com as notas.'), findsOneWidget);
        expect(find.textContaining('primeiro'), findsNothing);
      },
    );

    testWidgets(
      'errou no Eco: o aviso não fala em "só notas", volta ao ouça (issue 31)',
      (tester) async {
        final status = _Escada(
          _state(
            notice: RepeatNotice.missed,
            rung: const RepeatRung.tempo(1.0),
            rungCount: 1,
          ),
        );
        await tester.pumpWidget(_host(status, label: '3', echo: true));
        expect(find.text('Ouça o trecho de novo e repita.'), findsOneWidget);
        expect(find.textContaining('só'), findsNothing);
      },
    );

    test('o primeiro degrau num andamento diz o andamento', () {
      expect(
        repeatMissedText(const RepeatRung.tempo(0.5), 2),
        'Vamos repetir, a 50%.',
      );
    });

    testWidgets('sem número na partitura, o aviso diz "este compasso"', (
      tester,
    ) async {
      final status = _Escada(_state(notice: RepeatNotice.missed));
      await tester.pumpWidget(_host(status));
      expect(find.text('Errou este compasso'), findsOneWidget);
    });

    testWidgets('acertou num degrau de baixo: o aviso e o degrau de cima', (
      tester,
    ) async {
      final status = _Escada(
        _state(
          notice: RepeatNotice.passed,
          rung: const RepeatRung.tempo(0.5),
          rungIndex: 1,
        ),
      );
      await tester.pumpWidget(_host(status, label: '5'));
      expect(find.text('Acertou o compasso 5'), findsOneWidget);
      expect(
        find.text('Agora a 50%, com uma contagem de um compasso.'),
        findsOneWidget,
      );
    });

    testWidgets('repetindo: a faixa com o compasso, o degrau e quantos há', (
      tester,
    ) async {
      final status = _Escada(
        _state(rung: const RepeatRung.tempo(0.75), rungIndex: 1),
      );
      await tester.pumpWidget(_host(status, label: '5'));
      expect(find.text('O compasso 5 · 75% · degrau 2 de 3'), findsOneWidget);
      expect(find.text('Errou o compasso 5'), findsNothing);
    });

    testWidgets('contando: a faixa diz a contagem e o degrau que vem', (
      tester,
    ) async {
      final status = _Escada(
        _state(
          rung: const RepeatRung.tempo(0.5),
          rungIndex: 1,
          countingIn: true,
        ),
      );
      await tester.pumpWidget(_host(status, label: '5'));
      expect(find.text('Contagem · 50%'), findsOneWidget);
    });

    testWidgets('o selo do degrau quebra a linha e fica em 60% da partitura '
        '(N4): no celular em pé não corta nem cobre o "0 erros"', (
      tester,
    ) async {
      // Uns 290 dp de partitura (celular em pé, com o trilho ao lado).
      final status = _Escada(
        _state(rung: const RepeatRung.wait(), rungIndex: 0, rungCount: 3),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 290,
                height: 400,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: ExerciseRepeatLayer(
                        status: status,
                        measureLabel: (_) => null,
                        phone: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final selo = find.text('Este compasso · só notas · degrau 1 de 3');
      expect(selo, findsOneWidget);
      final layer = tester.getRect(find.byType(ExerciseRepeatLayer));
      expect(layer.width, 290);
      final texto = tester.getRect(selo);
      // À direita, o texto para antes de 60% da partitura (o resto é do "0 erros").
      expect(texto.right, lessThanOrEqualTo(layer.left + layer.width * 0.6));
      // E quebrou em mais de uma linha (um texto de uma linha tem uns 20 px).
      expect(texto.height, greaterThan(30));
    });

    testWidgets('o aviso some quando o controlador o troca por nenhum', (
      tester,
    ) async {
      final status = _Escada(_state(notice: RepeatNotice.missed));
      await tester.pumpWidget(_host(status, label: '5'));
      expect(find.text('Errou o compasso 5'), findsOneWidget);
      await _muda(tester, status, _state());
      expect(find.text('Errou o compasso 5'), findsNothing);
      expect(
        find.text('O compasso 5 · só notas · degrau 1 de 3'),
        findsOneWidget,
      );
    });
  });

  group('a volta de mais de um compasso (issue 52)', () {
    test('o nome dos compassos', () {
      expect(repeatSpanText(['5']), 'o compasso 5');
      expect(repeatSpanText(['15', '16']), 'os compassos 15 e 16');
      expect(repeatSpanText(['14', '15', '16']), 'os compassos 14 a 16');
      expect(repeatSpanText([null, '16']), 'estes compassos');
    });

    testWidgets('o selo e a contagem nomeiam os dois', (tester) async {
      final status = _Escada(_state());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExerciseRepeatLayer(
              status: status,
              measureLabel: (i) => '${i + 1}',
              repeatedMeasures: (i) => (first: i - 1, last: i),
              phone: false,
            ),
          ),
        ),
      );
      expect(
        find.text('Os compassos 4 e 5 · só notas · degrau 1 de 3'),
        findsOneWidget,
      );
      await _muda(
        tester,
        status,
        _state(rung: const RepeatRung.tempo(0.25), countingIn: true),
      );
      expect(find.text('Contagem · 25% · os compassos 4 e 5'), findsOneWidget);
    });
  });

  group('a escuta do erro (o Eco)', () {
    testWidgets('ouça o que você tocou, depois o que era para tocar', (
      tester,
    ) async {
      final status = _Escada(_state(listen: RepeatListen.played));
      await tester.pumpWidget(_host(status, label: '5'));
      expect(find.text('Ouça o que você tocou'), findsOneWidget);
      await _muda(tester, status, _state(listen: RepeatListen.expected));
      expect(find.text('Ouça o que você tocou'), findsNothing);
      expect(find.text('Agora, o que era para tocar'), findsOneWidget);
      await _muda(tester, status, _state(listen: RepeatListen.expectedOnly));
      expect(
        find.text('Você não tocou nada. Ouça o que era para tocar'),
        findsOneWidget,
      );
      // Acabou a escuta: a faixa do degrau volta.
      await _muda(tester, status, _state());
      expect(find.textContaining('Ouça'), findsNothing);
      expect(find.textContaining('degrau 1 de 3'), findsOneWidget);
    });
  });
}
