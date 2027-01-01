// JZ07 — o plano do clique (`ClickPlan`) aplicado ao que cada executor tem na
// mão: as batidas de uma partitura e o compasso escrito de uma rodada com
// tempo. Dart puro.

import 'package:zywny_audio/metronome.dart';
import 'package:zywny_music/click_plan.dart';

/// Os cliques de [beats] que [plan] deixa soar, com o acento dele. O compasso
/// se conta a partir de [fromMeasure] (o primeiro que se toca): a anacruse vai
/// junto com o primeiro compasso inteiro, e os tempos dela são os do fim do
/// compasso.
List<Beat> clickedBeats(
  List<Beat> beats,
  ClickPlan plan, {
  int fromMeasure = 0,
}) {
  // `all` é o metrônomo sem a chave, com o forte que ele já tem na anacruse.
  if (plan == const ClickPlan.all()) return beats;
  final full = fullBarBeats(beats);
  final sizes = <int, int>{};
  for (final b in beats) {
    sizes[b.measure] = (sizes[b.measure] ?? 0) + 1;
  }
  final first = beats.isEmpty ? 0 : beats.first.measure;
  final pickup = fromMeasure == first && (sizes[first] ?? full) < full;
  final clicked = <Beat>[];
  var measure = -1;
  var k = 0;
  for (final b in beats) {
    k = b.measure == measure ? k + 1 : 0;
    measure = b.measure;
    var bar = b.measure - fromMeasure;
    var beat = k;
    if (pickup) {
      if (bar == 0) beat += full - sizes[measure]!;
      if (bar > 0) bar -= 1;
    }
    if (bar < 0) continue;
    if (!plan.sounds(bar, beat)) continue;
    clicked.add(
      Beat(b.ms, accent: plan.accents(bar, beat), measure: b.measure),
    );
  }
  return clicked;
}

/// A régua em tempos de uma partitura (JZ08): o tempo 0 é o primeiro do
/// primeiro compasso cheio a partir de [fromMeasure] (a anacruse fica antes),
/// para casar os ms da execução com os compassos do [ClickPlan].
class BeatGrid {
  BeatGrid(List<Beat> beats, {int fromMeasure = 0})
    : beatsPerBar = fullBarBeats(beats),
      _beats = [
        for (final b in beats)
          if (b.measure >= fromMeasure) b,
      ] {
    var size = 0;
    for (final b in _beats) {
      if (b.measure != _beats.first.measure) break;
      size++;
    }
    _origin = size < beatsPerBar ? size : 0;
  }

  final int beatsPerBar;
  final List<Beat> _beats;
  int _origin = 0;

  bool get isEmpty => _beats.length < 2;

  /// Os ms musicais de um tempo, pela mediana.
  double get msPerBeat {
    final gaps = [
      for (var i = 1; i < _beats.length; i++) _beats[i].ms - _beats[i - 1].ms,
    ]..sort();
    return gaps[gaps.length ~/ 2];
  }

  /// O tempo do instante [ms], interpolado entre as batidas (e além das
  /// pontas, no passo delas).
  double beatAt(double ms) {
    var i = _beats.lastIndexWhere((b) => b.ms <= ms);
    if (i < 0) i = 0;
    if (i > _beats.length - 2) i = _beats.length - 2;
    final from = _beats[i].ms;
    return i - _origin + (ms - from) / (_beats[i + 1].ms - from);
  }

  /// Os ms musicais do tempo [beat].
  double msAt(double beat) {
    final at = beat + _origin;
    var i = at.floor();
    if (i < 0) i = 0;
    if (i > _beats.length - 2) i = _beats.length - 2;
    return _beats[i].ms + (at - i) * (_beats[i + 1].ms - _beats[i].ms);
  }

  /// A ocorrência do compasso (da partitura) que o compasso [bar] da régua é.
  int measureOf(int bar) {
    var i = bar * beatsPerBar + _origin;
    if (i >= _beats.length) i = _beats.length - 1;
    return _beats[i < 0 ? 0 : i].measure;
  }
}

/// Os tempos do compasso cheio: a quantidade mais comum entre os compassos.
int fullBarBeats(List<Beat> beats) {
  final perMeasure = <int, int>{};
  for (final b in beats) {
    perMeasure[b.measure] = (perMeasure[b.measure] ?? 0) + 1;
  }
  final count = <int, int>{};
  for (final n in perMeasure.values) {
    count[n] = (count[n] ?? 0) + 1;
  }
  var full = 0;
  var best = 0;
  for (final MapEntry(key: size, value: times) in count.entries) {
    if (times > best || (times == best && size > full)) {
      full = size;
      best = times;
    }
  }
  return full;
}
