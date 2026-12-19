// A escuta do erro (o Eco): o plano do som (`missReplayPlanOf`) e o que o
// `ScoreRoundRunner` agenda no motor, com o motor falso: primeiro as teclas que
// o aluno tocou, depois (na pausa) as notas certas do compasso.

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/miss_replay.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_comum/practice/repeat_ladder.dart';

SoundEvent _note(String id, int pitch, double on, double off, int staff) =>
    SoundEvent(
      id: id,
      pitch: pitch,
      onMs: on,
      offMs: off,
      staff: staff,
      channel: 0,
      program: 0,
      velocity: 70,
      ornament: false,
    );

RepeatMiss _miss(List<RepeatKey> played, {double speed = 1.0}) => RepeatMiss(
  measure: 1,
  startMs: 2000,
  endMs: 4000,
  speed: speed,
  played: played,
  setPhase: (_) {},
);

void main() {
  final events = [
    _note('a', 60, 1000, 1500, 1), // compasso anterior
    _note('b', 62, 2000, 2500, 1),
    _note('c', 64, 3000, 3500, 1),
    _note('d', 40, 2000, 3900, 2), // outra pauta (a esquerda)
    _note('e', 65, 4000, 4500, 1), // do compasso seguinte
    SoundEvent(
      id: 'app',
      pitch: 70,
      onMs: 2500,
      offMs: 2900,
      staff: 1,
      channel: 0,
      program: 0,
      velocity: 70,
      ornament: true,
      byApp: true,
    ),
  ];

  test(
    'as notas certas são as do aluno no compasso, no andamento do degrau',
    () {
      final plan = missReplayPlanOf(
        _miss(const [], speed: 0.5),
        events,
        staves: const {1},
      );
      expect(plan.expectedOnly, isTrue);
      expect(plan.expected.map((n) => n.pitch), [62, 64]);
      // 500 ms de nota a 50% de andamento: 1 s de relógio; o 2.º ataque a 2 s.
      expect(plan.expected[1].start, closeTo(2.0, 1e-9));
      expect(plan.expected[0].seconds, closeTo(1.0, 1e-9));
    },
  );

  test('primeiro as teclas tocadas, depois a pausa, depois as certas', () {
    final plan = missReplayPlanOf(
      _miss(const [
        RepeatKey(pitch: 63, velocity: 90, offsetMs: 0, durationMs: 300),
        RepeatKey(pitch: 64, velocity: 80, offsetMs: 800, durationMs: 400),
      ]),
      events,
      staves: const {1},
    );
    expect(plan.expectedOnly, isFalse);
    expect(plan.playedSeconds, closeTo(1.2, 1e-9));
    expect(plan.expectedStart, closeTo(1.2 + kMissReplayGapSeconds, 1e-9));
    final midi = missReplayEvents(plan, 10);
    final ons = [
      for (final e in midi)
        if (e.status & 0xF0 == 0x90) (e.d1, e.at),
    ];
    expect(ons.map((o) => o.$1), [63, 64, 62, 64]);
    expect(ons[0].$2, 10);
    expect(ons[1].$2, closeTo(10.8, 1e-9));
    expect(ons[2].$2, closeTo(10 + 1.7, 1e-9));
    expect(ons[3].$2, closeTo(10 + 1.7 + 1.0, 1e-9));
  });
}
