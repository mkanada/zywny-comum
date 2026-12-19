// BL29: a cabeça de leitura da curva de velocity (`PlayheadCubit`) põe o tempo
// no estado, e só emite quando muda.

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/ui/playhead_cubit.dart';

void main() {
  group('PlayheadCubit (BL29)', () {
    blocTest<PlayheadCubit, double>(
      'mover põe o tempo em ms no estado',
      build: () => PlayheadCubit(0),
      act: (cubit) => cubit.mover(250),
      expect: () => const <double>[250],
    );

    blocTest<PlayheadCubit, double>(
      'o mesmo tempo não emite de novo',
      build: () => PlayheadCubit(250),
      act: (cubit) => cubit.mover(250),
      expect: () => const <double>[],
    );

    test('depois do close, mover não lança', () async {
      final cubit = PlayheadCubit(0);
      await cubit.close();
      expect(() => cubit.mover(10), returnsNormally);
    });
  });
}
