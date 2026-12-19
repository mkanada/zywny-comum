// EX22 — a cortina do `play-score` em tempo real: os compassos já tocados
// somem da partitura, e o seguinte só aparece no último tempo do atual. É uma
// camada de widget por cima da partitura (a bbox de cada compasso, pelos ids
// da cena), então não precisa de re-render. A conta está em `repertorio.dart`.
import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'curtain_cubit.dart';

/// Monta a partitura com os ids de compasso que a cortina cobre: [ids] são os
/// de todos os compassos (para a camada achar a bbox de cada um) e [overlay]
/// devolve a cobertura do id, ou `null` para não cobrir.
typedef CurtainBuilder = Widget Function(
  Iterable<String> ids,
  Widget? Function(BuildContext context, String id, Rect rect)? overlay,
);

/// A cortina sobre a partitura de [player] (o relógio dela) e a linha do tempo
/// [timeline]. A cada 50 ms, o [CurtainCubit] confere quais compassos ficam
/// cobertos, e a partitura só se refaz quando esse conjunto muda.
class CurtainLayer extends StatelessWidget {
  const CurtainLayer({
    super.key,
    required this.player,
    required this.timeline,
    required this.clock,
    required this.builder,
  });

  final ScorePlayer player;
  final ScoreTimeline timeline;

  /// O relógio do app (CT05c): a cortina confere a música no tempo dele.
  final AppClock clock;
  final CurtainBuilder builder;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          CurtainCubit(player: player, timeline: timeline, clock: clock)
            ..start(),
      child: BlocSelector<CurtainCubit, CurtainState, Set<int>>(
        selector: (state) => state.covered,
        builder: (context, covered) {
          final measures = timeline.measures;
          final ids = [for (final m in measures) m.id];
          final hidden = {
            for (final i in covered)
              if (i < measures.length) measures[i].id,
          };
          // A cor do fundo da página, a 90%: o compasso some sem chamar a atenção.
          final paper = Theme.of(context).scaffoldBackgroundColor
              .withAlpha(230);
          return builder(
            ids,
            (context, id, rect) =>
                hidden.contains(id) ? ColoredBox(color: paper) : null,
          );
        },
      ),
    );
  }
}
