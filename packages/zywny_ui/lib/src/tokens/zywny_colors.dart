import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import 'z_palette.dart';

/// As cores do app (DS00), na paleta clássica.
@immutable
class ZywnyColors {
  const ZywnyColors({
    required this.ink,
    required this.inkCaption,
    required this.inkMuted,
    required this.iconQuiet,
    required this.accent,
    required this.accentDark,
    required this.accentSoft,
    required this.onAccent,
    required this.good,
    required this.ok,
    required this.bad,
    required this.goodTint,
    required this.okTint,
    required this.badTint,
    required this.lowScore,
    required this.scoreNever,
    required this.background,
    required this.card,
    required this.surface,
    required this.panelSide,
    required this.chip,
    required this.border,
    required this.borderSoft,
    required this.borderPanel,
    required this.scrim,
    required this.shadow,
  });

  /// Os valores de hoje.
  static const classic = ZywnyColors(
    ink: ZClassicPalette.ink,
    inkCaption: ZClassicPalette.inkCaption,
    inkMuted: ZClassicPalette.inkMuted,
    iconQuiet: ZClassicPalette.iconQuiet,
    accent: ZClassicPalette.accent,
    accentDark: ZClassicPalette.accentDark,
    accentSoft: ZClassicPalette.accentSoft,
    onAccent: ZClassicPalette.onAccent,
    good: ZClassicPalette.good,
    ok: ZClassicPalette.ok,
    bad: ZClassicPalette.bad,
    goodTint: ZClassicPalette.goodTint,
    okTint: ZClassicPalette.okTint,
    badTint: ZClassicPalette.badTint,
    lowScore: ZClassicPalette.lowScore,
    scoreNever: ZClassicPalette.scoreNever,
    background: ZClassicPalette.background,
    card: ZClassicPalette.card,
    surface: ZClassicPalette.surface,
    panelSide: ZClassicPalette.panelSide,
    chip: ZClassicPalette.chip,
    border: ZClassicPalette.border,
    borderSoft: ZClassicPalette.borderSoft,
    borderPanel: ZClassicPalette.borderPanel,
    scrim: ZClassicPalette.scrim,
    shadow: ZClassicPalette.shadow,
  );

  /// Texto principal.
  final Color ink;

  /// Texto de legenda.
  final Color inkCaption;

  /// Texto apagado.
  final Color inkMuted;

  /// Ícone discreto.
  final Color iconQuiet;

  /// A cor de destaque.
  final Color accent;

  /// O destaque escuro.
  final Color accentDark;

  /// O destaque suave, para fundos.
  final Color accentSoft;

  /// O que vai em cima do destaque.
  final Color onAccent;

  /// Bom (acerto, sucesso).
  final Color good;

  /// Quase bom (aviso).
  final Color ok;

  /// Ruim (erro).
  final Color bad;

  /// O `good` antigo, só para fundo suave (avisos e pastilhas); não é texto.
  final Color goodTint;

  /// O `ok` antigo, só para fundo suave (avisos e pastilhas); não é texto.
  final Color okTint;

  /// O `bad` antigo, só para fundo suave (avisos e pastilhas); não é texto.
  final Color badTint;

  /// Nota baixa.
  final Color lowScore;

  /// Nota que nunca foi dada.
  final Color scoreNever;

  /// O fundo da biblioteca e das telas.
  final Color background;

  /// O fundo dos cartões.
  final Color card;

  /// A superfície de painéis e diálogos.
  final Color surface;

  /// O fundo do painel lateral.
  final Color panelSide;

  /// O fundo de pastilhas.
  final Color chip;

  /// A borda padrão.
  final Color border;

  /// A borda suave.
  final Color borderSoft;

  /// A borda de painel.
  final Color borderPanel;

  /// O véu dos diálogos.
  final Color scrim;

  /// A sombra.
  final Color shadow;

  // Sem copyWith: com 23 campos ele passava da complexidade 20 do
  // dart_code_linter, e nada o usa. Um tema novo (TM07, TM08) é um
  // ZywnyColors inteiro, com todos os valores.
}
