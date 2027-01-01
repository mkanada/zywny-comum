// JZ08 (A06, J12) — o clique que volta: na primeira entrada depois de um trecho
// mudo, a distância entre o 1 do aluno e o 1 real, e quanto ele correu ou
// atrasou no trecho. Dart puro, em tempos.

import 'package:meta/meta.dart';
import 'package:zywny_comum/practice/meter_result.dart';
import 'package:zywny_music/click_plan.dart';

import 'click_turn.dart';

/// Até onde se procura o 1 do aluno, em tempos, quando a altura o identifica.
const kClickReturnReachBeats = 1.0; // (c) JZ41

/// Sem altura (só o ritmo), o alcance é menor, para não pegar o tempo vizinho.
const kClickReturnAnyReachBeats = 0.5; // (c) JZ41

/// Uma volta do clique no compasso [bar] (base 0). [ms] é o 1 do aluno menos o
/// 1 real (negativo: adiantado) e [percent] o andamento ganho (positivo) ou
/// perdido no trecho mudo; `null` sem ataque no 1.
@immutable
class ClickReturn {
  const ClickReturn(this.bar, {this.ms, this.percent});

  final int bar;
  final double? ms;
  final double? percent;
}

/// O metrônomo da forma: o `click:` e os tempos do compasso.
typedef ClickForm = ({ClickPlan plan, int beatsPerBar});

/// As voltas do clique de [form] numa forma com os ataques [expected]: uma por compasso
/// com clique depois de um mudo que peça um ataque no 1. [msPerBeat] são os ms
/// de relógio de um tempo.
List<ClickReturn> clickReturns({
  required ClickForm form,
  required List<ClickNote> expected,
  required List<ClickNote> played,
  required double msPerBeat,
}) {
  if (expected.isEmpty) return const [];
  final (:plan, :beatsPerBar) = form;
  final last = expected.map((e) => e.beat).reduce((a, b) => a > b ? a : b);
  bool audible(int bar) =>
      Iterable<int>.generate(beatsPerBar).any((k) => plan.sounds(bar, k));
  final returns = <ClickReturn>[];
  int? mutedFrom;
  for (var bar = 0; bar * beatsPerBar <= last; bar++) {
    if (!audible(bar)) {
      mutedFrom ??= bar;
      continue;
    }
    final from = mutedFrom;
    mutedFrom = null;
    if (from == null) continue;
    final one = (bar * beatsPerBar).toDouble();
    final wanted = [
      for (final e in expected)
        if ((e.beat - one).abs() < 1e-6) e,
    ];
    if (wanted.isEmpty) continue;
    final delta = _nearest(wanted, played, one);
    if (delta == null) {
      returns.add(ClickReturn(bar));
      continue;
    }
    final length = (bar - from) * beatsPerBar;
    returns.add(
      ClickReturn(
        bar,
        ms: delta * msPerBeat,
        percent: (length / (length + delta) - 1) * 100,
      ),
    );
  }
  return returns;
}

/// A distância, em tempos, do ataque tocado mais perto de [one] que um dos
/// [wanted] aceita; `null` sem nenhum no alcance.
double? _nearest(List<ClickNote> wanted, List<ClickNote> played, double one) {
  double? best;
  for (final want in wanted) {
    final reach = want.pitches.isEmpty
        ? kClickReturnAnyReachBeats
        : kClickReturnReachBeats;
    for (final note in played) {
      final delta = note.beat - one;
      if (delta.abs() > reach || !want.accepts(note)) continue;
      if (best == null || delta.abs() < best.abs()) best = delta;
    }
  }
  return best;
}

/// O medidor `click-return` (`pass`): a maior distância entre o 1 do aluno e o
/// 1 real nas voltas, contra [target] ms. Sem ataque em nenhum 1, não mede.
MeterResult clickReturnMeter(
  List<ClickReturn> returns,
  int target, {
  String Function(int bar)? numberOf,
  int Function(int bar)? measureOf,
}) {
  ClickReturn? worst;
  for (final back in returns) {
    final ms = back.ms;
    if (ms != null && (worst == null || ms.abs() > worst.ms!.abs())) {
      worst = back;
    }
  }
  if (worst == null) {
    return const MeterResult(
      id: 'click-return',
      value: double.nan,
      sentence: 'não houve um ataque no 1 da volta do clique para medir.',
    );
  }
  final ms = worst.ms!;
  final percent = worst.percent!.round();
  final drift = switch (percent) {
    0 => 'sem correr nem atrasar nos compassos sem clique',
    > 0 => 'você correu $percent% nos compassos sem clique',
    _ => 'você atrasou ${-percent}% nos compassos sem clique',
  };
  final where = ms.round() == 0
      ? 'no tempo'
      : ms < 0
      ? '${ms.abs().round()} ms antes'
      : '${ms.round()} ms depois';
  return MeterResult(
    id: 'click-return',
    value: ms.abs(),
    target: target.toDouble(),
    passed: ms.abs() <= target,
    sentence:
        'na volta, no compasso ${numberOf?.call(worst.bar) ?? '${worst.bar + 1}'}, '
        'o seu 1 caiu $where; $drift.',
    measures: [?measureOf?.call(worst.bar)],
  );
}
