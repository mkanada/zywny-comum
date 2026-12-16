import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/about/about_cubit.dart';

void main() {
  group('AboutState', () {
    test('copyWith troca só o campo pedido', () {
      const estado = AboutState(version: 'Versão 1.0.3 (4)');

      expect(estado.copyWith(), estado);
      expect(estado.copyWith(version: 'Versão 2.0.0').version, 'Versão 2.0.0');
      expect(estado.copyWith(catalogTaps: 3).catalogTaps, 3);
      expect(estado.copyWith(catalogOpens: 1).catalogOpens, 1);
      expect(estado.copyWith(catalogTaps: 3).catalogOpens, 0);
    });

    test('é igual pelo valor (Equatable)', () {
      expect(
        const AboutState(version: 'x'),
        equals(const AboutState(version: 'x')),
      );
      expect(
        const AboutState(version: 'x'),
        isNot(equals(const AboutState(version: 'y'))),
      );
      expect(
        const AboutState(catalogOpens: 1),
        isNot(equals(const AboutState(catalogOpens: 2))),
      );
    });
  });

  group('builtAtText', () {
    test('escreve dia, mês, ano e hora locais', () {
      final local = DateTime(2026, 12, 15, 13, 5).toIso8601String();
      expect(builtAtText(local), 'Compilado em 15/12/2026 13:05');
    });

    test('vazio quando o build não informou a hora', () {
      expect(builtAtText(''), '');
      expect(builtAtText('não é data'), '');
    });
  });

  group('AboutCubit', () {
    test('começa sem versão', () {
      final cubit = AboutCubit(loadVersion: () async => 'Versão 1.0.3 (4)');
      addTearDown(cubit.close);

      expect(cubit.state, const AboutState());
      expect(cubit.state.version, '');
    });

    blocTest<AboutCubit, AboutState>(
      'load emite a versão lida',
      build: () => AboutCubit(loadVersion: () async => 'Versão 1.0.3 (4)'),
      act: (cubit) => cubit.load(),
      expect: () => [const AboutState(version: 'Versão 1.0.3 (4)')],
    );

    test(
      'se a tela fechar antes da versão chegar, não emite nem lança',
      () async {
        final versao = Completer<String>();
        final cubit = AboutCubit(loadVersion: () => versao.future);

        final carga = cubit.load();
        await cubit.close();
        versao.complete('Versão 1.0.3 (4)');

        await expectLater(carga, completes);
        expect(cubit.isClosed, isTrue);
        expect(
          cubit.state.version,
          '',
          reason: 'o estado não mudou depois do close',
        );
      },
    );

    blocTest<AboutCubit, AboutState>(
      'seis toques só contam',
      build: () => AboutCubit(loadVersion: () async => ''),
      act: (cubit) {
        for (var i = 0; i < 6; i++) {
          cubit.tapHeader();
        }
      },
      expect: () => [for (var i = 1; i <= 6; i++) AboutState(catalogTaps: i)],
    );

    blocTest<AboutCubit, AboutState>(
      'o sétimo pede o catálogo e zera',
      build: () => AboutCubit(loadVersion: () async => ''),
      act: (cubit) {
        for (var i = 0; i < kAboutCatalogTaps; i++) {
          cubit.tapHeader();
        }
      },
      expect: () => [
        for (var i = 1; i < kAboutCatalogTaps; i++) AboutState(catalogTaps: i),
        const AboutState(catalogTaps: 0, catalogOpens: 1),
      ],
    );

    blocTest<AboutCubit, AboutState>(
      'quatorze toques pedem duas vezes',
      build: () => AboutCubit(loadVersion: () async => ''),
      act: (cubit) {
        for (var i = 0; i < kAboutCatalogTaps * 2; i++) {
          cubit.tapHeader();
        }
      },
      verify: (cubit) {
        expect(cubit.state.catalogTaps, 0);
        expect(cubit.state.catalogOpens, 2);
      },
    );

    blocTest<AboutCubit, AboutState>(
      'apertar e soltar no mesmo lugar é um toque',
      build: () => AboutCubit(loadVersion: () async => ''),
      act: (cubit) {
        cubit.pressHeader(const Offset(10, 10));
        cubit.releaseHeader(const Offset(15, 20));
      },
      expect: () => [const AboutState(catalogTaps: 1)],
    );

    blocTest<AboutCubit, AboutState>(
      'arrasto, cancelamento e soltar sem apertar não contam',
      build: () => AboutCubit(loadVersion: () async => ''),
      act: (cubit) {
        cubit.pressHeader(const Offset(10, 10));
        cubit.releaseHeader(const Offset(10, 10 + kAboutTapSlop + 1));
        cubit.pressHeader(const Offset(10, 10));
        cubit.cancelHeader();
        cubit.releaseHeader(const Offset(10, 10));
        cubit.releaseHeader(const Offset(10, 10));
      },
      expect: () => <AboutState>[],
    );
  });
}
