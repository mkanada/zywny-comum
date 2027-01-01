import 'package:meta/meta.dart';

import 'package:zywny_comum/practice/meter_result.dart';

import 'package:zywny_course_format/course_model.dart';

import 'score_round.dart';

/// O veredito do histórico de rodadas de um exercício.
@immutable
class PassVerdict {
  const PassVerdict({
    required this.roundPassed,
    required this.streak,
    required this.exercisePassed,
    required this.reason,
    this.measures = const [],
  });

  /// A última rodada passou nos critérios (precisão e, onde vale, andamento).
  final bool roundPassed;

  /// Rodadas aprovadas **seguidas** no fim do histórico.
  final int streak;

  /// `streak >= pass.rounds`.
  final bool exercisePassed;

  /// Em português, pronta para a tela: "82% de 90%", "faltou andamento: 50%
  /// de 100%", "2 de 3 rodadas seguidas".
  final String reason;

  /// Os compassos com erro que o painel do resultado mostra (a ocorrência,
  /// base 0, como `ScoreTimeline.measures`); tocar num leva a página até ele.
  /// Vazio: o painel não mostra compassos (a leitura até o nível 40, os
  /// cursos).
  final List<int> measures;
}

/// Aplica o `pass` do autor ao histórico de rodadas. O limiar é o do autor
/// (`accuracy`), **não** o `kTrailPassAccuracy` da trilha.
class PassCheck {
  const PassCheck._();

  /// O `speed` do `pass` vale onde há andamento: `rhythm`, e `play-score` e
  /// `play-pattern` com `mode` que tem tempo (`realtime` e `hold`, ND00). Com
  /// `tempo-ladder` (EX22), não vale: o andamento é o da escada.
  /// Com `rubato` (JZ13b) também não: o aluno toca no tempo dele.
  static bool speedApplies(ExerciseSpec spec) =>
      spec.pass.tempoLadder == null &&
      spec.pass.rubato == null &&
      (spec is RhythmSpec ||
          (spec is PlayScoreSpec && spec.mode.hasTempo) ||
          (spec is PlayPatternSpec && spec.mode.hasTempo));

  /// O andamento [bpm] entre `from` e `to` da escada (EX22): um valor guardado
  /// de outra versão do exercício não sai da faixa.
  static int clampTempo(TempoLadder ladder, int bpm) =>
      bpm < ladder.from ? ladder.from : (bpm > ladder.to ? ladder.to : bpm);

  /// O andamento da rodada seguinte da escada (EX22, Pike 19): sobe `step` se a
  /// rodada passou, desce `back` se não, e fica entre `from` e `to`.
  static int nextTempo(
    TempoLadder ladder,
    int current, {
    required bool passed,
  }) {
    final next = passed ? current + ladder.step : current - ladder.back;
    if (next < ladder.from) return ladder.from;
    return next > ladder.to ? ladder.to : next;
  }

  /// Os nomes dos medidores na tela e nos motivos (EX08).
  static const _meterNames = {
    'legato': 'legato',
    'staccato': 'staccato',
    'dynamics': 'dinâmica',
    'balance': 'equilíbrio',
    'pedal': 'pedal',
    'steadiness': 'regularidade',
    'swing': 'swing',
    'accents': 'acentos',
    'choruses': 'voltas',
    'form': 'forma',
    'keys': 'tons',
    'source': 'notas da fonte',
    'evenness': 'igualdade',
    'together': 'notas juntas',
    'offbeat-accent': 'acento do contratempo',
    'fill': 'preenchimento',
    'rubato': 'rubato',
    'click-turn': 'virada do clique',
    'click-return': 'volta do clique',
    'uses': 'sua frase',
    'top-voice': 'voz de cima',
    'anticipations': 'antecipações',
  };

  /// O nome do medidor [id] em português, para o resumo.
  static String meterName(String id) => _meterNames[id] ?? id;

  /// Os alvos dos medidores que o `pass` pede, pelo id. A dinâmica tem a % fixa
  /// (`dynamics: true`); o `swing` é uma faixa e não entra aqui.
  static Map<String, double> meterTargets(PassCriteria pass) => {
    if (pass.legato case final v?) 'legato': v.toDouble(),
    if (pass.staccato case final v?) 'staccato': v.toDouble(),
    if (pass.dynamics) 'dynamics': kDynamicsTarget,
    if (pass.balance case final v?) 'balance': v.toDouble(),
    if (pass.pedal case final v?) 'pedal': v.toDouble(),
    if (pass.steadiness case final v?) 'steadiness': v.toDouble(),
    if (pass.accents case final v?) 'accents': v.toDouble(),
    if (pass.choruses case final v?) 'choruses': v.toDouble(),
    if (pass.form case final v?) 'form': v.toDouble(),
    if (pass.keys case final v?) 'keys': v.toDouble(),
    if (pass.source case final v?) 'source': v.toDouble(),
    if (pass.evenness case final v?) 'evenness': v.toDouble(),
    if (pass.together case final v?) 'together': v.toDouble(),
    if (pass.fill case final v?) 'fill': v.toDouble(),
    if (pass.clickTurn case final v?) 'click-turn': v.toDouble(),
    if (pass.clickReturn case final v?) 'click-return': v.toDouble(),
    if (pass.uses case final v?) 'uses': v.toDouble(),
    if (pass.anticipations case final v?) 'anticipations': v.toDouble(),
  };

  /// Os ids dos medidores que o `pass` pede, na ordem da tabela (EX08).
  static Set<String> requestedMeters(PassCriteria pass) => {
    ...meterTargets(pass).keys,
    if (pass.asksSwing) 'swing',
    if (pass.offbeatAccent != null) 'offbeat-accent',
    if (pass.rubato != null) 'rubato',
  };

  /// As metas dos medidores pedidos, uma por medidor, para a meta do exercício
  /// ("legato ≥85%"). Vazio sem medidor.
  static List<String> meterGoals(PassCriteria pass) => [
    if (pass.legato case final v?) 'legato ≥$v%',
    if (pass.staccato case final v?) 'staccato ≥$v%',
    if (pass.dynamics) 'dinâmica ≥${kDynamicsTarget.round()}%',
    if (pass.balance case final v?)
      'equilíbrio ≥$v${_voiceGoal(pass.balanceVoice)}',
    if (pass.pedal case final v?) 'pedal ≥$v%',
    if (pass.steadiness case final v?)
      'regularidade ≤$v ms${_handGoal(pass.steadinessHand)}',
    if (pass.swing case (final from, final to)?) 'swing $from-$to%',
    if (pass.swingAuto) 'swing pelo andamento',
    if (pass.accents case final v?) 'acentos ≥$v',
    if (pass.choruses case final v?) 'voltas seguidas ≥$v',
    if (pass.form case final v?)
      v == 100 ? 'sem sair da forma' : 'na forma ≥$v% dos compassos',
    if (pass.keys case final v?) 'tons limpos ≥$v',
    if (pass.source case final v?) 'notas da fonte ≥$v%',
    if (pass.evenness case final v?) 'igualdade ≤$v',
    if (pass.together case final v?) 'notas juntas ≤$v ms',
    if (pass.offbeatAccent case (final from, final to)?)
      'contratempo $from-$to mais forte',
    if (pass.fill case final v?) 'preenchimento ≥$v abaixo',
    if (pass.rubato case (final from, final to)?)
      'no seu tempo, cada compasso entre $from% e $to% da média dos outros',
    if (pass.clickTurn case final v?)
      v == 0 ? 'clique sem virar' : 'viradas do clique ≤$v',
    if (pass.clickReturn case final v?) 'volta do clique ≤$v ms',
    if (pass.uses case final v?) 'sua frase $v ${v == 1 ? 'vez' : 'vezes'}',
    if (pass.anticipations case final v?)
      'antecipações ≥$v ${v == 1 ? 'nota' : 'notas'}',
  ];

  /// A voz do `balance-voice`, na meta ("equilíbrio ≥10, nota do meio").
  static String _voiceGoal(String? voice) => switch (voice) {
    'top' => ', nota de cima',
    'middle' => ', nota do meio',
    'bottom' => ', nota de baixo',
    'right' => ', mão direita',
    'left' => ', mão esquerda',
    _ => '',
  };

  /// A mão do `steadiness`, na meta ("regularidade ≤30 ms, mão esquerda").
  static String _handGoal(String? hand) => switch (hand) {
    'right' => ', mão direita',
    'left' => ', mão esquerda',
    _ => '',
  };

  /// O primeiro medidor pedido que reprovou; `null` se nenhum.
  static MeterResult? _failedMeter(RoundResult round) {
    for (final meter in round.meters.values) {
      if (meter.passed == false) return meter;
    }
    return null;
  }

  /// Passou? Precisão ≥ `accuracy`, onde o andamento vale, andamento ≥
  /// `speed`, e nenhum medidor pedido reprovou (EX08; um medidor sem dado não
  /// reprova).
  static bool roundPasses(ExerciseSpec spec, RoundResult round) =>
      spec is ImproviseSpec
      // JZ21: o improviso passa pela regra pedida (D-EXE-IMPROVISO), e só.
      ? round.rulePassed ?? false
      : round.percent >= spec.pass.accuracy &&
            (!speedApplies(spec) || round.speedPercent >= spec.pass.speed) &&
            _failedMeter(round) == null;

  /// O motivo, em uma linha, de um medidor que reprovou: "legato: 70% de 85%",
  /// "equilíbrio: a melodia está só 4 mais forte (alvo 10)".
  static String meterLine(PassCriteria pass, MeterResult meter) {
    final name = meterName(meter.id);
    final value = meter.value.round();
    final target = meter.target?.round();
    return switch (meter.id) {
      'legato' ||
      'staccato' ||
      'dynamics' ||
      'pedal' ||
      'source' => '$name: $value% de $target%',
      // Com `balance-voice`, a frase do medidor já diz a voz.
      'balance' when pass.balanceVoice != null => '$name: ${meter.sentence}',
      'balance' when value >= 0 =>
        '$name: a melodia está só $value mais forte (alvo $target)',
      'balance' => '$name: o acompanhamento está mais forte que a melodia',
      'accents' when value >= 0 =>
        '$name: só $value de força a mais que o resto (alvo $target)',
      'accents' => '$name: os acentos saem mais fracos que o resto',
      'steadiness' => '$name: desvio de $value ms (alvo $target)',
      'evenness' => '$name: a força varia $value (alvo $target)',
      'together' => '$name: $value ms entre as notas (alvo $target)',
      'offbeat-accent' => switch (meter.range ?? pass.offbeatAccent) {
        (final from, final to) => '$name: $value fora da faixa $from-$to',
        null => '$name: ${meter.sentence}',
      },
      'fill' => '$name: só $value abaixo da melodia (alvo $target)',
      // A faixa é a do medidor: com `swing: auto`, só ele a sabe.
      'swing' => switch (meter.range ?? pass.swing) {
        (final from, final to) => '$name: $value% fora da faixa $from-$to',
        null => '$name: ${meter.sentence}',
      },
      'choruses' => '$name: $value seguidas sem erro (alvo $target)',
      'keys' => '$name: $value limpos (alvo $target)',
      'uses' => '$name: ${meter.sentence}',
      'anticipations' => '$name: $value de $target',
      _ => '$name: ${meter.sentence}',
    };
  }

  static PassVerdict evaluate(ExerciseSpec spec, List<RoundResult> all) {
    final pass = spec.pass;
    // Um passo parcial (EX22: a mão esquerda, a direita) não é rodada: o
    // veredito é só o das rodadas inteiras.
    final history = [
      for (final round in all)
        if (!round.partial) round,
    ];
    if (history.isEmpty) {
      return PassVerdict(
        roundPassed: false,
        streak: 0,
        exercisePassed: false,
        reason: pass.rounds > 1
            ? '0 de ${pass.rounds} rodadas seguidas'
            : 'nenhuma rodada ainda',
      );
    }
    var streak = 0;
    for (final round in history.reversed) {
      if (!roundPasses(spec, round)) break;
      streak++;
    }
    final last = history.last;
    final roundPassed = roundPasses(spec, last);
    // Com escada, o exercício só passa numa rodada limpa na meta (`to`).
    final ladder = pass.tempoLadder;
    final exercisePassed =
        streak >= pass.rounds &&
        (ladder == null || (last.tempo ?? 0) >= ladder.to);
    return PassVerdict(
      roundPassed: roundPassed,
      streak: streak,
      exercisePassed: exercisePassed,
      reason: _reasonOf(
        spec,
        last,
        streak: streak,
        exercisePassed: exercisePassed,
      ),
    );
  }

  /// O motivo da última rodada, em uma linha, para a tela.
  static String _reasonOf(
    ExerciseSpec spec,
    RoundResult last, {
    required int streak,
    required bool exercisePassed,
  }) {
    final pass = spec.pass;
    final ladder = pass.tempoLadder;
    final rulePassed = last.rulePassed;
    final ruleReason = last.ruleReason;
    if (spec is ImproviseSpec && ruleReason != null) {
      if (rulePassed != true || exercisePassed) return ruleReason;
      return '$streak de ${pass.rounds} rodadas seguidas';
    }
    if (!roundPasses(spec, last)) {
      final parts = <String>[];
      if (last.percent < pass.accuracy) {
        parts.add('${last.percent}% de ${pass.accuracy}%');
      }
      if (speedApplies(spec) && last.speedPercent < pass.speed) {
        parts.add('faltou andamento: ${last.speedPercent}% de ${pass.speed}%');
      }
      if (_failedMeter(last) case final meter?) {
        parts.add(meterLine(pass, meter));
      }
      if (ladder != null) {
        final bpm = last.tempo ?? ladder.from;
        parts.add(
          'a próxima sai em ♩ ${nextTempo(ladder, bpm, passed: false)}',
        );
      }
      return parts.join('; ');
    }
    if (ladder != null && !exercisePassed) {
      final bpm = last.tempo ?? ladder.from;
      return '♩ $bpm de meta ${ladder.to}; '
          'a próxima sai em ♩ ${nextTempo(ladder, bpm, passed: true)}';
    }
    if (!exercisePassed) return '$streak de ${pass.rounds} rodadas seguidas';
    return pass.rounds > 1
        ? '${pass.rounds} rodadas seguidas'
        : '${last.percent}% (mínimo ${pass.accuracy}%)';
  }
}
