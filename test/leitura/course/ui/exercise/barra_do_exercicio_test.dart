// UX05: a barra do exercício em pé e estreita põe o título na linha inteira e a
// meta (com a legenda da rodada) numa segunda linha, inteira. Deitado, a barra
// não muda. "Use este exercício" fica sempre na barra.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/course_use.dart';
import 'package:zywny_comum/leitura/course/ui/course_chrome.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/barra_do_exercicio.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/moldura_do_celular.dart';

const _titulo = 'Leitura · 34d';
const _meta = '2 limpas para subir ao 34d';
const _legenda = 'rodada 2';

/// Monta a barra do exercício num `Scaffold` com a tela de [tamanho] (pontos
/// lógicos) e devolve o `AppBar` que a função montou. Os textos padrão são os
/// dos casos em pé; os casos deitados trocam os seus.
Future<AppBar> _pumpBarra(
  WidgetTester tester,
  Size tamanho, {
  String titulo = _titulo,
  String objetivo = _meta,
  String? legenda = _legenda,
}) async {
  tester.view.physicalSize = tamanho;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late AppBar bar;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          bar = barraDoExercicio(context, (
            titulo: titulo,
            objetivo: objetivo,
            legenda: legenda,
            uso: const CourseUse(text: '```zywny-exercise\n```'),
            aoSair: () {},
          ));
          return Scaffold(appBar: bar);
        },
      ),
    ),
  );
  await tester.pump();
  return bar;
}

/// `true` quando o texto [texto] cabe no número de linhas dele (sem reticências).
bool _cabeInteiro(WidgetTester tester, String texto) {
  final paragrafo = tester.renderObject<RenderParagraph>(find.text(texto));
  return !paragrafo.didExceedMaxLines;
}

void main() {
  testWidgets(
    'em pé e estreito (360 pt): título e meta inteiros, Use na barra',
    (tester) async {
      final bar = await _pumpBarra(tester, const Size(360, 740));

      // A segunda linha existe e a barra ficou mais alta que a de uma linha só.
      expect(bar.bottom, isNotNull);
      expect(bar.preferredSize.height, greaterThan(kToolbarHeight));

      expect(_cabeInteiro(tester, _titulo), isTrue);
      expect(_cabeInteiro(tester, _legenda), isTrue);
      expect(_cabeInteiro(tester, _meta), isTrue);

      // A legenda e a meta saem das ações; o botão de usar continua na barra.
      expect(find.byType(LegendasDaBarra), findsNothing);
      expect(find.byTooltip('Use este exercício'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('deitado: a barra não ganha a segunda linha', (tester) async {
    final bar = await _pumpBarra(tester, const Size(740, 360));

    expect(bar.bottom, isNull);
    expect(bar.preferredSize.height, courseToolbarHeight(_contexto(tester)));
    expect(find.byType(LegendasDaBarra), findsOneWidget);
    expect(find.text(_legenda), findsOneWidget);
    expect(find.text(_meta), findsOneWidget);
    expect(find.byTooltip('Use este exercício'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // UX21 E28: deitado, a barra dá a cada texto o que ele precisa; o título
  // não é cortado pela rodada e a meta pega o resto dos 60%.
  testWidgets('deitado (873x393): título, rodada e meta inteiros', (
    tester,
  ) async {
    await _pumpBarra(
      tester,
      const Size(873, 393),
      titulo: 'Notas na pauta',
      legenda: 'rodada 1',
      objetivo: '2 limpas para subir',
    );

    expect(_cabeInteiro(tester, 'Notas na pauta'), isTrue);
    expect(_cabeInteiro(tester, 'rodada 1'), isTrue);
    expect(_cabeInteiro(tester, '2 limpas para subir'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deitado (873x393): a meta usa o resto dos 60% da largura', (
    tester,
  ) async {
    const meta = '3 ciclos limpos para subir · etapa 2 de 3: ouvir a diferença';
    await _pumpBarra(
      tester,
      const Size(873, 393),
      titulo: 'Trilha 1a',
      legenda: 'rodada 2',
      objetivo: meta,
    );

    expect(_cabeInteiro(tester, 'Trilha 1a'), isTrue);
    // 60% da barra, menos a rodada (com os 4 pontos do recuo), menos o recuo
    // de 12 da meta; 1 ponto de folga para o arredondamento.
    final larguraDaRodada = tester.getSize(find.text('rodada 2')).width;
    final larguraDaMeta = tester.getSize(find.text(meta)).width;
    expect(
      larguraDaMeta,
      greaterThanOrEqualTo(873 * 0.6 - larguraDaRodada - 4 - 12 - 1),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a moldura do celular em pé reserva a segunda linha da barra', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late AppBar bar;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            bar = barraDoExercicio(context, (
              titulo: _titulo,
              objetivo: _meta,
              legenda: _legenda,
              uso: null,
              aoSair: () {},
            ));
            return MolduraDoCelular(
              appBar: bar,
              flow: const SizedBox.expand(),
              railShown: false,
            );
          },
        ),
      ),
    );
    await tester.pump();

    // A caixa da barra tem a altura inteira dela, e a meta cabe dentro.
    final caixa = tester.getRect(find.byType(AppBar));
    expect(caixa.height, bar.preferredSize.height);
    expect(
      tester.getRect(find.text(_meta)).bottom,
      lessThanOrEqualTo(caixa.bottom),
    );
    expect(tester.takeException(), isNull);
  });
}

/// O contexto da tela montada, para ler a altura da barra deitada.
BuildContext _contexto(WidgetTester tester) =>
    tester.element(find.byType(Scaffold));
