// BL30a — as contas sobre a rodada que a tela do exercício faz
// (`exercise_screen.dart`): o andamento escolhido e a marca violeta dos
// compassos que reprovaram nos medidores. Sem widget e sem estado próprio: a
// tela lê o que precisa e passa aqui.

import 'package:flutter/material.dart' show Color;
import 'package:zywny_comum/practice/practice_colors.dart'
    show kPracticeMeterMarkColor;

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

import '../../exercise/score_round_runner.dart';

/// A rodada com o andamento escolhido [chosen] (1,0 = o escrito). O escolhido
/// multiplica o da rodada (o passo das juntas, EX22, leva 0,8 em `speed`); com
/// 100% a rodada sai como estava.
ScoreRound rodadaNoAndamento(ScoreRound round, double chosen) {
  final clamped = chosen.clamp(0.25, 2.0);
  if ((clamped - 1.0).abs() > 1e-9) {
    return round.copyWith(speed: round.speed * clamped);
  }
  return round;
}

/// Os compassos dos medidores que reprovaram ficam em violeta na partitura
/// (EX08), como as notas erradas ficam em vermelho (`showReview`).
void marcarCompassosDosMedidores(ScoreRoundRunner? runner, RoundResult result) {
  if (runner == null || !runner.isLoaded) return;
  final measures = runner.timeline.measures;
  final colors = <String, Color>{};
  for (final meter in result.meters.values) {
    if (meter.passed != false) continue;
    for (final m in meter.measures) {
      if (m < 0 || m >= measures.length) continue;
      for (final id in measures[m].noteIds) {
        colors[id] = kPracticeMeterMarkColor;
      }
    }
  }
  if (colors.isNotEmpty) runner.controller.setColors(colors);
}
