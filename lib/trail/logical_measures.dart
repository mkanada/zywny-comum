// O caminho sem repetições e os compassos lógicos (J00), sem Flutter.
//
// O caminho é a música sem repetições: para cada compasso, a primeira
// ocorrência na execução, descartando as casas que não são a última. Compassos
// incompletos (anacruse, compasso partido em `implicit="yes"`) grudam no
// vizinho e viram um compasso lógico só.
//
// A regra mora aqui, e não em `trail_path.dart`, porque quem confere um curso
// pela linha de comando (`tool/zywny_course.dart`, no zywny-aprendizado) roda
// com `dart run`, sem o Flutter que o `score_bridge` puxa: o validador e a
// rodada têm de dar a mesma conta de compassos. Os dados são sempre os do
// timemap do Verovio.
library;

/// Uma ocorrência de compasso na ordem de execução.
class MeasureVisit {
  const MeasureVisit({required this.id, required this.isJump, this.quarters});

  /// O id do compasso na cena (sem o `-rend<N>` das repetições).
  final String id;

  /// A ocorrência não segue, na ordem do documento, a anterior.
  final bool isJump;

  /// Duração em semínimas; `null` quando o timemap não a dá.
  final double? quarters;
}

/// Os compassos lógicos: cada um é a lista dos índices em [visits] grudados
/// nele. [documentOrder] são os ids dos compassos na ordem do documento.
List<List<int>> logicalMeasureGroups(
  List<MeasureVisit> visits,
  List<String> documentOrder,
) {
  final discarded = _discardedIds(visits, documentOrder);
  final seen = <String>{};
  final chosen = [
    for (var i = 0; i < visits.length; i++)
      if (seen.add(visits[i].id) && !discarded.contains(visits[i].id)) i,
  ];
  if (chosen.isEmpty) return const [];
  double? quartersOf(int visit) => visits[visit].quarters;
  final full = _fullQuarters([for (final i in chosen) quartersOf(i)]);
  return _glueIncomplete(chosen, quartersOf, full);
}

/// Duração em semínimas de cada intervalo de [spans] (`q` final − `q`
/// inicial), ou `null` quando os pontos não dão para saber.
///
/// [points] são os pares do timemap (`tstamp` em ms, `qstamp` em semínimas), em
/// ordem; a entrada que abre o compasso seguinte serve de âncora do fim.
List<double?> spanQuarterLengths(
  List<({num ms, double? quarters})> points,
  List<({num startMs, num endMs})> spans,
) {
  final result = List<double?>.filled(spans.length, null);
  for (var s = 0; s < spans.length; s++) {
    double? first;
    double? last;
    num? lastMs;
    for (final point in points) {
      if (point.ms < spans[s].startMs - 0.5) continue;
      if (point.ms > spans[s].endMs + 0.5) break;
      final q = point.quarters;
      if (q == null || point.ms == lastMs) continue;
      first ??= q;
      last = q;
      lastMs = point.ms;
    }
    if (first != null && last != null && last > first) {
      result[s] = last - first;
    }
  }
  return result;
}

/// Os ids de compasso do documento que ficam de fora: as casas não finais.
/// Num salto para a frente (destino nunca tocado antes), os compassos do
/// documento entre a ocorrência anterior e o destino são a casa descartada
/// (J00).
Set<String> _discardedIds(
  List<MeasureVisit> visits,
  List<String> documentOrder,
) {
  final orderOfId = <String, int>{};
  for (var i = 0; i < documentOrder.length; i++) {
    orderOfId.putIfAbsent(documentOrder[i], () => i);
  }
  final seen = <String>{};
  final discarded = <String>{};
  for (var i = 0; i < visits.length; i++) {
    final firstTime = seen.add(visits[i].id);
    if (i == 0 || !visits[i].isJump || !firstTime) continue;
    final from = orderOfId[visits[i - 1].id];
    final to = orderOfId[visits[i].id];
    if (from == null || to == null) continue;
    for (final entry in orderOfId.entries) {
      if (entry.value > from && entry.value < to) discarded.add(entry.key);
    }
  }
  return discarded;
}

/// O compasso cheio: a duração mais comum entre as escolhidas. `null` sem
/// informação de `qstamp` (nada gruda).
double? _fullQuarters(List<double?> quarters) {
  final counts = <String, int>{};
  final values = <String, double>{};
  for (final q in quarters) {
    if (q == null) continue;
    final key = q.toStringAsFixed(6);
    counts[key] = (counts[key] ?? 0) + 1;
    values[key] = q;
  }
  if (counts.isEmpty) return null;
  var best = counts.entries.first;
  for (final e in counts.entries) {
    if (e.value > best.value) best = e;
  }
  return values[best.key];
}

/// Gruda incompletos (J00): o primeiro gruda para a frente (anacruse); os
/// demais, para trás ("metade final do partido gruda na inicial"). Um grupo
/// já cheio não recebe mais nada; um incompleto solitário no fim volta para
/// o grupo anterior em vez de contar sozinho.
List<List<int>> _glueIncomplete(
  List<int> chosen,
  double? Function(int visit) quartersOf,
  double? full,
) {
  if (full == null) {
    return [
      for (final c in chosen) [c],
    ];
  }
  bool incomplete(int c) {
    final q = quartersOf(c);
    return q != null && q < full - 1e-9;
  }

  bool hasRoom(List<int> group) {
    var sum = 0.0;
    for (final c in group) {
      final q = quartersOf(c);
      if (q == null) return false;
      sum += q;
    }
    return sum < full - 1e-9;
  }

  final groups = <List<int>>[
    [chosen.first],
  ];
  for (final c in chosen.skip(1)) {
    if (hasRoom(groups.last)) {
      groups.last.add(c);
    } else {
      groups.add([c]);
    }
  }
  if (groups.length > 1) {
    final last = groups.last;
    if (last.length == 1 && incomplete(last.single)) {
      groups.removeLast();
      groups.last.addAll(last);
    }
  }
  return groups;
}
