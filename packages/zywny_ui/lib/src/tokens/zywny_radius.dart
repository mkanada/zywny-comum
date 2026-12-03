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
}
