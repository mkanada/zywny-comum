// BL30a — a barra lateral da rodada no celular (`exercise_screen.dart`): o
// mesmo desenho do hino (`PhoneRail`), com o compasso que acompanha a partitura.
// Sem estado: a tela passa o que mostrar e os botões; o compasso vem do player
// pelo `BlocSelector`, como antes.

import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/ui/phone_chrome.dart';

import '../../../virtual_student/virtual_listen_gesture.dart';

/// O trilho do celular. [player] é `null` até a partitura montar (o trilho fica
/// sem compasso). Os botões chegam nulos enquanto a rodada não está pronta;
/// [onListen] e [onHold] são a escuta curta e o toque longo do botão de ouvir
/// (AV09, [listenKey] marca o botão para o gesto).
class TrilhoDaRodada extends StatelessWidget {
  const TrilhoDaRodada({
    super.key,
    required this.clock,
    required this.player,
    required this.handLabel,
    required this.playing,
    required this.speed,
    required this.listening,
    required this.listenKey,
    required this.onPlayPause,
    required this.onListen,
    required this.onHold,
    required this.onOptions,
  });

  /// O relógio do app (CT05e): o toque longo do botão de ouvir do trilho o conta.
  final AppClock clock;
  final ScorePlayer? player;
  final String handLabel;
  final bool playing;
  final double speed;
  final bool listening;
  final GlobalKey listenKey;
  final VoidCallback? onPlayPause;
  final VoidCallback? onListen;
  final VoidCallback? onHold;
  final VoidCallback onOptions;

  @override
  Widget build(BuildContext context) {
    // O toque longo no botão de ouvir do trilho (AV09): o gesto mede o botão
    // pelo `tourKeys`, e o toque curto segue o do `PhoneRail`.
    Widget rail(int? measure, int? total) => VirtualListenGesture(
      clock: clock,
      targetKey: listenKey,
      enabled: !listening,
      onTap: onListen,
      onHold: onHold,
      builder: (tap) => PhoneRail(
        playing: playing,
        onPlayPause: onPlayPause,
        measure: measure,
        totalMeasures: total,
        tempoPercent: (speed * 100).round(),
        handLabel: handLabel,
        onOptions: onOptions,
        showRestart: false,
        onListen: tap,
        listening: listening,
        tourKeys: PhoneRailKeys(listen: listenKey),
      ),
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
