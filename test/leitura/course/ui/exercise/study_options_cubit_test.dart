import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/study_options_cubit.dart';

void main() {
  _grupoDoEstado();
  _grupoDoCubit();
}

void _grupoDoEstado() {
  group('StudyOptionsState', () {
    test(
      'começa com metrônomo ligado, sem andamento e com a gaveta fechada',
      () {
        const estado = StudyOptionsState();

        expect(estado.chosenSpeed, isNull);
        expect(estado.metronomeOn, isTrue);
        expect(estado.optionsOpen, isFalse);
      },
    );

    test('copyWith troca só o campo pedido', () {
      const estado = StudyOptionsState();

      expect(estado.copyWith(), estado);
      expect(estado.copyWith(optionsOpen: true).optionsOpen, isTrue);
      expect(estado.copyWith(optionsOpen: true).metronomeOn, isTrue);
    });
  });
}

void _grupoDoCubit() {
  group('StudyOptionsCubit', () {
    blocTest<StudyOptionsCubit, StudyOptionsState>(
      'definirAndamento põe o andamento escolhido',
      build: StudyOptionsCubit.new,
      act: (cubit) => cubit.definirAndamento(0.8),
      expect: () => [const StudyOptionsState(chosenSpeed: 0.8)],
    );

    blocTest<StudyOptionsCubit, StudyOptionsState>(
      'garantirAndamento põe o de partida só se o aluno ainda não escolheu',
      build: StudyOptionsCubit.new,
      act: (cubit) {
        cubit.garantirAndamento(0.75);
        cubit.garantirAndamento(1.0);
      },
      expect: () => [const StudyOptionsState(chosenSpeed: 0.75)],
    );

    blocTest<StudyOptionsCubit, StudyOptionsState>(
      'alternarMetronomo liga e desliga o metrônomo',
      build: StudyOptionsCubit.new,
      act: (cubit) {
        cubit.alternarMetronomo();
        cubit.alternarMetronomo();
      },
      expect: () => [
        const StudyOptionsState(metronomeOn: false),
        const StudyOptionsState(),
      ],
    );

    blocTest<StudyOptionsCubit, StudyOptionsState>(
      'abrirOpcoes e fecharOpcoes mostram e escondem a gaveta',
      build: StudyOptionsCubit.new,
      act: (cubit) {
        cubit.abrirOpcoes();
        cubit.fecharOpcoes();
      },
      expect: () => [
        const StudyOptionsState(optionsOpen: true),
        const StudyOptionsState(),
      ],
    );

    test('depois do close, mudar uma opção não emite nem lança', () async {
      final cubit = StudyOptionsCubit();
      await cubit.close();

      expect(cubit.alternarMetronomo, returnsNormally);
      expect(cubit.state.metronomeOn, isTrue, reason: 'o estado não mudou');
    });
  });
}
