import 'package:flutter/material.dart';

import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';

/// O espaço da escala entre dois widgets, no lugar de um `SizedBox` com a
/// altura escrita à mão.
/// `ZGap(ZSpace.m)` é vertical (numa `Column`); `ZGap.horizontal(ZSpace.m)`,
/// numa `Row`.
class ZGap extends StatelessWidget {
  /// Um espaço vertical (a altura, numa `Column`).
  const ZGap(this.step, {super.key}) : horizontal = false;

  /// Um espaço horizontal (a largura, numa `Row`).
  const ZGap.horizontal(this.step, {super.key}) : horizontal = true;

  /// O degrau da escala (xxs 2 … xxl 32).
  final ZSpace step;

  /// `true`: largura (numa `Row`); `false`: altura (numa `Column`).
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    final v = context.zt.space.of(step);
    return horizontal ? SizedBox(width: v) : SizedBox(height: v);
  }
}
