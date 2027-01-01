// EX23 — os enfeites da partitura do autor (`ornaments:` do `play-score`).
//
// O Verovio diz onde está cada trinado, mordente e grupeto (`VsbDocument.music`)
// e que alturas valem no lugar dele (`pitchpos`); o exportador MIDI só toca a
// nota escrita. Aqui o sinal vira as notas que se tocam, no padrão clássico: o
// trinado alterna e acaba na escrita, o mordente vai à vizinha e volta, e o
// grupeto passa pelas duas vizinhas.

import 'dart:math';

import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_course_format/course_model.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

/// Quantas notas do trinado o `ornaments: played` cobra: o começo dele. Quantas
/// batidas o aluno dá depois é escolha dele.
const kChargedTrillNotes = 4;

/// O passo mais rápido de um enfeite, em ms de relógio: abaixo disso ele dobra.
const _minStepMs = 70.0;

/// [round] com os enfeites que [document] traz, ou a própria rodada se ela não os
/// pede ([ScoreRound.authorOrnaments]). [fileTempo] é o andamento escrito
/// (semínimas por minuto), a escala do tempo da trilha.
ScoreRound withAuthorOrnaments(
  ScoreRound round,
  VsbDocument document, {
  required double fileTempo,
}) {
  final choice = round.authorOrnaments;
  if (choice == null) return round;
  final played = choice == OrnamentChoice.played;
  final signs = {
    for (final sign in document.music.ornaments) sign.startId: sign,
  };
  final speed =
      (round.bpm ?? fileTempo) / fileTempo * round.speed * round.speedFactor;
  final stepMs = _stepMs(fileTempo, speed);
  final ornaments = <String, List<OrnamentPart>>{};
  final groups = <String, int>{};
  final charged = <String, int>{};
  final events = PerformanceTrack.fromDocument(document).events;
  for (final (event, sign) in _signed(events, signs, document)) {
    final notes = _notesOf(
      sign,
      event,
      document.pitchPos?.events[document.sceneIdOf(event.id)],
      stepMs: stepMs,
      trillStart: round.trillStart,
    );
    if (notes.isEmpty) continue;
    ornaments[event.id] = notes;
    if (!played) continue;
    groups[event.id] = groups.length + 1;
    charged[event.id] = sign.kind == 'trill'
        ? min(kChargedTrillNotes, notes.length)
        : notes.length;
  }
  return round.copyWith(
    ornamentFill: (
      ornaments: ornaments,
      // No `free` a apojatura também é do aluno: aceita e não cobrada.
      free: played
          ? const {}
          : {
              for (final event in events)
                if (document.music.graceNotes.contains(
                  document.sceneIdOf(event.id),
                ))
                  event.id,
            },
      groups: groups,
      charged: charged,
    ),
  );
}

/// O passo do enfeite em ms da trilha: a fusa, e o dobro dela enquanto passar
/// rápido demais no andamento da rodada ([speed], 1 é o escrito).
double _stepMs(double fileTempo, double speed) {
  var step = 60000 / fileTempo / 8;
  while (step / speed < _minStepMs) {
    step *= 2;
  }
  return step;
}

/// As notas da trilha que levam um dos sinais [signs] (pelo id da nota ou do
/// acorde). No acorde, o sinal é da nota mais aguda.
Iterable<(SoundEvent, ScoreOrnament)> _signed(
  List<SoundEvent> events,
  Map<String, ScoreOrnament> signs,
  VsbDocument document,
) sync* {
  if (signs.isEmpty) return;
  final tops = <(ScoreOrnament, int), SoundEvent>{};
  for (final event in events) {
    if (event.ornament) continue;
    final sceneId = document.sceneIdOf(event.id);
    if (sceneId == null) continue;
    final own = signs[sceneId];
    if (own != null) {
      yield (event, own);
      continue;
    }
    final sign = signs[document.music.chordOf[sceneId]];
    if (sign == null) continue;
    // Cada passada da repetição tem o seu acorde.
    final key = (sign, document.passOf(event.id));
    final top = tops[key];
    if (top == null || event.pitch > top.pitch) tops[key] = event;
  }
  for (final MapEntry(key: (sign, _), value: event) in tops.entries) {
    yield (event, sign);
  }
}

/// As notas que [sign] vira na nota [event]; vazio quando ela é curta demais, ou
/// quando a partitura não diz a altura escrita ([context]).
List<OrnamentPart> _notesOf(
  ScoreOrnament sign,
  SoundEvent event,
  PitchEvent? context, {
  required double stepMs,
  required TrillStart trillStart,
}) {
  if (context == null) return const [];
  final length = event.offMs - event.onMs;
  final steps = (length / stepMs + 0.01).floor();
  final step = stepMs / length;
  final written = event.pitch;
  final upper = _neighbour(context, 1, sign.accidUpper);
  final lower = _neighbour(context, -1, sign.accidLower);
  if (upper == null || lower == null) return const [];
  switch (sign.kind) {
    case 'trill':
      final fromUpper = trillStart == TrillStart.upper;
      // Acaba na nota escrita: par se começa em cima, ímpar se começa nela.
      final count = fromUpper == steps.isOdd ? steps - 1 : steps;
      if (count < 2) return const [];
      return _inRow([
        for (var k = 0; k < count; k++)
          (fromUpper ? k.isEven : k.isOdd) ? upper : written,
      ], step);
    case 'mordent':
      if (steps < 3) return const [];
      return _inRow([
        written,
        (sign.upper ?? false) ? upper : lower,
        written,
      ], step);
    case 'turn':
      final notes = (sign.upper ?? true)
          ? [upper, written, lower, written]
          : [lower, written, upper, written];
      if (!sign.delayed) return steps < 4 ? const [] : _inRow(notes, step);
      // Depois da nota: ela soa, e o grupeto ocupa o fim dela.
      if (steps < 6) return const [];
      final start = 1 - 4 * step;
      return [
        (pitch: written, start: 0, end: start),
        for (final (i, pitch) in notes.indexed)
          (pitch: pitch, start: start + i * step, end: start + (i + 1) * step),
      ];
  }
  return const [];
}

/// [pitches] em seguida, cada um com [step] da nota; o último leva a sobra.
List<OrnamentPart> _inRow(List<int> pitches, double step) => [
  for (final (i, pitch) in pitches.indexed)
    (
      pitch: pitch,
      start: i * step,
      end: i == pitches.length - 1 ? 1 : (i + 1) * step,
    ),
];

const _letters = ['c', 'd', 'e', 'f', 'g', 'a', 'b'];
const _semitones = [0, 2, 4, 5, 7, 9, 11];

/// A altura MIDI da vizinha a [steps] graus da nota de [context]: com a alteração
/// escrita no sinal ([accid]), a que está em vigor no compasso, ou a da armadura.
int? _neighbour(PitchEvent context, int steps, int? accid) {
  final letter = _letters.indexOf(context.pname ?? '');
  final octave = context.octave;
  if (letter < 0 || octave == null) return null;
  final degree = letter + steps;
  final name = _letters[degree % 7];
  final at = octave + (degree / 7).floor();
  final alter =
      accid ?? context.accidentals['$name$at'] ?? context.key[name] ?? 0;
  return 12 * (at + 1) + _semitones[degree % 7] + alter + context.shift;
}
