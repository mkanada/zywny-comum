// UX06: a faixa "Deite o celular para ler melhor" aparece só no celular em pé, com
// partitura, e some de vez depois de "Agora não". O widget é testado sozinho (sem
// `ScoreView`, que só se desenha uma vez por arquivo de teste).
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/convite_deitar.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/convite_deitar_cubit.dart';

const _celularEmPe = Size(360, 740);
const _celularDeitado = Size(740, 360);
const _tablet = Size(800, 1280);

/// Monta o convite numa tela de [tamanho] (pontos lógicos), na plataforma do
/// celular, e espera a leitura da dispensa.
Future<ConviteDeitarCubit> _pump(
  WidgetTester tester, {
  required Size tamanho,
  required bool temPartitura,
  bool dispensadaAntes = false,
}) async {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  if (dispensadaAntes) {
    await SharedPreferencesAsync().setBool(ConviteDeitarCubit.chave, true);
  }
  tester.view.physicalSize = tamanho * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final cubit = ConviteDeitarCubit(prefs: SharedPreferencesAsync());
  addTearDown(cubit.close);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            ConviteDeitar(cubit: cubit, temPartitura: temPartitura),
            const Expanded(child: SizedBox()),
          ],
        ),
      ),
    ),
  );
  await tester.runAsync(() => cubit.pronto);
  await tester.pump();
  return cubit;
}

Finder get _texto => find.text(kConviteDeitarTexto);

/// Um teste na plataforma [plataforma] (o celular, por padrão). O override tem de
/// sair antes da checagem de fim de teste do `flutter_test`, por isso é zerado no
/// `finally` do corpo, e não em `addTearDown`.
void _teste(
  String descricao,
  Future<void> Function(WidgetTester tester) corpo, {
  TargetPlatform plataforma = TargetPlatform.android,
}) {
  testWidgets(descricao, (tester) async {
    debugDefaultTargetPlatformOverride = plataforma;
    try {
      await corpo(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

void main() {
  _teste('em pé, no celular, com partitura: aparece com "Agora não"', (
    tester,
  ) async {
    await _pump(tester, tamanho: _celularEmPe, temPartitura: true);

    expect(_texto, findsOneWidget);
    expect(find.text(kConviteDeitarNao), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  _teste('sem partitura (tecla, ouvido, acordes): não aparece', (tester) async {
    await _pump(tester, tamanho: _celularEmPe, temPartitura: false);

    expect(_texto, findsNothing);
  });

  _teste('deitado: não aparece', (tester) async {
    await _pump(tester, tamanho: _celularDeitado, temPartitura: true);

    expect(_texto, findsNothing);
  });

  _teste('tablet em pé: não aparece', (tester) async {
    await _pump(tester, tamanho: _tablet, temPartitura: true);

    expect(_texto, findsNothing);
  });

  _teste('no computador (fora do celular): não aparece', (tester) async {
    await _pump(tester, tamanho: _celularEmPe, temPartitura: true);

    expect(_texto, findsNothing);
  }, plataforma: TargetPlatform.linux);

  _teste('já dispensada antes: não aparece, depois de lida', (tester) async {
    final cubit = await _pump(
      tester,
      tamanho: _celularEmPe,
      temPartitura: true,
      dispensadaAntes: true,
    );

    // A leitura terminou (`lido`): a ausência da faixa é a dispensa, não a espera.
    expect(cubit.state.lido, isTrue);
    expect(cubit.state.dispensado, isTrue);
    expect(_texto, findsNothing);
  });

  _teste('"Agora não" esconde a faixa e grava a dispensa', (tester) async {
    final cubit = await _pump(
      tester,
      tamanho: _celularEmPe,
      temPartitura: true,
    );
    expect(_texto, findsOneWidget);

    await tester.tap(find.text(kConviteDeitarNao));
    await tester.pump();

    expect(_texto, findsNothing);
    expect(cubit.state.dispensado, isTrue);
    await tester.runAsync(() async {
      expect(
        await SharedPreferencesAsync().getBool(ConviteDeitarCubit.chave),
        isTrue,
      );
    });
  });
}
