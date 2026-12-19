// BL30a — a barra lateral da rodada no celular (`exercise_screen.dart`): o
// mesmo desenho do hino (`PhoneRail`), com o compasso que acompanha a partitura.
// Sem estado: a tela passa o que mostrar e os botões; o compasso vem do player
// pelo `BlocSelector`, como antes.

import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/ui/phone_chrome.dart';

/// O trilho do celular. [player] é `null` até a partitura montar (o trilho fica
/// sem compasso). Os botões chegam nulos enquanto a rodada não está pronta.
class TrilhoDaRodada extends StatelessWidget {
  const TrilhoDaRodada({
    super.key,
    required this.player,
    required this.handLabel,
    required this.playing,
    required this.speed,
    required this.listening,
    required this.onPlayPause,
    required this.onListen,
    required this.onOptions,
  });

  final ScorePlayer? player;
  final String handLabel;
  final bool playing;
  final double speed;
  final bool listening;
  final VoidCallback? onPlayPause;
  final VoidCallback? onListen;
  final VoidCallback onOptions;

  @override
  Widget build(BuildContext context) {
    Widget rail(int? measure, int? total) => PhoneRail(
      playing: playing,
      onPlayPause: onPlayPause,
      measure: measure,
      totalMeasures: total,
      tempoPercent: (speed * 100).round(),
      handLabel: handLabel,
      onOptions: onOptions,
      showRestart: false,
      onListen: onListen,
      listening: listening,
    );
    final player = this.player;
    if (player == null) return rail(null, null);
    return BlocSelector<ScorePlayer, ScorePlayerState, int>(
      bloc: player,
      selector: (state) => state.measureIndex,
      builder: (context, index) => rail(index + 1, player.measures.length),
    );
  }
}
