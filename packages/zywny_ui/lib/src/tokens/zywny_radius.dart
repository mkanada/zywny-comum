import 'package:flutter/foundation.dart';

/// Os raios de canto do app (DS00).
@immutable
class ZywnyRadius {
  const ZywnyRadius({
    required this.s,
    required this.m,
    required this.l,
    required this.pill,
  });

  /// Os valores de hoje.
  static const classic = ZywnyRadius(s: 8, m: 12, l: 16, pill: 999);

  /// O raio pequeno.
  final double s;

  /// O raio médio.
  final double m;

  /// O raio grande.
  final double l;

  /// O raio de pastilha.
  final double pill;

  /// Os mesmos raios multiplicados por [fator] (o tamanho da interface das
  /// configurações). A pastilha não muda: 999 já é "grande o bastante" em
  /// qualquer escala.
  ZywnyRadius scaled(double fator) =>
      ZywnyRadius(s: s * fator, m: m * fator, l: l * fator, pill: pill);
}
