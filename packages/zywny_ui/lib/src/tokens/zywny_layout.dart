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

  /// O mesmo layout no [fator] do tamanho da interface: o alvo de toque
  /// acompanha (dedo maior pede alvo maior), mas a largura máxima da coluna
  /// não muda — ela limita o comprimento da linha, não o tamanho da letra.
  ZywnyLayout scaled(double fator) => ZywnyLayout(
    maxContentWidth: maxContentWidth,
    minTouchTarget: minTouchTarget * fator,
  );
}
