import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/convite_deitar_cubit.dart';

/// Um armazenamento que não consegue ler nem gravar: o convite fica escondido e a
/// dispensa só vale nesta execução.
class _PrefsQuebrado extends SharedPreferencesAsync {
  @override
  Future<bool?> getBool(String key) async => throw StateError('sem leitura');

  @override
  Future<void> setBool(String key, bool value) async =>
      throw StateError('sem gravação');
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  _grupoDoEstado();
  _grupoDoCubit();
}

void _grupoDoEstado() {
  group('ConviteDeitarState', () {
    test('começa sem ler e não mostra a faixa', () {
      const estado = ConviteDeitarState();

      expect(estado.lido, isFalse);
      expect(estado.dispensado, isFalse);
      expect(estado.mostrar, isFalse);
    });

    test('mostra só quando lido e não dispensado', () {
      expect(const ConviteDeitarState(lido: true).mostrar, isTrue);
      expect(
        const ConviteDeitarState(lido: true, dispensado: true).mostrar,
        isFalse,
      );
      expect(const ConviteDeitarState(dispensado: true).mostrar, isFalse);
    });

    test('copyWith troca só o campo pedido', () {
      const estado = ConviteDeitarState(lido: true);

      expect(estado.copyWith(), estado);
      expect(estado.copyWith(dispensado: true).lido, isTrue);
      expect(estado.copyWith(dispensado: true).dispensado, isTrue);
    });
  });
}

void _grupoDoCubit() {
  group('ConviteDeitarCubit', () {
    blocTest<ConviteDeitarCubit, ConviteDeitarState>(
      'sem nada guardado, lê e fica pronto para mostrar',
      build: () => ConviteDeitarCubit(prefs: SharedPreferencesAsync()),
      act: (cubit) => cubit.pronto,
      expect: () => [const ConviteDeitarState(lido: true)],
    );

    blocTest<ConviteDeitarCubit, ConviteDeitarState>(
      'com a dispensa guardada, lê e não mostra',
      setUp: () async {
        await SharedPreferencesAsync().setBool(ConviteDeitarCubit.chave, true);
      },
      build: () => ConviteDeitarCubit(prefs: SharedPreferencesAsync()),
      act: (cubit) => cubit.pronto,
      expect: () => [const ConviteDeitarState(lido: true, dispensado: true)],
    );

    blocTest<ConviteDeitarCubit, ConviteDeitarState>(
      'dispensar esconde a faixa e grava a dispensa',
      build: () => ConviteDeitarCubit(prefs: SharedPreferencesAsync()),
      act: (cubit) async {
        await cubit.pronto;
        cubit.dispensar();
      },
      expect: () => [
        const ConviteDeitarState(lido: true),
        const ConviteDeitarState(lido: true, dispensado: true),
      ],
      verify: (_) async {
        expect(
          await SharedPreferencesAsync().getBool(ConviteDeitarCubit.chave),
          isTrue,
        );
      },
    );

    blocTest<ConviteDeitarCubit, ConviteDeitarState>(
      'dispensar antes da leitura terminar não é desfeito pela leitura',
      build: () => ConviteDeitarCubit(prefs: SharedPreferencesAsync()),
      act: (cubit) {
        cubit.dispensar();
      },
      wait: const Duration(milliseconds: 1),
      expect: () => [
        const ConviteDeitarState(dispensado: true),
        const ConviteDeitarState(lido: true, dispensado: true),
      ],
    );

    blocTest<ConviteDeitarCubit, ConviteDeitarState>(
      'se a leitura falha, a faixa fica escondida',
      build: () => ConviteDeitarCubit(prefs: _PrefsQuebrado()),
      act: (cubit) => cubit.pronto,
      expect: () => <ConviteDeitarState>[],
      verify: (cubit) {
        expect(cubit.state.mostrar, isFalse);
      },
    );

    blocTest<ConviteDeitarCubit, ConviteDeitarState>(
      'se a gravação falha, a dispensa vale nesta execução',
      build: () => ConviteDeitarCubit(prefs: _PrefsQuebrado()),
      act: (cubit) {
        cubit.dispensar();
      },
      expect: () => [const ConviteDeitarState(dispensado: true)],
    );
  });
}
