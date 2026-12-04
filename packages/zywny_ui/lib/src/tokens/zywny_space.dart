import 'package:flutter/foundation.dart';

/// Os degraus de espaço (DS00): xxs 2, xs 4, s 8, m 12, l 16, xl 24, xxl 32.
enum ZSpace { xxs, xs, s, m, l, xl, xxl }

/// Os espaçamentos do app (DS00), na escala clássica.
@immutable
class ZywnySpace {
  const ZywnySpace({
    required this.xxs,
    required this.xs,
    required this.s,
    required this.m,
    required this.l,
    required this.xl,
    required this.xxl,
  });

  /// Os valores de hoje.
  static const classic = ZywnySpace(
    xxs: 2,
    xs: 4,
    s: 8,
    m: 12,
    l: 16,
    xl: 24,
    xxl: 32,
  );

  /// O degrau mínimo.
  final double xxs;

  /// O degrau extra pequeno.
  final double xs;

  /// O degrau pequeno.
  final double s;

  /// O degrau médio.
  final double m;

  /// O degrau grande.
  final double l;

  /// O degrau extra grande.
  final double xl;

  /// O degrau máximo.
  final double xxl;

  /// O valor do degrau [step].
  double of(ZSpace step) => switch (step) {
    ZSpace.xxs => xxs,
    ZSpace.xs => xs,
    ZSpace.s => s,
    ZSpace.m => m,
    ZSpace.l => l,
    ZSpace.xl => xl,
    ZSpace.xxl => xxl,
  };

  /// Os mesmos degraus multiplicados por [fator] (o tamanho da interface das
  /// configurações): é assim que um controle só aumenta ou diminui todos os
  /// espaçamentos juntos.
  ZywnySpace scaled(double fator) => ZywnySpace(
    xxs: xxs * fator,
    xs: xs * fator,
    s: s * fator,
    m: m * fator,
    l: l * fator,
    xl: xl * fator,
    xxl: xxl * fator,
  );
}
