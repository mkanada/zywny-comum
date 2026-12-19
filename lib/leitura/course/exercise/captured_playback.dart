// EX08: "Ouvir o que toquei". A gravação da rodada (`PerformanceCapture`, em ms
// musicais) vira eventos MIDI agendados no motor: a tecla no ataque e no fim,
// e o pedal (CC64) na hora dele. Sem Flutter, para o teste agendar no motor
// falso.

import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_comum/practice/performance_capture.dart';

/// Os eventos MIDI que tocam de volta [capture]: cada tecla no ataque e no fim
/// (a nota solta sem fim toca até o ataque), e o pedal. Os ms musicais viram
/// segundos do motor pelo andamento [speed] (a rodada tocou nele), a partir de
/// [startAt]. Vêm em ordem de tempo.
List<ScheduledMidi> capturedMidi(
  PerformanceCapture capture, {
  required double speed,
  required double startAt,
}) {
  double at(double ms) => startAt + ms / 1000 / speed;
  return [
    for (final note in capture.notes) ...[
      ScheduledMidi(at(note.onMs), 0x90, note.pitch, note.velocity),
      ScheduledMidi(at(note.offMs ?? note.onMs), 0x80, note.pitch, 0),
    ],
    for (final pedal in capture.pedals)
      ScheduledMidi(at(pedal.atMs), 0xB0, 64, pedal.down ? 127 : 0),
  ]..sort((a, b) => a.at.compareTo(b.at));
}

/// Até onde a gravação vai, em ms musicais: a última tecla solta (ou a última
/// nota, se ainda segura) e o último movimento do pedal.
double capturedEndMs(PerformanceCapture capture) => [
  for (final note in capture.notes) note.offMs ?? note.onMs,
  for (final pedal in capture.pedals) pedal.atMs,
].fold(0, (end, ms) => ms > end ? ms : end);
