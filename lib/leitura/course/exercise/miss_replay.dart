// A escuta do erro (o Eco): quando o aluno erra um compasso, o app toca, só de
// ouvido, o que ele tocou e depois o que era para tocar, antes de o compasso
// repetir. Aqui está o plano do som (Dart puro): quais notas, em que segundo.
// Nada se pinta na partitura; o `ScoreRoundRunner` agenda o plano direto no motor.

import 'dart:math' show max;

import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_comum/practice/practice_controller.dart';

/// A pausa entre o que o aluno tocou e o que era para tocar.
const double kMissReplayGapSeconds = 0.5;

/// A duração mínima de uma nota esperada que o Verovio deu sem fim.
const double kMissReplayMinNoteSeconds = 0.1;

/// Uma nota da escuta: a altura, a força, quando soa e por quanto tempo
/// (segundos desde o começo da parte dela).
class MissReplayNote {
  const MissReplayNote({
    required this.pitch,
    required this.velocity,
    required this.start,
    required this.seconds,
  });

  final int pitch;
  final int velocity;
  final double start;
  final double seconds;

  @override
  String toString() => 'MissReplayNote($pitch, +${start.toStringAsFixed(2)}s)';
}

/// O que se ouve no erro: [played] (o que o aluno tocou), [expected] (o que era
/// para tocar, no andamento do degrau que errou) e a pausa entre os dois.
class MissReplayPlan {
  const MissReplayPlan({
    required this.played,
    required this.playedSeconds,
    required this.expected,
    required this.expectedSeconds,
  });

  final List<MissReplayNote> played;

  /// Quanto dura a parte do que o aluno tocou (0 se não tocou nada).
  final double playedSeconds;
  final List<MissReplayNote> expected;
  final double expectedSeconds;

  /// O aluno não tocou nada: só se ouve o que era para tocar.
  bool get expectedOnly => played.isEmpty;

  /// Onde começa o que era para tocar, desde o começo da escuta.
  double get expectedStart =>
      expectedOnly ? 0 : playedSeconds + kMissReplayGapSeconds;

  /// A escuta inteira.
  double get totalSeconds => expectedStart + expectedSeconds;
}

/// O plano do compasso que errou ([miss]). As notas esperadas são as dos
/// [events] da trilha da rodada que são do aluno (`staves`, sem ornamento nem
/// nota do app) e começam no compasso, no andamento de `miss.speed`.
MissReplayPlan missReplayPlanOf(
  RepeatMiss miss,
  List<SoundEvent> events, {
  required Set<int> staves,
}) {
  final played = [
    for (final k in miss.played)
      MissReplayNote(
        pitch: k.pitch,
        velocity: k.velocity <= 0 ? 80 : k.velocity,
        start: k.offsetMs / 1000,
        seconds: k.durationMs / 1000,
      ),
  ];
  // Uma folga de 1 ms na fronteira: o Verovio arredonda o começo do compasso, e
  // a nota da barra é a do compasso que começa ali (a mesma regra da avaliação).
  final mine = [
    for (final e in events)
      if (staves.contains(e.staff) &&
          !e.ornament &&
          !e.byApp &&
          e.onMs >= miss.startMs - 1 &&
          e.onMs < miss.endMs - 1)
        e,
  ];
  final expected = [
    for (final e in mine)
      MissReplayNote(
        pitch: e.pitch,
        velocity: e.velocity <= 0 ? 80 : e.velocity,
        start: (e.onMs - miss.startMs) / 1000 / miss.speed,
        seconds: max(
          kMissReplayMinNoteSeconds,
          (e.offMs - e.onMs) / 1000 / miss.speed,
        ),
      ),
  ];
  return MissReplayPlan(
    played: played,
    playedSeconds: _endOf(played),
    expected: expected,
    expectedSeconds: _endOf(expected),
  );
}

double _endOf(List<MissReplayNote> notes) =>
    notes.fold(0.0, (end, n) => max(end, n.start + n.seconds));

/// Os eventos MIDI do plano, a partir de [base] (segundos do relógio do motor).
/// Primeiro o que o aluno tocou, depois (na pausa) o que era para tocar. A
/// soltura vem um pouco antes do ataque seguinte da mesma tecla.
List<ScheduledMidi> missReplayEvents(
  MissReplayPlan plan,
  double base, {
  int channel = 0,
}) {
  final events = <ScheduledMidi>[];
  void add(List<MissReplayNote> notes, double from) {
    for (final n in notes) {
      final on = base + from + n.start;
      events
        ..add(ScheduledMidi(on, 0x90 | channel, n.pitch, n.velocity))
        ..add(ScheduledMidi(on + n.seconds, 0x80 | channel, n.pitch, 0));
    }
  }

  add(plan.played, 0);
  add(plan.expected, plan.expectedStart);
  return events;
}
