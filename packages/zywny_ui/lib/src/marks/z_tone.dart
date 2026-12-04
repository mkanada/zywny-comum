import 'dart:ui' show Color;

import '../tokens/zywny_colors.dart';

/// O alfa do fundo dos tons de cor sobre `surface`.
const double _tintAlpha = 0.10;

/// O tom de uma marca ou aviso (DS00): a cor diz o significado, fixo.
enum ZTone {
  /// Sem significado: o fundo de pastilha (`chip`).
  neutral,

  /// Do app, em destaque (`accent`).
  accent,

  /// Certo, feito (`good`).
  good,

  /// Atenção, pendente (`ok`).
  warning,

  /// Erro (`bad`).
  bad,
}

/// As cores de um tom: fundo, borda, ponto (ou ícone) e texto.
({Color background, Color border, Color dot, Color text}) zToneColors(
  ZywnyColors c,
  ZTone tone,
) => switch (tone) {
  ZTone.neutral => (
    background: c.chip,
    border: c.border,
    dot: c.inkCaption,
    text: c.inkCaption,
  ),
  ZTone.accent => (
    background: c.accentSoft,
    border: c.accent,
    dot: c.accent,
    text: c.accentDark,
  ),
  ZTone.good => (
    background: _tint(c.goodTint, c.surface),
    border: c.goodTint,
    dot: c.good,
    text: c.ink,
  ),
  ZTone.warning => (
    background: _tint(c.okTint, c.surface),
    border: c.okTint,
    dot: c.ok,
    text: c.ink,
  ),
  ZTone.bad => (
    background: _tint(c.badTint, c.surface),
    border: c.badTint,
    dot: c.bad,
    text: c.ink,
  ),
};

/// A cor do tom clareada sobre o [fundo], para o fundo da pastilha.
Color _tint(Color cor, Color fundo) =>
    Color.alphaBlend(cor.withValues(alpha: _tintAlpha), fundo);
