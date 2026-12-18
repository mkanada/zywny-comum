// A virada de página da partitura, igual em todos os apps: os botões de
// canto (parada à vista) e os números da virada com a haste (tocando).
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_bloc/zywny_bloc.dart';

import 'page_pager.dart';

/// Como a página vira num `ScoreView` paginado: a largura da haste, o
/// desfoque da página nova e a duração da varredura.
///
/// A página nova entra um pouco fora de foco até a haste sair. No treino com
/// tempo ([timed]) não há desfoque (o aluno precisa ler o que vem antes de
/// tocar) e a virada é curta: 300 ms de parede, em qualquer andamento
/// ([speed]; o teto do `ScoreView` é em ms musicais). Na Web também não há
/// desfoque: no CanvasKit a página inteira é borrada a cada quadro da virada,
/// e no navegador do celular a animação travava (dez/2026).
class ScorePageTurn {
  const ScorePageTurn({
    required this.barWidth,
    this.timed = false,
    this.speed = 1.0,
  });

  /// Com a haste padrão do documento (um quarto da largura preta).
  factory ScorePageTurn.of(
    VsbDocument document, {
    bool timed = false,
    double speed = 1.0,
  }) => ScorePageTurn(
    barWidth: defaultBarWidth(document) / 4,
    timed: timed,
    speed: speed,
  );

  final double barWidth;
  final bool timed;
  final double speed;

  double get revealBlurSigma => timed || kIsWeb ? 0 : barWidth * 2;

  Duration get maxSweepDuration => timed
      ? Duration(milliseconds: (300 * speed).round())
      : kDefaultMaxSweepDuration;
}

/// Os botões de página ligados a um [ScoreViewCubit]: somem enquanto a
/// música toca ou treina ([animated]: a haste vira a página) e quando só há
/// uma página. [enabled] `false` (gravando) desabilita os dois.
class ScorePager extends StatelessWidget {
  const ScorePager({
    super.key,
    required this.controller,
    required this.pageCount,
    this.animated = false,
    this.enabled = true,
  });

  final ScoreViewCubit controller;
  final int pageCount;
  final bool animated;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (animated || pageCount < 2) return const SizedBox.shrink();
    return BlocBuilder<ScoreViewCubit, ScoreViewState>(
      bloc: controller,
      // Refaz com a página e com a ligação da vista (o `attachments`): o estado
      // dos botões não pode depender de `isAttached` sem esse aviso.
      buildWhen: (a, b) => a.page != b.page || a.attachments != b.attachments,
      builder: (context, _) {
        // A vista se liga depois do primeiro build do pager: o toque confere
        // `isAttached`, então os botões nunca ficam desabilitados para sempre.
        final page = controller.isAttached ? controller.currentPage : 0;
        return PagePager(
          onPrevious: enabled && page > 0
              ? () {
                  if (controller.isAttached) {
                    controller.previousPage(animate: false);
                  }
                }
              : null,
          onNext: enabled && page < pageCount - 1
              ? () {
                  if (controller.isAttached) {
                    controller.nextPage(animate: false);
                  }
                }
              : null,
        );
      },
    );
  }
}
