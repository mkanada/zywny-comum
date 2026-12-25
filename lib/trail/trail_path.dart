// J01 — Caminho sem repetições e compassos lógicos.
//
// O caminho é a música sem repetições: para cada compasso, a primeira
// ocorrência em `ScoreTimeline.measures`, descartando as casas que não são
// a última (J00, "Caminho"). Compassos incompletos (anacruse, compasso
// partido em `implicit="yes"`) grudam no vizinho e viram um compasso lógico
// só — a unidade que a tela conta e que os trechos cortam. A regra está em
// `logical_measures.dart`, sem Flutter, que o validador de cursos também usa.
//
// A duração em semínimas (`qstamp` do timemap) é a fonte para saber se um
// compasso é incompleto — a mesma conta que `lib/audio/metronome.dart` faz
// por compasso (uma batida por semínima). Sem `qstamp` (documento sintético
// sem ele), tudo conta como completo e nada gruda.
library;

import 'package:score_bridge/score_bridge.dart';

import 'logical_measures.dart';

/// Uma ocorrência do caminho: o índice em `ScoreTimeline.measures` mais o
/// intervalo em ms musicais.
class PathMeasure {
  const PathMeasure({
    required this.occurrence,
    required this.startMs,
    required this.endMs,
  });

  /// Índice em `ScoreTimeline.measures` (ordem de execução).
  final int occurrence;
  final double startMs;
  final double endMs;
}

/// Um compasso lógico: um ou mais [PathMeasure] grudados (anacruse, compasso
/// partido). [number] é o que a tela mostra (1-based, contando lógicos).
class LogicalMeasure {
  const LogicalMeasure({
    required this.measures,
    required this.startMs,
    required this.endMs,
    required this.number,
  });

  final List<PathMeasure> measures;
  final double startMs;
  final double endMs;
  final int number;
}

/// O caminho: os compassos lógicos na ordem em que se lê, mais os índices
/// de compasso lógico antes dos quais há um salto na execução.
class TrailPath {
  const TrailPath({required this.logical, required this.jumps});

  final List<LogicalMeasure> logical;

  /// Índices lógicos antes dos quais há salto (ocorrências escolhidas não
  /// consecutivas em `ScoreTimeline.measures`). Vazio = contíguo.
  final List<int> jumps;

  bool get isContiguous => jumps.isEmpty;
  int get measureCount => logical.length;

  /// Compasso lógico que contém a ocorrência [occurrence], ou `null` se ela
  /// não está no caminho (repetição descartada, casa não final).
  int? logicalOf(int occurrence) {
    for (var i = 0; i < logical.length; i++) {
      for (final m in logical[i].measures) {
        if (m.occurrence == occurrence) return i;
      }
    }
    return null;
  }

  /// O número que a tela mostra (1-based, nos compassos do caminho) do
  /// compasso que contém a ocorrência [occurrence]; `null` fora do caminho.
  /// Mesma numeração da gaveta e do resumo (U07).
  int? numberOf(int occurrence) {
    final i = logicalOf(occurrence);
    return i == null ? null : logical[i].number;
  }

  /// Início (ms musicais) do compasso de número [number] do caminho.
  double? startMsOfNumber(int number) {
    for (final m in logical) {
      if (m.number == number) return m.startMs;
    }
    return null;
  }

  /// O caminho de [timeline], pelas regras do J00 (ver o topo do arquivo).
  static TrailPath fromTimeline(ScoreTimeline timeline) {
    final measures = timeline.measures;
    if (measures.isEmpty) {
      return const TrailPath(logical: [], jumps: []);
    }
    final quarters = measureQuarterLengths(timeline);
    final groups = logicalMeasureGroups([
      for (var i = 0; i < measures.length; i++)
        MeasureVisit(
          id: measures[i].id,
          isJump: measures[i].isJump,
          quarters: quarters[i],
        ),
    ], _documentOrder(timeline.document));

    // Contiguidade: as ocorrências escolhidas têm que ser consecutivas na
    // execução. Dois ritornelos seguidos dão salto mesmo em ordem de
    // documento consecutiva (a 2ª passagem do primeiro fica no meio).
    final jumps = <int>[];
    for (var i = 1; i < groups.length; i++) {
      if (groups[i].first != groups[i - 1].last + 1) jumps.add(i);
    }
    return TrailPath(logical: _logicalOf(groups, measures), jumps: jumps);
  }

  /// Os compassos lógicos (um por grupo de ocorrências), numerados a partir do
  /// primeiro.
  static List<LogicalMeasure> _logicalOf(
    List<List<int>> groups,
    List<MeasureInfo> measures,
  ) => [
    for (var i = 0; i < groups.length; i++)
      LogicalMeasure(
        measures: [
          for (final occurrence in groups[i])
            PathMeasure(
              occurrence: occurrence,
              startMs: measures[occurrence].startMs.toDouble(),
              endMs: measures[occurrence].endMs.toDouble(),
            ),
        ],
        startMs: measures[groups[i].first].startMs.toDouble(),
        endMs: measures[groups[i].last].endMs.toDouble(),
        number: i + 1,
      ),
  ];
}

/// Ordem de documento dos compassos: ids de `measure` em pré-ordem.
List<String> _documentOrder(VsbDocument document) {
  final order = <String>[];
  void walk(SceneNode node) {
    if (node.className == 'measure' && node.id != null) {
      if (!order.contains(node.id!)) order.add(node.id!);
    }
    for (final child in node.children) {
      if (child is SceneNode) walk(child);
    }
  }

  for (final page in document.pages) {
    walk(page.root);
  }
  return order;
}

/// Duração em semínimas de cada ocorrência (`q` final − `q` inicial), ou
/// `null` quando o timemap não dá para saber (sem `qstamp`).
///
/// Mesma fonte que `metronomeBeats` usa: os pontos (`tstamp`, `qstamp`) do
/// compasso, incluindo a entrada que abre o seguinte (`tstamp == endMs`)
/// como âncora do fim.
List<double?> measureQuarterLengths(ScoreTimeline timeline) =>
    spanQuarterLengths(
      [for (final e in timeline.entries) (ms: e.tstamp, quarters: e.qstamp)],
      [for (final m in timeline.measures) (startMs: m.startMs, endMs: m.endMs)],
    );
