// EX07 e EX24: os medidores. Cada um é uma função pura de [MeterInput] (o
// escrito, a gravação, o casamento e as marcas) que devolve um [MeterResult].
// Sem dado para medir, o valor é `NaN` e o medidor não reprova. Os alvos vêm
// do `pass` do autor (EX08); só a % da dinâmica é fixa (kDynamicsTarget). Os
// limiares de legato, staccato e pedal seguem os provisórios do EX07
// (D-EXE-LIMIARES, ainda aberta: a calibração com o teclado é manual). Os ms
// de parede são os musicais divididos pelo andamento, como no PracticeReport.

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:zywny_audio/performance_track.dart';

import 'expression_marks.dart';
import 'meter_result.dart';
import 'performance_capture.dart';
import 'practice_report.dart';

export 'meter_result.dart';

/// Limiares provisórios (EX07, tabela).
const double kLegatoHoleMs = -20;
const double kLegatoBlurMs = 80;
const double kLegatoBlurShare = 0.25;
const double kStaccatoShare = 0.6;
const double kDynamicsStepVelocity = 12;
const double kPedalSmearBeforeMs = 30;
const double kPedalSmearAfterMs = 250;
const double kPedalGapAfterMs = 400;

/// Galope (JZ13): a segunda colcheia depois de [kGallopPosition]% do tempo e
/// soando menos de [kGallopSoundShare] do que resta dele. É só retorno.
const double kGallopPosition = 72; // (c) JZ41
const double kGallopSoundShare = 0.6; // (c) JZ41

/// Onde, dentro do tempo (0 a 1), a segunda nota ainda é uma colcheia do
/// contratempo (do reto ao swing mais fundo).
const double kOffbeatFrom = 0.4; // (c) JZ41
const double kOffbeatTo = 0.8; // (c) JZ41

/// Duas notas são "a mesma nota" (um pedal que chega com o acorde, um compasso
/// que começa) quando os ataques distam menos de isto, em ms musicais.
const double kSameInstantMs = 1;

/// Sem pausa entre duas notas seguidas (o fim de uma é o começo da outra).
const double kNoRestMs = 1;

/// Igualdade (EX24): quantas notas de cada lado fazem a vizinhança, o mínimo
/// de notas comparadas e a partir de quanto se fala de um dedo.
const int kEvennessSide = 2;
const int kEvennessMinNotes = 8;
const int kEvennessFingerNotes = 4;
const double kEvennessFingerVelocity = 5;

/// "Notas juntas" (EX24): o percentil do espalhamento que vira o valor.
const double kTogetherPercentile = 0.8;

/// A voz que o `balance` destaca (`balance-voice`, EX24). Sem a chave, vale a
/// melodia de sempre: a pauta de cima ou a nota mais aguda.
enum BalanceVoice {
  top,
  middle,
  bottom,
  right,
  left;

  static BalanceVoice? parse(String? wire) {
    for (final voice in values) {
      if (voice.name == wire) return voice;
    }
    return null;
  }
}

/// Os dados que os medidores leem. [matches] é o que a conferência casou;
/// [track] e [staves] dizem o escrito que o aluno toca; [capture] é a
/// gravação inteira (para o pedal e as velocities).
@immutable
class MeterInput {
  const MeterInput({
    required this.track,
    required this.staves,
    required this.capture,
    required this.matches,
    this.marks = ExpressionMarks.empty,
    this.speed = 1,
    this.measureAt,
    this.legatoRequested = false,
    this.pedalRequested = false,
    this.harmonyChangesMs = const [],
    this.beatsMs = const [],
    this.report,
    this.chorusStarts = const [],
    this.roundDone = false,
    this.balanceVoice,
    this.steadinessStaves,
    this.measureSpanOf,
    this.jumps = const [],
  }) : assert(speed > 0);

  final PerformanceTrack track;
  final Set<int> staves;
  final PerformanceCapture capture;
  final List<MatchedNote> matches;
  final ExpressionMarks marks;

  /// Andamento da sessão: os ms de parede são os musicais divididos por ele.
  final double speed;

  /// Compasso (ocorrência, índice de `ScoreTimeline.measures`) de um ms
  /// musical. `null`: tudo cai no compasso 0.
  final int Function(double ms)? measureAt;

  /// O `pass` pede legato: sem ligadura de expressão, vale o par seguido.
  final bool legatoRequested;

  /// O `pass` pede pedal.
  final bool pedalRequested;

  /// Instantes (ms musicais) das trocas de harmonia. Vazio: as do pedal
  /// escrito no arquivo.
  final List<double> harmonyChangesMs;

  /// Inícios dos tempos (ms musicais) para o swing: cada tempo vai do seu
  /// início ao seguinte.
  final List<double> beatsMs;

  /// O resumo da rodada, com os erros de cada compasso (para as voltas).
  final PracticeReport? report;

  /// Compasso (ocorrência) em que cada volta da forma começa.
  final List<int> chorusStarts;

  /// A rodada acabou: a última volta conta como completa.
  final bool roundDone;

  /// A voz que o equilíbrio destaca (EX24); `null` é a melodia de sempre.
  final BalanceVoice? balanceVoice;

  /// As pautas da mão que o `steadiness` mede (`hand:`, JZ13): `null` são
  /// todas; vazio, a mão não está na rodada.
  final Set<int>? steadinessStaves;

  /// O começo e o fim escritos de cada compasso (ocorrência), em ms musicais.
  /// Só o [meterRubato] lê, para dizer quanto durou.
  final ({double startMs, double endMs}) Function(int measure)? measureSpanOf;

  /// Os saltos do caminho (casas, voltas) dentro do trecho: o [meterRubato]
  /// não conta o que se pula.
  final List<({double startMs, double endMs})> jumps;
}

/// Os medidores, na ordem da tabela do EX07 e depois os do EX24. [targets] dá o alvo de cada
/// um pelo id, e [swing] a faixa da razão; sem alvo, o medidor mostra o número
/// e não reprova.
List<MeterResult> allMeters(
  MeterInput input, {
  Map<String, double> targets = const {},
  (int, int)? swing,
  (int, int)? offbeat,
}) => [
  meterLegato(input, target: targets['legato']),
  meterStaccato(input, target: targets['staccato']),
  meterDynamics(input, target: targets['dynamics']),
  meterBalance(input, target: targets['balance']),
  meterPedal(input, target: targets['pedal']),
  meterSteadiness(input, target: targets['steadiness']),
  meterSwing(input, range: swing),
  meterAccents(input, target: targets['accents']),
  meterChoruses(input, target: targets['choruses']),
  meterEvenness(input, target: targets['evenness']),
  meterTogether(input, target: targets['together']),
  meterOffbeat(input, range: offbeat),
  meterFill(input, target: targets['fill']),
];

/// Quantos compassos o [meterRubato] pede para ter uma média.
const int kRubatoMinMeasures = 3; // (c) JZ41

/// O andamento flexível (JZ13b, `rubato: 80-130`): o aluno toca no tempo dele,
/// e cada compasso dura, contra a média dos OUTROS compassos medidos, na
/// proporção do escrito (o próprio fica de fora, para não puxar a média dele).
/// Um compasso vai do primeiro ataque dele ao primeiro do seguinte; o último (e
/// o que não tem ataque no começo) usa os ataques que tiver. Trecho escrito
/// menor que um tempo não se mede; menos de [kRubatoMinMeasures] compassos
/// medidos, não mediu. O valor é a % do compasso mais distante da faixa.
MeterResult meterRubato(MeterInput input, {required (int, int) range}) {
  const id = 'rubato';
  double writtenAt(double ms) {
    var skipped = 0.0;
    for (final jump in input.jumps) {
      if (jump.endMs <= ms + kSameInstantMs) {
        skipped += jump.endMs - jump.startMs;
      }
    }
    return ms - skipped;
  }

  // Cada ataque escrito e quando o aluno o começou.
  final played = <double, double>{};
  for (final m in input.matches) {
    final at = played[m.written.onMs];
    if (at == null || m.played.onMs < at) {
      played[m.written.onMs] = m.played.onMs;
    }
  }
  final onsets = played.keys.toList()..sort();
  final firsts = <(int, double)>[];
  final lasts = <int, double>{};
  for (final on in onsets) {
    final measure = _measureOf(input, on);
    if (firsts.isEmpty || firsts.last.$1 != measure) firsts.add((measure, on));
    lasts[measure] = on;
  }
  final beats = input.beatsMs;
  final minimum = beats.length > 1
      ? (beats.last - beats.first) / (beats.length - 1) - kSameInstantMs
      : 0.0;
  final rates = <int, double>{};
  for (var i = 0; i < firsts.length; i++) {
    final (measure, from) = firsts[i];
    final to = i + 1 < firsts.length ? firsts[i + 1].$2 : lasts[measure]!;
    final written = writtenAt(to) - writtenAt(from);
    final took = played[to]! - played[from]!;
    if (written <= 0 || written < minimum || took <= 0) continue;
    rates[measure] = took / written;
  }
  if (rates.length < kRubatoMinMeasures) return _nothing(id);
  final sum = rates.values.reduce((a, b) => a + b);
  final (low, high) = range;
  double percent(int measure) =>
      rates[measure]! * 100 * (rates.length - 1) / (sum - rates[measure]!);
  double outside(int measure) {
    final p = percent(measure);
    return p < low
        ? low - p
        : p > high
        ? p - high
        : 0;
  }

  var worst = rates.keys.first;
  for (final measure in rates.keys) {
    final more = outside(measure) - outside(worst);
    final farther =
        (percent(measure) - 100).abs() > (percent(worst) - 100).abs();
    if (more > 0 || (more == 0 && farther)) worst = measure;
  }
  final out = _sorted([
    for (final measure in rates.keys)
      if (outside(measure) > 0) measure,
  ]);
  final span = input.measureSpanOf?.call(worst);
  final seconds = span == null
      ? null
      : rates[worst]! * (span.endMs - span.startMs) / input.speed / 1000;
  final lasted = seconds == null
      ? ''
      : ' durou ${seconds.toStringAsFixed(1).replaceAll('.', ',')} s,';
  return MeterResult(
    id: id,
    value: percent(worst),
    range: range,
    passed: out.isEmpty,
    measures: out,
    sentence:
        'o compasso ${worst + 1}$lasted ${percent(worst).round()}% da média dos outros '
        '(a faixa é $low-$high%)'
        '${out.length > 1 ? '; ${out.length} compassos fora' : ''}.',
  );
}

/// Legato: a sobreposição `s = off(a) − on(b)` de cada par de notas seguidas
/// da mesma pauta que a partitura liga. Buraco se `s` passa de −20 ms, borrão
/// se passa de `max(80 ms, 25% da duração escrita de a)`. Passa o percentual
/// de ligações limpas.
MeterResult meterLegato(MeterInput input, {double? target}) {
  const id = 'legato';
  final byKey = _matchesByKey(input.matches);
  var total = 0, holes = 0, blurs = 0;
  final measures = <int>{};
  for (final (a, b) in _legatoPairs(input)) {
    final ma = byKey[_keyOf(a)], mb = byKey[_keyOf(b)];
    final endA = ma?.played.offMs;
    if (ma == null || mb == null || endA == null) continue;
    total++;
    final overlap = (endA - mb.played.onMs) / input.speed;
    final blurLimit = math.max(
      kLegatoBlurMs,
      kLegatoBlurShare * (a.offMs - a.onMs) / input.speed,
    );
    if (overlap < kLegatoHoleMs) {
      holes++;
      measures.add(_measureOf(input, b.onMs));
    } else if (overlap > blurLimit) {
      blurs++;
      measures.add(_measureOf(input, b.onMs));
    }
  }
  if (total == 0) return _nothing(id);
  final clean = total - holes - blurs;
  final list = _sorted(measures);
  return _judged(
    id,
    clean * 100 / total,
    '$clean de $total ligações limpas'
    '${holes > 0 ? '; $holes com buraco' : ''}'
    '${blurs > 0 ? '; $blurs borradas' : ''}'
    '${_atMeasures(list)}.',
    _Goal(target: target, measures: list),
  );
}

/// Staccato: a nota marcada tem de soar no máximo 60% da duração escrita.
/// Passa o percentual de notas curtas. Sem marcas de staccato, nada a medir.
MeterResult meterStaccato(MeterInput input, {double? target}) {
  const id = 'staccato';
  var total = 0, short = 0;
  final measures = <int>{};
  for (final m in input.matches) {
    if (!input.marks.staccato.contains(m.written.id)) continue;
    final endPlayed = m.played.offMs;
    final written = m.written.offMs - m.written.onMs;
    if (endPlayed == null || written <= 0) continue;
    total++;
    if (endPlayed - m.played.onMs <= kStaccatoShare * written) {
      short++;
    } else {
      measures.add(_measureOf(input, m.written.onMs));
    }
  }
  if (total == 0) return _nothing(id);
  final list = _sorted(measures);
  final long = total - short;
  return _judged(
    id,
    short * 100 / total,
    '$short de $total staccatos soaram curtos'
    '${long > 0 ? '; $long soaram longos' : ''}${_atMeasures(list)}.',
    _Goal(target: target, measures: list),
  );
}

/// Dinâmica: a velocity mediana de cada trecho de dinâmica escrita. Entre dois
/// trechos vizinhos de marca diferente, a ordem tem de seguir a das marcas e a
/// diferença ter pelo menos 12. No crescendo e no diminuendo, a inclinação da
/// velocity no trecho tem de ter o sinal certo. Passa o percentual de trechos
/// certos.
MeterResult meterDynamics(MeterInput input, {double? target}) {
  const id = 'dynamics';
  if (input.matches.isEmpty) return _nothing(id);
  if (_keyboardSilent(input)) return _silentKeyboard(id);
  final levels = _levelChecks(input);
  final wedges = _wedgeChecks(input);
  final checked = levels.checked + wedges.checked;
  if (checked == 0) return _nothing(id);
  final right = levels.right + wedges.right;
  final list = _sorted({...levels.measures, ...wedges.measures});
  return _judged(
    id,
    right * 100 / checked,
    '$right de $checked trechos de dinâmica certos${_atMeasures(list)}.',
    _Goal(target: target, measures: list),
  );
}

/// As contas de um critério de dinâmica: quantas verificações, quantas certas
/// e em que compassos a errada caiu.
typedef _Tally = ({int checked, int right, Set<int> measures});

/// Dinâmica por nível: entre dois trechos de marca diferente (fora das
/// cunhas), a ordem tem de seguir a das marcas e a diferença ter pelo menos 12.
_Tally _levelChecks(MeterInput input) {
  var checked = 0, right = 0;
  final measures = <int>{};
  final marks = [...input.marks.dynamics]
    ..sort((a, b) => a.atMs.compareTo(b.atMs));
  final wedges = input.marks.wedges;
  ({double median, DynamicLevel level})? previous;
  for (var i = 0; i < marks.length; i++) {
    final from = marks[i].atMs;
    final to = i + 1 < marks.length ? marks[i + 1].atMs : double.infinity;
    final notes = [
      for (final m in input.matches)
        if (m.written.onMs >= from &&
            m.written.onMs < to &&
            !_inWedge(wedges, m.written.onMs))
          m,
    ];
    if (notes.isEmpty) continue;
    final median = _median(_velocities(notes));
    final level = marks[i].level;
    final before = previous;
    if (before != null && before.level != level) {
      checked++;
      final diff = median - before.median;
      final rightWay = level.index > before.level.index ? diff > 0 : diff < 0;
      if (rightWay && diff.abs() >= kDynamicsStepVelocity) {
        right++;
      } else {
        measures.add(_measureOf(input, from));
      }
    }
    previous = (median: median, level: level);
  }
  return (checked: checked, right: right, measures: measures);
}

/// Dinâmica nas cunhas: no crescendo e no diminuendo, a inclinação da velocity
/// no trecho tem de ter o sinal certo.
_Tally _wedgeChecks(MeterInput input) {
  var checked = 0, right = 0;
  final measures = <int>{};
  for (final wedge in input.marks.wedges) {
    final points = [
      for (final m in input.matches)
        if (m.written.onMs >= wedge.startMs && m.written.onMs < wedge.endMs) m,
    ];
    if (points.length < 2) continue;
    final slope = _slope(points);
    if (slope.isNaN) continue;
    checked++;
    if (wedge.crescendo ? slope > 0 : slope < 0) {
      right++;
    } else {
      measures.add(_measureOf(input, wedge.startMs));
    }
  }
  return (checked: checked, right: right, measures: measures);
}

/// Equilíbrio: a velocity mediana da voz destacada menos a das outras notas,
/// em cada ataque simultâneo. Sem [MeterInput.balanceVoice], a voz é a
/// melodia: a pauta de cima quando o acorde passa de uma pauta; dentro de uma
/// pauta, a nota mais aguda. O valor é a mediana dessas diferenças.
MeterResult meterBalance(MeterInput input, {double? target}) {
  const id = 'balance';
  if (input.matches.isEmpty) return _nothing(id);
  if (_keyboardSilent(input)) return _silentKeyboard(id);
  final diffs = <({double diff, int measure})>[];
  for (final chord in _groupByOnset(input.matches).values) {
    if (chord.length < 2) continue;
    final melody = _voiceOf(chord, input.balanceVoice);
    final rest = [
      for (final m in chord)
        if (!melody.contains(m)) m,
    ];
    if (melody.isEmpty || rest.isEmpty) continue;
    diffs.add((
      diff: _median(_velocities(melody)) - _median(_velocities(rest)),
      measure: _measureOf(input, chord.first.written.onMs),
    ));
  }
  if (diffs.isEmpty) return _nothing(id);
  final value = _median([for (final d in diffs) d.diff]);
  final list = _sorted({
    for (final d in diffs)
      if (d.diff < (target ?? 0)) d.measure,
  });
  return _judged(
    id,
    value,
    '${_balanceSentence(value, input.balanceVoice)}'
    '${target == null ? '' : ' (alvo ${target.round()})'}'
    '${_atMeasures(list)}.',
    _Goal(target: target, measures: list),
  );
}

/// Equilíbrio sem ataques simultâneos (JZ13, `play-lead-sheet`): a velocity
/// mediana das notas da melodia menos a das do acompanhamento, na rodada toda.
MeterResult meterMelodyOver(
  List<int> melody,
  List<int> rest, {
  double? target,
}) {
  const id = 'balance';
  if (melody.isEmpty || rest.isEmpty) return _nothing(id);
  final all = [...melody, ...rest];
  if (all.toSet().length == 1) return _silentKeyboard(id);
  final value =
      _median([for (final v in melody) v.toDouble()]) -
      _median([for (final v in rest) v.toDouble()]);
  return _judged(
    id,
    value,
    '${_balanceSentence(value, null)}'
    '${target == null ? '' : ' (alvo ${target.round()})'}.',
    _Goal(target: target),
  );
}

String _balanceSentence(double value, BalanceVoice? voice) {
  final amount = value.abs().round();
  if (voice == null) {
    return value >= 0
        ? 'a melodia sai $amount de força acima do acompanhamento'
        : 'o acompanhamento sai $amount acima da melodia';
  }
  final name = switch (voice) {
    BalanceVoice.top => 'a nota de cima',
    BalanceVoice.middle => 'a nota do meio',
    BalanceVoice.bottom => 'a nota de baixo',
    BalanceVoice.right => 'a mão direita',
    BalanceVoice.left => 'a mão esquerda',
  };
  return '$name sai $amount de força '
      '${value >= 0 ? 'acima' : 'abaixo'} das outras';
}

/// Pedal: em cada troca de harmonia, o pedal não pode ficar abaixado sem
/// subir entre `on − 30 ms` e `on + 250 ms` (borrão), nem ficar em cima sem
/// descer até `on + 400 ms` (buraco). `on` é o ataque tocado do acorde novo.
/// Sem pedal chegado do teclado, diz que ele está desligado (se o `pass` pede
/// pedal) ou não diz nada.
MeterResult meterPedal(MeterInput input, {double? target}) {
  const id = 'pedal';
  final pedals = input.capture.pedals;
  if (pedals.isEmpty) {
    return input.pedalRequested
        ? MeterResult(
            id: id,
            value: double.nan,
            sentence: 'nenhum pedal chegou do teclado; ele está ligado?',
          )
        : _nothing(id);
  }
  var total = 0, smears = 0, gaps = 0;
  final measures = <int>{};
  for (final change in _harmonyChanges(input)) {
    final on = _firstPlayedOnset(input, change);
    if (on == null) continue;
    total++;
    final before = on - kPedalSmearBeforeMs;
    final downBefore = _pedalDownAt(pedals, before);
    final lifted = pedals.any(
      (p) => !p.down && p.atMs > before && p.atMs <= on + kPedalSmearAfterMs,
    );
    final downAfter = pedals.any(
      (p) => p.down && p.atMs >= before && p.atMs <= on + kPedalGapAfterMs,
    );
    if (downBefore && !lifted) {
      smears++;
      measures.add(_measureOf(input, change));
    } else if (!downBefore && !downAfter) {
      gaps++;
      measures.add(_measureOf(input, change));
    }
  }
  if (total == 0) return _nothing(id);
  final list = _sorted(measures);
  return _judged(
    id,
    (total - smears - gaps) * 100 / total,
    '${total - smears - gaps} de $total trocas de pedal limpas'
    '${smears > 0 ? '; $smears borradas' : ''}'
    '${gaps > 0 ? '; $gaps com buraco' : ''}${_atMeasures(list)}.',
    _Goal(target: target, measures: list),
  );
}

/// Regularidade: o desvio-padrão do atraso de cada nota casada (a conta do
/// PracticeReport), e a média, que diz se o aluno corre (negativa) ou arrasta
/// (positiva). Quanto menor, melhor.
MeterResult meterSteadiness(MeterInput input, {double? target}) {
  const id = 'steadiness';
  final staves = input.steadinessStaves;
  final deltas = [
    for (final m in input.matches)
      if (staves == null || staves.contains(m.written.staff))
        (m.played.onMs - m.written.onMs) / input.speed,
  ];
  if (deltas.isEmpty) return _nothing(id);
  final sd = stdDevOf(deltas);
  final mean = deltas.reduce((a, b) => a + b) / deltas.length;
  final lean = mean.abs() < 1
      ? 'no tempo'
      : mean < 0
      ? 'corre ${mean.abs().round()} ms em média'
      : 'arrasta ${mean.round()} ms em média';
  return _judged(
    id,
    sd,
    'desvio de ${sd.round()} ms; $lean.',
    _Goal(target: target, lowerIsBetter: true),
  );
}

/// Swing: em cada tempo com exatamente duas colcheias escritas, a posição da
/// segunda (`(on(2ª) − início do tempo) / duração do tempo`, em %). 50 é reto,
/// 67 é tercina. Passa a mediana; com [range] (`swing: 60-70`), a mediana tem
/// de cair dentro da faixa.
MeterResult meterSwing(MeterInput input, {(int, int)? range}) {
  const id = 'swing';
  final beats = input.beatsMs;
  final written = _writtenOf(input);
  final ratios = <double>[];
  final sounds = <double>[];
  for (var k = 0; k + 1 < beats.length; k++) {
    final start = beats[k], end = beats[k + 1];
    // Com folga: o tempo do metrônomo é fracionário e o ataque do `midi` pode
    // vir arredondado para pouco antes dele.
    final onsets = _onsets([
      for (final e in written)
        if (e.onMs >= start - kSameInstantMs && e.onMs < end - kSameInstantMs)
          e,
    ]);
    if (onsets.length != 2) continue;
    final second = onsets[1].first.onMs;
    MatchedNote? played;
    for (final m in input.matches) {
      if ((m.written.onMs - second).abs() < kSameInstantMs) {
        played = m;
        break;
      }
    }
    if (played == null) continue;
    ratios.add((played.played.onMs - start) * 100 / (end - start));
    final off = played.played.offMs;
    if (off != null && played.played.onMs < end) {
      sounds.add((off - played.played.onMs) / (end - played.played.onMs));
    }
  }
  if (ratios.isEmpty) return _nothing(id);
  final value = _median(ratios);
  final passed = range == null ? null : value >= range.$1 && value <= range.$2;
  final gallop =
      value > kGallopPosition &&
      sounds.isNotEmpty &&
      _median(sounds) < kGallopSoundShare;
  return MeterResult(
    id: id,
    value: value,
    passed: passed,
    range: range,
    sentence:
        'a segunda colcheia cai em ${value.round()}% do tempo '
        '(50 = reto, 67 = tercina), em ${ratios.length} '
        '${ratios.length == 1 ? 'tempo' : 'tempos'}'
        '${range == null ? '' : ', e a faixa pedida é ${range.$1}-${range.$2}'}.'
        '${gallop ? ' Está galopando: ligue as notas.' : ''}',
  );
}

/// Acento do contratempo (JZ13): em cada tempo, na mesma pauta, com exatamente
/// duas notas (ou acordes) escritas, a segunda no meio ([kOffbeatFrom] a
/// [kOffbeatTo] do tempo) e as duas casadas. O valor é a velocity mediana das
/// segundas menos a das primeiras; com [range] (`offbeat-accent: 4-20`), tem de
/// cair dentro dela.
MeterResult meterOffbeat(MeterInput input, {(int, int)? range}) {
  const id = 'offbeat-accent';
  final beats = input.beatsMs;
  final written = _writtenOf(input);
  final byKey = _matchesByKey(input.matches);
  final strong = <double>[], weak = <double>[];
  List<double> heard(List<SoundEvent> onset) => [
    for (final e in onset)
      if (byKey[_keyOf(e)] case final match?) match.played.velocity.toDouble(),
  ];
  var pairs = 0;
  for (final staff in {for (final e in written) e.staff}) {
    final line = [
      for (final e in written)
        if (e.staff == staff) e,
    ];
    for (var k = 0; k + 1 < beats.length; k++) {
      final start = beats[k], end = beats[k + 1];
      final onsets = _onsets([
        for (final e in line)
          if (e.onMs >= start - kSameInstantMs && e.onMs < end - kSameInstantMs)
            e,
      ]);
      if (onsets.length != 2) continue;
      final at = (onsets[1].first.onMs - start) / (end - start);
      if ((onsets[0].first.onMs - start).abs() > kSameInstantMs ||
          at < kOffbeatFrom ||
          at > kOffbeatTo) {
        continue;
      }
      final on = heard(onsets[0]), off = heard(onsets[1]);
      if (on.isEmpty || off.isEmpty) continue;
      strong.add(_median(on));
      weak.add(_median(off));
      pairs++;
    }
  }
  if (pairs == 0) return _nothing(id);
  if (_keyboardSilent(input)) return _silentKeyboard(id);
  final value = _median(weak) - _median(strong);
  final asked = range == null ? '' : ' (a faixa é ${range.$1} a ${range.$2})';
  return MeterResult(
    id: id,
    value: value,
    range: range,
    passed: range == null ? null : value >= range.$1 && value <= range.$2,
    sentence:
        'o contratempo sai ${value.abs().round()} de força '
        '${value >= 0 ? 'acima' : 'abaixo'} do tempo, em $pairs '
        '${pairs == 1 ? 'tempo' : 'tempos'}$asked.',
  );
}

/// Preenchimento (JZ13): a velocity mediana da mão da melodia ([balanceVoice]
/// `right` ou `left`) menos a das notas da outra mão tocadas onde a melodia não
/// ataca. Precisa das duas pautas.
MeterResult meterFill(MeterInput input, {double? target}) {
  const id = 'fill';
  final voice = input.balanceVoice;
  if (voice != BalanceVoice.right && voice != BalanceVoice.left) {
    return _nothing(id);
  }
  final written = _writtenOf(input);
  final staves = {for (final e in written) e.staff};
  if (staves.length < 2) return _nothing(id);
  final melodyStaff = staves.reduce(
    voice == BalanceVoice.right ? math.min : math.max,
  );
  final melodyOnsets = [
    for (final e in written)
      if (e.staff == melodyStaff) e.onMs,
  ];
  final melody = <MatchedNote>[], fill = <MatchedNote>[];
  for (final m in input.matches) {
    if (m.written.staff == melodyStaff) {
      melody.add(m);
    } else if (!melodyOnsets.any(
      (on) => (on - m.written.onMs).abs() < kSameInstantMs,
    )) {
      fill.add(m);
    }
  }
  if (melody.isEmpty || fill.isEmpty) return _nothing(id);
  if (_keyboardSilent(input)) return _silentKeyboard(id);
  final value = _median(_velocities(melody)) - _median(_velocities(fill));
  final list = _sorted({
    for (final m in fill)
      if (_median(_velocities(melody)) - m.played.velocity < (target ?? 0))
        _measureOf(input, m.written.onMs),
  });
  return _judged(
    id,
    value,
    'o preenchimento sai ${value.abs().round()} de força '
    '${value >= 0 ? 'abaixo' : 'acima'} da melodia'
    '${target == null ? '' : ' (alvo ${target.round()} abaixo)'}'
    '${_atMeasures(list)}.',
    _Goal(target: target, measures: list),
  );
}

/// Acentos: a velocity mediana das notas acentuadas menos a das outras. Passa
/// a diferença.
MeterResult meterAccents(MeterInput input, {double? target}) {
  const id = 'accents';
  final accented = [
    for (final m in input.matches)
      if (input.marks.accents.contains(m.written.id)) m,
  ];
  final others = [
    for (final m in input.matches)
      if (!input.marks.accents.contains(m.written.id)) m,
  ];
  if (accented.isEmpty || others.isEmpty) return _nothing(id);
  if (_keyboardSilent(input)) return _silentKeyboard(id);
  final restMedian = _median(_velocities(others));
  final value = _median(_velocities(accented)) - restMedian;
  final list = _sorted({
    for (final m in accented)
      if (m.played.velocity - restMedian < (target ?? 0))
        _measureOf(input, m.written.onMs),
  });
  final sentence = value >= 0
      ? 'os acentos saem ${value.round()} de força acima do resto'
      : 'os acentos saem ${(-value).round()} mais fracos que o resto';
  return _judged(
    id,
    value,
    '$sentence${target == null ? '' : ' (alvo ${target.round()})'}'
    '${_atMeasures(list)}.',
    _Goal(target: target, measures: list),
  );
}

/// Voltas: a maior sequência de voltas completas da forma sem nenhuma nota
/// errada ou perdida. Uma volta é completa quando tem a seguinte, ou quando a
/// rodada acabou. Com [target] (`choruses: 2`), passa se chegar a ele.
MeterResult meterChoruses(MeterInput input, {double? target}) {
  const id = 'choruses';
  final report = input.report;
  final starts = input.chorusStarts;
  if (report == null || starts.isEmpty) return _nothing(id);
  final complete = input.roundDone ? starts.length : starts.length - 1;
  if (complete <= 0) return _nothing(id);

  var run = 0, best = 0;
  final measures = <int>{};
  for (var k = 0; k < complete; k++) {
    final from = starts[k];
    final to = k + 1 < starts.length ? starts[k + 1] : null;
    final errors = report.measures
        .where((m) => m.index >= from && (to == null || m.index < to))
        .fold(0, (sum, m) => sum + m.errors);
    if (errors > 0) {
      run = 0;
      measures.add(from);
    } else {
      run++;
      best = math.max(best, run);
    }
  }
  final list = _sorted(measures);
  return _judged(
    id,
    best.toDouble(),
    '$best ${best == 1 ? 'volta seguida' : 'voltas seguidas'} sem erro, '
    'de $complete completas${_atMeasures(list)}.',
    _Goal(target: target, measures: list),
  );
}

/// Igualdade (EX24): cada nota solta contra a mediana das vizinhas
/// ([kEvennessSide] de cada lado) da mesma pauta; o valor é a média
/// quadrática desses desvios, e menor é melhor. Uma pausa ou uma dinâmica
/// escrita diferente começa outro trecho (um crescendo passa, porque a mediana
/// acompanha), e a nota acentuada não entra. Acordes ficam de fora.
MeterResult meterEvenness(MeterInput input, {double? target}) {
  const id = 'evenness';
  if (input.matches.isEmpty) return _nothing(id);
  if (_keyboardSilent(input)) return _silentKeyboard(id);
  final points = [for (final run in _evenRuns(input)) ..._deviations(run)];
  if (points.length < kEvennessMinNotes) return _nothing(id);
  final value = math.sqrt(
    points.fold(0.0, (sum, p) => sum + p.deviation * p.deviation) /
        points.length,
  );
  final list = _sorted({
    for (final p in points)
      if (p.deviation.abs() > (target ?? double.infinity))
        _measureOf(input, p.note.written.onMs),
  });
  return _judged(
    id,
    value,
    'a força das notas varia ${value.round()}'
    '${target == null ? '' : ' (alvo ${target.round()})'}'
    '${_fingerPhrase(input, points)}${_atMeasures(list)}.',
    _Goal(target: target, lowerIsBetter: true, measures: list),
  );
}

/// Os trechos de notas soltas casadas que se comparam entre si.
List<List<MatchedNote>> _evenRuns(MeterInput input) {
  final byKey = _matchesByKey(input.matches);
  final written = _writtenOf(input);
  final marks = [...input.marks.dynamics]
    ..sort((a, b) => a.atMs.compareTo(b.atMs));
  DynamicLevel? levelAt(double ms) {
    DynamicLevel? level;
    for (final mark in marks) {
      if (mark.atMs > ms) break;
      level = mark.level;
    }
    return level;
  }

  final runs = <List<MatchedNote>>[];
  for (final staff in {for (final e in written) e.staff}) {
    var run = <MatchedNote>[];
    double? end;
    DynamicLevel? level;
    for (final onset in _onsets(written.where((e) => e.staff == staff))) {
      final on = onset.first.onMs;
      final now = levelAt(on);
      if (end != null && (on - end > kNoRestMs || now != level)) {
        runs.add(run);
        run = <MatchedNote>[];
      }
      level = now;
      end = onset.map((e) => e.offMs).reduce(math.max);
      if (onset.length != 1) continue;
      final match = byKey[_keyOf(onset.single)];
      if (match == null || input.marks.accents.contains(onset.single.id)) {
        continue;
      }
      run.add(match);
    }
    runs.add(run);
  }
  return runs;
}

typedef _Deviation = ({MatchedNote note, double deviation});

/// O desvio de cada nota de um trecho contra a mediana das vizinhas.
List<_Deviation> _deviations(List<MatchedNote> run) => [
  if (run.length > 1)
    for (var i = 0; i < run.length; i++)
      (
        note: run[i],
        deviation:
            run[i].played.velocity -
            _median(
              _velocities([
                ...run.sublist(math.max(0, i - kEvennessSide), i),
                ...run.sublist(
                  i + 1,
                  math.min(run.length, i + 1 + kEvennessSide),
                ),
              ]),
            ),
      ),
];

/// O dedo escrito que mais foge dos vizinhos, se há um com notas bastantes.
String _fingerPhrase(MeterInput input, List<_Deviation> points) {
  final byFinger = <String, List<double>>{};
  for (final p in points) {
    final finger = input.marks.fingers[p.note.written.id];
    if (finger == null) continue;
    byFinger.putIfAbsent(finger, () => []).add(p.deviation);
  }
  String? worst;
  var worstMean = 0.0;
  for (final MapEntry(key: finger, value: list) in byFinger.entries) {
    if (list.length < kEvennessFingerNotes) continue;
    final mean = list.reduce((a, b) => a + b) / list.length;
    if (mean.abs() > worstMean.abs()) {
      worst = finger;
      worstMean = mean;
    }
  }
  if (worst == null || worstMean.abs() < kEvennessFingerVelocity) return '';
  return '; as do dedo $worst saem ${worstMean.abs().round()} mais '
      '${worstMean < 0 ? 'fracas' : 'fortes'}';
}

/// "Notas juntas" (EX24): em cada ataque escrito com duas ou mais notas na
/// mesma pauta, a distância entre a primeira e a última tocada; o valor é o
/// percentil 80 dessas distâncias, em ms de parede, e menor é melhor. O
/// acorde arpejado e o ornamento ficam de fora, e as duas mãos não se
/// comparam entre si.
MeterResult meterTogether(MeterInput input, {double? target}) {
  const id = 'together';
  final spreads = <({double ms, int measure})>[];
  final chords = <(double, int), List<MatchedNote>>{};
  for (final m in input.matches) {
    if (m.written.ornament) continue;
    chords.putIfAbsent((m.written.onMs, m.written.staff), () => []).add(m);
  }
  for (final chord in chords.values) {
    if (chord.length < 2) continue;
    if (chord.any((m) => input.marks.arpeggios.contains(m.written.id))) {
      continue;
    }
    final ons = [for (final m in chord) m.played.onMs];
    spreads.add((
      ms: (ons.reduce(math.max) - ons.reduce(math.min)) / input.speed,
      measure: _measureOf(input, chord.first.written.onMs),
    ));
  }
  if (spreads.isEmpty) return _nothing(id);
  final sorted = [for (final s in spreads) s.ms]..sort();
  final value = sorted[(sorted.length * kTogetherPercentile).ceil() - 1];
  final list = _sorted({
    for (final s in spreads)
      if (s.ms > (target ?? double.infinity)) s.measure,
  });
  return _judged(
    id,
    value,
    'as notas do acorde saem com ${value.round()} ms de diferença'
    '${target == null ? '' : ' (alvo ${target.round()})'}'
    '${_atMeasures(list)}.',
    _Goal(target: target, lowerIsBetter: true, measures: list),
  );
}

// ---- o que os medidores compartilham -------------------------------------

typedef _Key = (String, int, double);

_Key _keyOf(SoundEvent e) => (e.id, e.pitch, e.onMs);

Map<_Key, MatchedNote> _matchesByKey(List<MatchedNote> matches) => {
  for (final m in matches) _keyOf(m.written): m,
};

/// As notas escritas que o aluno toca (das pautas dele, sem ornamento), na
/// ordem do escrito.
List<SoundEvent> _writtenOf(MeterInput input) => [
  for (final e in input.track.events)
    if (input.staves.contains(e.staff) && !e.ornament) e,
];

int _measureOf(MeterInput input, double ms) => input.measureAt?.call(ms) ?? 0;

MeterResult _nothing(String id) =>
    MeterResult(id: id, value: double.nan, sentence: 'nada para medir aqui');

/// Teclado que manda a mesma velocity para todas as teclas: não dá para medir
/// a força, e o medidor não reprova.
MeterResult _silentKeyboard(String id) => MeterResult(
  id: id,
  value: double.nan,
  sentence: 'seu teclado não manda a força da tecla',
);

bool _keyboardSilent(MeterInput input) {
  final notes = input.capture.notes;
  return notes.length >= 2 && notes.map((n) => n.velocity).toSet().length == 1;
}

/// A meta de uma medida: o alvo (se há), se menor é melhor e os compassos que
/// a medida acusa (para a legenda).
class _Goal {
  const _Goal({
    this.target,
    this.lowerIsBetter = false,
    this.measures = const [],
  });

  final double? target;
  final bool lowerIsBetter;
  final List<int> measures;
}

MeterResult _judged(String id, double value, String sentence, _Goal goal) {
  final target = goal.target;
  final passed = target == null
      ? null
      : goal.lowerIsBetter
      ? value <= target
      : value >= target;
  return MeterResult(
    id: id,
    value: value,
    target: target,
    passed: passed,
    sentence: sentence,
    measures: goal.measures,
  );
}

String _atMeasures(List<int> measures) =>
    measures.isEmpty ? '' : ' (c. ${measures.map((m) => m + 1).join(', ')})';

List<int> _sorted(Iterable<int> values) => values.toSet().toList()..sort();

List<double> _velocities(Iterable<MatchedNote> notes) => [
  for (final m in notes) m.played.velocity.toDouble(),
];

double _median(List<double> values) {
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// Os eventos agrupados pelo ataque, em ordem de tempo.
List<List<SoundEvent>> _onsets(Iterable<SoundEvent> events) {
  final byOn = <double, List<SoundEvent>>{};
  for (final e in events) {
    byOn.putIfAbsent(e.onMs, () => []).add(e);
  }
  final keys = byOn.keys.toList()..sort();
  return [for (final k in keys) byOn[k]!];
}

Map<double, List<MatchedNote>> _groupByOnset(List<MatchedNote> matches) {
  final byOn = <double, List<MatchedNote>>{};
  for (final m in matches) {
    byOn.putIfAbsent(m.written.onMs, () => []).add(m);
  }
  return byOn;
}

/// As notas da voz pedida num ataque simultâneo. Sem [voice], a melodia: a
/// pauta de cima, se o acorde passa de uma pauta; senão, a nota mais aguda.
/// `right` e `left` pedem as duas pautas no ataque, e `middle`, três notas.
List<MatchedNote> _voiceOf(List<MatchedNote> chord, BalanceVoice? voice) {
  final staves = chord.map((m) => m.written.staff).toSet();
  final pitches = chord.map((m) => m.written.pitch);
  final high = pitches.reduce(math.max);
  final low = pitches.reduce(math.min);
  List<MatchedNote> where(bool Function(SoundEvent e) test) => [
    for (final m in chord)
      if (test(m.written)) m,
  ];

  return switch (voice) {
    null when staves.length > 1 => where(
      (e) => e.staff == staves.reduce(math.min),
    ),
    null || BalanceVoice.top => where((e) => e.pitch == high),
    BalanceVoice.bottom => where((e) => e.pitch == low),
    BalanceVoice.middle =>
      chord.length < 3
          ? const []
          : where((e) => e.pitch != high && e.pitch != low),
    BalanceVoice.right || BalanceVoice.left when staves.length < 2 => const [],
    BalanceVoice.right => where((e) => e.staff == staves.reduce(math.min)),
    BalanceVoice.left => where((e) => e.staff == staves.reduce(math.max)),
  };
}

/// Os pares ligados: os das marcas, se há; senão, os seguidos da pauta (só se
/// o `pass` pediu legato).
List<(SoundEvent, SoundEvent)> _legatoPairs(MeterInput input) {
  final written = _writtenOf(input);
  if (input.marks.slurs.isNotEmpty) {
    final byId = <String, SoundEvent>{};
    for (final e in written) {
      byId.putIfAbsent(e.id, () => e);
    }
    return [
      for (final (a, b) in input.marks.slurs)
        if (byId[a] != null && byId[b] != null) (byId[a]!, byId[b]!),
    ];
  }
  if (!input.legatoRequested) return const [];
  final pairs = <(SoundEvent, SoundEvent)>[];
  final staves = written.map((e) => e.staff).toSet();
  for (final staff in staves) {
    final onsets = _onsets(written.where((e) => e.staff == staff));
    for (var i = 0; i + 1 < onsets.length; i++) {
      final a = onsets[i], b = onsets[i + 1];
      if (a.length != 1 || b.length != 1) continue;
      if (b.single.onMs - a.single.offMs > kNoRestMs) continue;
      pairs.add((a.single, b.single));
    }
  }
  return pairs;
}

/// A inclinação da velocity pelo tempo escrito (velocity por ms), por
/// mínimos quadrados. `NaN` se os ataques são todos no mesmo instante.
double _slope(List<MatchedNote> points) {
  final xs = [for (final m in points) m.written.onMs];
  final ys = _velocities(points);
  final mx = xs.reduce((a, b) => a + b) / xs.length;
  final my = ys.reduce((a, b) => a + b) / ys.length;
  var cov = 0.0, varX = 0.0;
  for (var i = 0; i < xs.length; i++) {
    cov += (xs[i] - mx) * (ys[i] - my);
    varX += (xs[i] - mx) * (xs[i] - mx);
  }
  return varX == 0 ? double.nan : cov / varX;
}

bool _inWedge(List<WedgeMark> wedges, double ms) =>
    wedges.any((w) => ms >= w.startMs && ms < w.endMs);

/// As trocas de harmonia: as da entrada, ou as do pedal escrito (distintas).
List<double> _harmonyChanges(MeterInput input) {
  if (input.harmonyChangesMs.isNotEmpty) return input.harmonyChangesMs;
  final times = [for (final p in input.track.pedal) p.timeMs]..sort();
  final distinct = <double>[];
  for (final t in times) {
    if (distinct.isEmpty || t - distinct.last >= kSameInstantMs) {
      distinct.add(t);
    }
  }
  return distinct;
}

/// O ataque tocado do acorde de [change]: o primeiro das notas escritas nesse
/// instante que a conferência casou.
double? _firstPlayedOnset(MeterInput input, double change) {
  double? first;
  for (final m in input.matches) {
    if ((m.written.onMs - change).abs() >= kSameInstantMs) continue;
    if (first == null || m.played.onMs < first) first = m.played.onMs;
  }
  return first;
}

/// Se o pedal estava abaixado no instante [ms]: o último movimento até ele.
bool _pedalDownAt(List<CapturedPedal> pedals, double ms) {
  var down = false;
  for (final p in pedals) {
    if (p.atMs > ms) break;
    down = p.down;
  }
  return down;
}
