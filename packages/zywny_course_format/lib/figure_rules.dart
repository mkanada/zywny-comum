import 'course_model.dart';
import 'vocabulary.dart';

// As regras do **sorteio** de figuras (`rhythm` e `count-beats`): em que grupo
// cada uma sai e onde ela pode começar no compasso.
//
// Nos compassos de sempre (4/4, 3/4, 2/4, 6/8, C) uma figura entra em qualquer
// lugar em que caiba, e a colcheia sai em pares. Nos outros, a figura menor que o
// tempo não o atravessa e a maior começa nele, para o ritmo se ler: em 9/8, a
// semínima e a colcheia fecham um tempo, em qualquer ordem.

/// Quantas [f] iguais o sorteio põe de uma vez: a colcheia sai em par (sozinha
/// em 3/8, 9/8 e 12/8), a de tercina em trio e a semicolcheia em grupo de quatro
/// (em par nos compassos de colcheia).
int figureGroup(Figure f, String time) {
  final byEighths = timeParts(time).beatType == 8;
  return switch (f) {
    Figure.eighth => byEighths && !kTimeSignatures.contains(time) ? 1 : 2,
    Figure.tripletEighth => 3,
    Figure.sixteenth => byEighths ? 2 : 4,
    _ => 1,
  };
}

/// Quanto o grupo de [f] ocupa no sorteio, em 1/12 de semínima.
int figureSlot(Figure f, String time) => f.units * figureGroup(f, time);

/// O grupo de [f] pode começar em [position] (1/12 de semínima desde a barra) de
/// um compasso [time]?
bool figureFitsAt(Figure f, int position, String time) {
  final slot = figureSlot(f, time);
  if (position + slot > measureUnits(time)) return false;
  if (f.isSubdivision && position % slot != 0) return false;
  // A tercina divide a semínima, que não é parte do tempo nos de colcheia.
  if (f == Figure.tripletEighth && timeParts(time).beatType == 8) return false;
  if (kTimeSignatures.contains(time)) return true;
  // O 3/8 se lê num tempo só: o compasso inteiro.
  final beat = time == '3/8' ? measureUnits(time) : tempoBeatUnits(time);
  final inBeat = position % beat;
  if (slot < beat) return inBeat + slot <= beat;
  final compound = beat % 9 == 0;
  return inBeat == 0 && (!compound || slot % beat == 0);
}

/// De [position], os [allowed] ainda fecham o compasso [time] exatamente? Com
/// [needsNote], usando ao menos uma figura que não é pausa.
bool canFinishMeasure(
  List<Figure> allowed,
  String time, {
  int position = 0,
  bool needsNote = false,
}) {
  final length = measureUnits(time);
  // any[p]: dá para fechar a partir de p; withNote[p]: dá, com ao menos uma nota.
  final any = List<bool>.filled(length + 1, false)..[length] = true;
  final withNote = List<bool>.filled(length + 1, false);
  for (var p = length - 1; p >= position; p--) {
    for (final f in allowed) {
      if (!figureFitsAt(f, p, time)) continue;
      final next = p + figureSlot(f, time);
      if (any[next]) any[p] = true;
      if (withNote[next] || (!f.rest && any[next])) withNote[p] = true;
    }
  }
  return needsNote ? withNote[position] : any[position];
}

/// Os [allowed] preenchem um compasso de [time] exatamente, com ao menos uma
/// figura que não é pausa?
bool figuresTileMeasure(List<Figure> allowed, String time) =>
    canFinishMeasure(allowed, time, needsNote: true);

/// As figuras de [allowed] que o sorteio nunca usaria num compasso [time], por
/// não terem lugar com as outras.
List<Figure> unusableFigures(List<Figure> allowed, String time) {
  final length = measureUnits(time);
  final reached = List<bool>.filled(length + 1, false)..[0] = true;
  final used = <Figure>{};
  for (var p = 0; p < length; p++) {
    if (!reached[p]) continue;
    for (final f in allowed) {
      if (!figureFitsAt(f, p, time)) continue;
      final next = p + figureSlot(f, time);
      if (!canFinishMeasure(allowed, time, position: next)) continue;
      reached[next] = true;
      used.add(f);
    }
  }
  return [
    for (final f in allowed)
      if (!used.contains(f)) f,
  ];
}
