import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/exercise_listen_cubit.dart';
import 'package:zywny_comum/practice/performance_capture.dart';

import '../../../support/practice_fakes.dart';
import '../../../support/relogio_de_teste.dart';

/// Uma gravação com uma nota de 0 a 500 ms: o fim dela é 500 ms.
PerformanceCapture _gravacao() {
  final captura = PerformanceCapture();
  captura.noteOn(60, 80, 0);
  captura.noteOff(60, 500);
  return captura;
}

void main() {
  group('ExerciseListenCubit', () {
    blocTest<ExerciseListenCubit, ExerciseListenState>(
      'parar sem escuta não emite nada',
      build: () => ExerciseListenCubit(clock: relogioDeTeste()),
      act: (cubit) => cubit.parar(),
      expect: () => <ExerciseListenState>[],
    );

    blocTest<ExerciseListenCubit, ExerciseListenState>(
      'pararGravacao sem gravação tocando não emite nada',
      build: () => ExerciseListenCubit(clock: relogioDeTeste()),
      act: (cubit) => cubit.pararGravacao(),
      expect: () => <ExerciseListenState>[],
    );

    blocTest<ExerciseListenCubit, ExerciseListenState>(
      'tocarGravacao liga a gravação com o fim em ms, e pararGravacao a desliga',
      build: () => ExerciseListenCubit(clock: relogioDeTeste()),
      act: (cubit) {
        cubit.tocarGravacao(FakeSoundEngine(), _gravacao(), 1.0);
        cubit.pararGravacao();
      },
      expect: () => const [
        ExerciseListenState(playingBack: true, playbackEndMs: 500),
        ExerciseListenState(playbackEndMs: 500),
      ],
    );

    test('depois do close, a gravação para e nada mais é emitido', () async {
      final cubit = ExerciseListenCubit(clock: relogioDeTeste());
      cubit.tocarGravacao(FakeSoundEngine(), _gravacao(), 1.0);
      await cubit.close();

      expect(cubit.playhead.isClosed, isTrue);
      expect(cubit.state.playingBack, isTrue, reason: 'o close não emite');
    });
  });
}
