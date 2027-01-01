// JZ08 (A06, J11) — o clique que vira: o aluno passou a sentir o 1 um tempo
// antes ou depois do lugar. Dart puro, em tempos: quem chama converte as teclas
// e o que se esperava para a mesma régua (`ChartSession` e o
// `ScoreRoundRunner`).

import 'dart:math';

import 'package:meta/meta.dart';
import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_comum/practice/meter_result.dart';

/// Os compassos de cada janela comparada.
const kClickTurnWindowBars = 2; // (c) JZ41

/// Quanto a grade deslocada tem de encaixar a mais que a certa, em fração dos
/// ataques esperados da janela.
const kClickTurnMargin = 0.25; // (c) JZ41

/// O encaixe mínimo da grade deslocada, na mesma fração.
const kClickTurnMinFit = 0.5; // (c) JZ41

/// Abaixo destes ataques esperados numa janela não há veredito.
const kClickTurnMinNotes = 4; // (c) JZ41

/// A folga de um ataque em relação à grade, em ms de relógio.
const kClickTurnToleranceMs = 150.0; // (c) JZ41

/// A folga nunca passa desta fração do tempo (no andamento rápido, 150 ms
/// seriam meio tempo, e as duas grades se confundiriam).
const kClickTurnMaxToleranceBeats = 0.4; // (c) JZ41

/// A folga em tempos num andamento de [msPerBeat] ms de relógio por tempo.
double clickToleranceBeats(double msPerBeat) =>
    min(kClickTurnToleranceMs / msPerBeat, kClickTurnMaxToleranceBeats);

/// Um ataque, esperado ou tocado, no tempo [beat] (tempos desde o primeiro
/// compasso cheio). [pitches] vazio aceita qualquer altura; com alturas, o
/// esperado só casa com quem toca uma delas. [hand] separa as mãos quando os
/// dois lados a dizem.
@immutable
class ClickNote {
  const ClickNote(this.beat, {this.pitches = const {}, this.hand});

  final double beat;
  final Set<int> pitches;
  final Hand? hand;

  bool accepts(ClickNote played) =>
      (hand == null || played.hand == null || hand == played.hand) &&
      (pitches.isEmpty || pitches.any(played.pitches.contains));
}

/// Uma virada: o compasso (base 0) em que começou, para que lado o aluno foi
/// ([shift] -1 adiantado, 1 atrasado) e o tempo em que a janela que a
/// confirmou acaba.
@immutable
class ClickTurn {
  const ClickTurn({
    required this.bar,
    required this.shift,
    required this.decidedAt,
  });

  final int bar;
  final int shift;
  final double decidedAt;

  @override
  String toString() => 'ClickTurn(compasso $bar, $shift, em $decidedAt)';
}

/// Acompanha a rodada janela a janela. A virada pede duas janelas seguidas em
/// que a mesma grade deslocada encaixa melhor; na dúvida (poucos ataques, grade
/// igual à deslocada, aluno parado), não afirma nada.
class ClickTurnTracker {
  ClickTurnTracker({required this.beatsPerBar, required this.tolerance})
    : assert(beatsPerBar > 0);

  final int beatsPerBar;

  /// A folga de cada ataque, em tempos ([clickToleranceBeats]).
  final double tolerance;

  final List<ClickTurn> turns = [];

  /// Alguma janela pôde ser julgada? Sem isso, "não virou" também não se diz.
  bool judged = false;

  double _from = 0;
  int _shift = 0;
  int _bar = 0;

  /// O lado da virada já dita, para não repeti-la enquanto o aluno segue nele.
  int _told = 0;

  /// Julga as janelas que acabam até [upToBeat] e devolve a primeira virada
  /// nova; `null` sem ela.
  ClickTurn? advance(
    List<ClickNote> expected,
    List<ClickNote> played, {
    required double upToBeat,
  }) {
    if (expected.isEmpty) return null;
    final last = expected.map((e) => e.beat).reduce(max);
    final size = (kClickTurnWindowBars * beatsPerBar).toDouble();
    while (_from <= last && _from + size + tolerance <= upToBeat) {
      final start = _from;
      final end = start + size;
      _from = end;
      final shift = _shiftOf(expected, played, start, end);
      if (shift == 0) {
        _shift = 0;
        _told = 0;
        continue;
      }
      if (shift == _told) continue;
      if (shift != _shift) {
        _shift = shift;
        _bar = _firstBar(expected, played, start, shift);
        continue;
      }
      _shift = 0;
      _told = shift;
      final turn = ClickTurn(bar: _bar, shift: shift, decidedAt: end);
      turns.add(turn);
      return turn;
    }
    return null;
  }

  /// A contagem voltou: daqui ([beat], o começo de um compasso) se julga de
  /// novo.
  void restart(double beat) {
    _from = beat;
    _shift = 0;
    _told = 0;
  }

  /// O lado em que a janela encaixa melhor que a grade certa, ou 0.
  int _shiftOf(
    List<ClickNote> expected,
    List<ClickNote> played,
    double start,
    double end,
  ) {
    final window = _within(expected, start, end);
    final n = window.length;
    if (n < kClickTurnMinNotes) return 0;
    var best = 0;
    var bestHits = 0;
    final right = _hits(window, played, 0);
    var comparable = false;
    var heard = right;
    for (final shift in const [-1, 1]) {
      // A grade que se confunde com a certa não serve de prova.
      if (_hits(window, expected, shift) >= n * (1 - kClickTurnMargin)) {
        continue;
      }
      comparable = true;
      final hits = _hits(window, played, shift);
      heard = max(heard, hits);
      if (hits - right >= n * kClickTurnMargin &&
          hits >= n * kClickTurnMinFit &&
          hits > bestHits) {
        best = shift;
        bestHits = hits;
      }
    }
    if (comparable && heard >= n * kClickTurnMinFit) judged = true;
    return best;
  }

  /// O primeiro compasso da janela que começa em [start] em que a grade
  /// deslocada já encaixa melhor.
  int _firstBar(
    List<ClickNote> expected,
    List<ClickNote> played,
    double start,
    int shift,
  ) {
    for (var k = 0; k < kClickTurnWindowBars; k++) {
      final from = start + k * beatsPerBar;
      final window = _within(expected, from, from + beatsPerBar);
      if (_hits(window, played, shift) > _hits(window, played, 0)) {
        return (from / beatsPerBar).round();
      }
    }
    return (start / beatsPerBar).round();
  }

  static List<ClickNote> _within(
    List<ClickNote> notes,
    double start,
    double end,
  ) => [
    for (final note in notes)
      if (note.beat >= start - 1e-6 && note.beat < end - 1e-6) note,
  ];

  /// Quantos de [window] têm quem os toque na grade deslocada em [shift]
  /// tempos; cada ataque de [played] vale uma vez.
  int _hits(List<ClickNote> window, List<ClickNote> played, int shift) {
    final used = <int>{};
    var hits = 0;
    for (final want in window) {
      final beat = want.beat + shift;
      var best = -1;
      var gap = tolerance + 1e-6;
      for (var i = 0; i < played.length; i++) {
        final d = (played[i].beat - beat).abs();
        if (d > gap || used.contains(i) || !want.accepts(played[i])) continue;
        best = i;
        gap = d;
      }
      if (best < 0) continue;
      used.add(best);
      hits++;
    }
    return hits;
  }
}

/// O medidor `click-turn` (`pass`): quantas viradas, com o compasso de cada uma
/// ([numberOf] dá o número que o aluno vê; [measureOf], a ocorrência na
/// partitura). Sem nada julgado, não mede.
MeterResult clickTurnMeter(
  ClickTurnTracker tracker,
  int target, {
  String Function(int bar)? numberOf,
  int Function(int bar)? measureOf,
}) {
  final turns = tracker.turns;
  if (turns.isEmpty && !tracker.judged) {
    return const MeterResult(
      id: 'click-turn',
      value: double.nan,
      sentence: 'não deu para saber se o clique virou.',
    );
  }
  final numbers = [
    for (final turn in turns) numberOf?.call(turn.bar) ?? '${turn.bar + 1}',
  ];
  final sentence = switch (numbers.length) {
    0 => 'o clique não virou.',
    1 =>
      'virou no compasso ${numbers.first}: você passou a sentir o clique no '
          '1 e no 3.',
    _ =>
      'virou nos compassos ${numbers.sublist(0, numbers.length - 1).join(', ')} '
          'e ${numbers.last}: você passou a sentir o clique no 1 e no 3.',
  };
  return MeterResult(
    id: 'click-turn',
    value: turns.length.toDouble(),
    target: target.toDouble(),
    passed: turns.length <= target,
    sentence: sentence,
    measures: [for (final turn in turns) ?measureOf?.call(turn.bar)],
  );
}
