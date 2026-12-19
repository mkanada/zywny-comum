import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_comum/leitura/course/ui/hold_capsule_cubit.dart';
import 'package:zywny_comum/practice/practice_session.dart';

/// Uma nota do passo, com o [id] dado (o resto é o mínimo que o construtor pede).
SoundEvent _note(String id) => SoundEvent(
  id: id,
  pitch: 60,
  onMs: 0,
  offMs: 500,
  staff: 1,
  channel: 0,
  program: 0,
  velocity: 80,
  ornament: false,
);

/// Um passo [index] que segura de [start] a [end] nas notas [ids].
PracticeStep _held(
  int index, {
  double start = 0,
  double end = 1000,
  List<String> ids = const ['a'],
}) => PracticeStep(
  index: index,
  onMs: start,
  notes: [for (final id in ids) _note(id)],
  remaining: const {},
  holdStartMs: start,
  holdEndMs: end,
);

/// O passo que não segura (o fim da cápsula, ou um passo sem cápsula).
PracticeStep _plain(int index) => PracticeStep(
  index: index,
  onMs: 0,
  notes: [_note('x')],
  remaining: const {},
);

/// Uma soltura cedo do passo [stepIndex], com o enchimento [fraction].
HoldRelease _release(int stepIndex, {double fraction = 0.4}) => HoldRelease(
  stepIndex: stepIndex,
  pitch: 60,
  onMs: 0,
  atMs: 400,
  fraction: fraction,
);

void main() {
  group('holdMarkOf', () {
    test('sem passo, ou passo sem cápsula, não há cápsula', () {
      expect(holdMarkOf(null), isNull);
      expect(holdMarkOf(_plain(1)), isNull);
    });

    test('a cápsula sai das notas do passo, com o começo e o fim dele', () {
      final mark = holdMarkOf(
        _held(3, start: 100, end: 900, ids: ['a', 'b', 'a']),
      );

      expect(mark, isNotNull);
      expect(mark!.index, 3);
      expect(mark.ids, ['a', 'b'], reason: 'sem repetir a mesma nota');
      expect(mark.startMs, 100);
      expect(mark.endMs, 900);
    });

    test('um fim que não passa do começo não é cápsula', () {
      expect(holdMarkOf(_held(1, start: 500, end: 500)), isNull);
    });
  });

  group('holdFractionAt', () {
    const hold = HoldMark(index: 1, ids: ['a'], startMs: 0, endMs: 1000);

    test('é a posição na escala do passo, de 0 a 1', () {
      expect(holdFractionAt(hold, 250), 0.25);
      expect(holdFractionAt(hold, 1000), 1);
    });

    test('fica em 0 antes do começo e em 1 depois do fim', () {
      expect(holdFractionAt(hold, -50), 0);
      expect(holdFractionAt(hold, 1500), 1);
    });
  });

  group('HoldShape e HoldCapsuleState', () {
    test('os ids são as notas da cápsula, do esvaziar e das explosões', () {
      const shape = HoldShape(
        hold: HoldMark(index: 2, ids: ['a'], startMs: 0, endMs: 1),
        emptying: HoldEmptyingMark(
          serial: 7,
          hold: HoldMark(index: 1, ids: ['b'], startMs: 0, endMs: 1),
        ),
        bursts: [
          HoldBurstMark(serial: 3, ids: ['c', 'a']),
        ],
      );

      expect(shape.ids, ['a', 'b', 'c']);
    });

    test('são iguais pelo valor (Equatable)', () {
      const estado = HoldCapsuleState(fill: 0.5);

      expect(estado.copyWith(), estado);
      expect(estado.copyWith(fill: 0.6), isNot(estado));
    });
  });

  group('HoldCapsuleCubit', () {
    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'um passo que segura põe a cápsula e a enche até o agendador',
      build: HoldCapsuleCubit.new,
      act: (cubit) => cubit.onStep(_held(1), nowMs: 250, animate: true),
      expect: () => [
        isA<HoldCapsuleState>()
            .having((s) => s.shape.hold?.index, 'passo', 1)
            .having((s) => s.fill, 'enchimento', 0.25),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'o tique enche a cápsula em curso, e não emite se nada muda',
      build: HoldCapsuleCubit.new,
      seed: () => const HoldCapsuleState(
        shape: HoldShape(
          hold: HoldMark(index: 1, ids: ['a'], startMs: 0, endMs: 1000),
        ),
      ),
      act: (cubit) {
        cubit.tick(500);
        cubit.tick(500);
      },
      expect: () => [
        isA<HoldCapsuleState>().having((s) => s.fill, 'fill', 0.5),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'o tique sem cápsula em curso não faz nada',
      build: HoldCapsuleCubit.new,
      act: (cubit) => cubit.tick(500),
      expect: () => <HoldCapsuleState>[],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'o mesmo passo de novo não emite',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1), nowMs: 0, animate: true);
        cubit.onStep(_held(1), nowMs: 100, animate: true);
      },
      expect: () => [isA<HoldCapsuleState>()],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'o passo que fecha (com animação) deixa uma explosão nas notas dele',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1), nowMs: 0, animate: true);
        cubit.onStep(_plain(2), nowMs: 1000, animate: true);
      },
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>()
            .having((s) => s.shape.hold, 'cápsula', isNull)
            .having((s) => s.shape.bursts.single.serial, 'serial', 1)
            .having((s) => s.shape.bursts.single.ids, 'notas', ['a']),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'sem animação, o passo que fecha só some (sem explosão)',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1), nowMs: 0, animate: false);
        cubit.onStep(null, nowMs: 1000, animate: false);
      },
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>()
            .having((s) => s.shape.hold, 'cápsula', isNull)
            .having((s) => s.shape.bursts, 'explosões', isEmpty),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'um passo mais antigo que volta só some, sem explosão',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(5), nowMs: 0, animate: true);
        cubit.onStep(_plain(2), nowMs: 1000, animate: true);
      },
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>().having(
          (s) => s.shape.bursts,
          'explosões',
          isEmpty,
        ),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'a soltura cedo da cápsula em curso começa o esvaziar do enchimento que tinha',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1), nowMs: 0, animate: true);
        cubit.tick(400);
        cubit.onRelease(_release(1, fraction: 0.4), animate: true);
      },
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>().having((s) => s.fill, 'fill', 0.4),
        isA<HoldCapsuleState>()
            .having((s) => s.shape.hold, 'cápsula', isNull)
            .having((s) => s.shape.emptying?.serial, 'serial', 1)
            .having((s) => s.emptyingFill, 'de onde desce', 0.4),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'a soltura de outro passo não mexe na cápsula',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1), nowMs: 0, animate: true);
        cubit.onRelease(_release(9), animate: true);
      },
      expect: () => [isA<HoldCapsuleState>()],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'a soltura sem animação só tira a cápsula, sem esvaziar',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1), nowMs: 0, animate: false);
        cubit.onRelease(_release(1), animate: false);
      },
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>()
            .having((s) => s.shape.hold, 'cápsula', isNull)
            .having((s) => s.shape.emptying, 'esvaziar', isNull),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'um aperto novo tira a cápsula que ainda esvazia',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1), nowMs: 0, animate: true);
        cubit.onRelease(_release(1), animate: true);
        cubit.onStep(_held(2), nowMs: 0, animate: true);
      },
      verify: (cubit) => expect(cubit.state.shape.emptying, isNull),
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>(),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'endEmptying tira o esvaziar do serial dele, e só dele',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1), nowMs: 0, animate: true);
        cubit.onRelease(_release(1), animate: true);
        cubit.endEmptying(99);
        cubit.endEmptying(1);
      },
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>().having(
          (s) => s.shape.emptying,
          'esvaziar',
          isNull,
        ),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'setEmptyingFill só mexe no esvaziar que existe',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.setEmptyingFill(0.3);
        cubit.onStep(_held(1), nowMs: 0, animate: true);
        cubit.onRelease(_release(1), animate: true);
        cubit.setEmptyingFill(0.2);
      },
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>().having(
          (s) => s.emptyingFill,
          'de onde desce',
          0.2,
        ),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'endBurst tira a explosão do serial dele, e não emite para um serial desconhecido',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1), nowMs: 0, animate: true);
        cubit.onStep(_plain(2), nowMs: 1000, animate: true);
        cubit.endBurst(42);
        cubit.endBurst(1);
      },
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>().having(
          (s) => s.shape.bursts,
          'explosões',
          isEmpty,
        ),
      ],
    );

    blocTest<HoldCapsuleCubit, HoldCapsuleState>(
      'duas explosões seguidas ganham serials diferentes',
      build: HoldCapsuleCubit.new,
      act: (cubit) {
        cubit.onStep(_held(1, ids: ['a']), nowMs: 0, animate: true);
        cubit.onStep(_held(2, ids: ['b']), nowMs: 0, animate: true);
        cubit.onStep(null, nowMs: 0, animate: true);
      },
      verify: (cubit) => expect(
        cubit.state.shape.bursts.map((b) => b.serial).toList(),
        [1, 2],
        reason: 'cada passo que fecha (o 1 no 2, o 2 no null) deixa a sua',
      ),
      expect: () => [
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>(),
        isA<HoldCapsuleState>(),
      ],
    );
  });
}
