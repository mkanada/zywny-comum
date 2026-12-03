import 'package:flutter/foundation.dart';

/// As medidas de layout do app (DS00).
@immutable
class ZywnyLayout {
  const ZywnyLayout({
    required this.maxContentWidth,
    required this.minTouchTarget,
  });

  /// Os valores de hoje.
  static const classic = ZywnyLayout(maxContentWidth: 720, minTouchTarget: 48);

  /// A largura máxima da coluna de conteúdo (o `kLarguraDaColuna`).
  final double maxContentWidth;

  /// O alvo de toque mínimo.
  final double minTouchTarget;
}
