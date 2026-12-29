// JZ01 — a conta do swing num lugar só (D-EXE-SWING): quanto a colcheia do
// contratempo se desloca em cada andamento, e quais notas escritas se deslocam.
// Dart puro. A grade gerada (`BeatClock.swung`) estica o tempo inteiro e é
// outra conta; aqui só o x,5 escrito anda.

import 'dart:math';

/// O swing até [kSwingSlowBpm], em % do tempo (67 é a tercina).
const kSwingSlow = 67; // (c) JZ41
const kSwingSlowBpm = 90; // (c) JZ41

/// O swing em [kSwingFastBpm]; a reta entre os dois pontos segue, com a mesma
/// inclinação, depois dele.
const kSwingFast = 58; // (c) JZ41
const kSwingFastBpm = 200; // (c) JZ41

/// O swing nunca cai abaixo disto (nem o da curva, nem o da faixa aceita).
const kSwingMin = 54; // (c) JZ41

/// A folga da faixa aceita, em pontos para cada lado.
const kSwingSpread = 6; // (c) JZ41

/// Folga de arredondamento na posição de uma nota, em tempos.
const _eps = 1e-6;

/// O swing do andamento [bpm] (semínimas por minuto), em % do tempo.
int swingFor(num bpm) {
  if (bpm <= kSwingSlowBpm) return kSwingSlow;
  const slope = (kSwingFast - kSwingSlow) / (kSwingFastBpm - kSwingSlowBpm);
  final value = kSwingSlow + (bpm - kSwingSlowBpm) * slope;
  return max(kSwingMin, value.round());
}

/// A faixa de swing aceita no andamento [bpm]: o da curva, mais ou menos
/// [kSwingSpread], sem passar abaixo de [kSwingMin].
(int, int) swingRangeFor(num bpm) {
  final center = swingFor(bpm);
  return (max(kSwingMin, center - kSwingSpread), center + kSwingSpread);
}

/// Os tempos (0 é o primeiro) em que todo começo e todo fim de [notes]
/// (em tempos) cai em x,0 ou x,5. Um tempo com tercina, semicolcheia ou outra
/// fração fica de fora.
Set<int> swingableBeats(Iterable<(double start, double end)> notes) {
  final plain = <int>{};
  final other = <int>{};
  for (final (start, end) in notes) {
    for (final point in [start, end]) {
      final beat = (point + _eps).floor();
      final part = point - beat;
      final onGrid = part.abs() < _eps || (part - 0.5).abs() < _eps;
      (onGrid ? plain : other).add(beat);
    }
  }
  return plain.difference(other);
}

/// A nota escrita no swing: nos tempos de [beats], x,5 vai a x + [percent]/100.
/// O resto volta sem mudar.
double swungWritten(
  double beat, {
  required int percent,
  required Set<int> beats,
}) {
  final base = (beat + _eps).floor();
  if (!beats.contains(base) || (beat - base - 0.5).abs() >= _eps) return beat;
  return base + percent / 100;
}
