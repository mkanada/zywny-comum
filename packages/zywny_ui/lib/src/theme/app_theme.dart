import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../tokens/z_palette.dart';
import '../tokens/zywny_colors.dart';
import '../tokens/zywny_tokens.dart';

/// Título de tela ("Biblioteca", "Opções de estudo"…) — mesma fonte do
/// artboard, Source Serif 4 (via `google_fonts`; buscada uma vez e mantida
/// em cache pelo pacote). Igual ao de antes do DS01.
TextStyle serifDisplay({
  required double fontSize,
  FontWeight fontWeight = FontWeight.w600,
  Color color = ZClassicPalette.ink,
}) => GoogleFonts.sourceSerif4(
  fontSize: fontSize,
  fontWeight: fontWeight,
  color: color,
);

/// O esquema de cores do app, escrito à mão a partir das cores dos tokens. O
/// `fromSeed` gerava um primário arroxeado e superfícies lavanda: diálogos,
/// botões, interruptores e controles deslizantes não tinham a cor do resto
/// (U18, E1).
ColorScheme zColorSchemeOf(ZywnyColors c) => ColorScheme(
  brightness: Brightness.light,
  primary: c.accent,
  onPrimary: c.onAccent,
  primaryContainer: c.accentSoft,
  onPrimaryContainer: c.accentDark,
  secondary: c.accentDark,
  onSecondary: c.onAccent,
  secondaryContainer: c.accentSoft,
  onSecondaryContainer: c.accentDark,
  tertiary: c.good,
  onTertiary: c.onAccent,
  error: c.bad,
  onError: c.onAccent,
  surface: c.surface,
  onSurface: c.ink,
  onSurfaceVariant: c.inkCaption,
  surfaceContainerLowest: c.surface,
  surfaceContainerLow: c.panelSide,
  surfaceContainer: c.card,
  surfaceContainerHigh: c.chip,
  surfaceContainerHighest: c.chip,
  outline: c.border,
  outlineVariant: c.borderSoft,
  shadow: c.shadow,
  scrim: c.scrim,
  inverseSurface: c.ink,
  onInverseSurface: c.onAccent,
  inversePrimary: c.accentSoft,
  surfaceTint: Colors.transparent,
);

/// O tema do app a partir dos tokens ([ZywnyTokens.classic] se omitido).
ThemeData buildAppTheme([ZywnyTokens? tokens]) {
  final t = tokens ?? ZywnyTokens.classic;
  final c = t.colors;
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: zColorSchemeOf(c),
    scaffoldBackgroundColor: c.background,
    extensions: <ThemeExtension<dynamic>>[t],
  );
  return _controlThemes(
    base.copyWith(
      // IBM Plex Sans no corpo, como no artboard.
      textTheme: GoogleFonts.ibmPlexSansTextTheme(base.textTheme)
          .apply(bodyColor: c.ink, displayColor: c.ink),
      dialogTheme: _dialogTheme(t, c),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: c.surface,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.ink,
        contentTextStyle: TextStyle(color: c.onAccent),
        behavior: SnackBarBehavior.floating,
      ),
      appBarTheme: _appBarTheme(t, c),
    ),
    c,
  );
}

/// Os diálogos: superfície branca, sem tinta, canto do token e o título
/// serifado (DS07) com a altura da linha igual à do título padrão de antes.
DialogThemeData _dialogTheme(ZywnyTokens t, ZywnyColors c) => DialogThemeData(
  backgroundColor: c.surface,
  surfaceTintColor: Colors.transparent,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(t.radius.l),
  ),
  titleTextStyle: t.text.title.copyWith(height: 1.45),
);

/// UX21 E6: uma barra só nos apps (título serifado em barra creme), a do
/// aprendizado; antes cada tela do aprendizado a pintava, e as do aluno, do
/// professor e dos responsáveis saíam brancas e sem serifa.
AppBarTheme _appBarTheme(ZywnyTokens t, ZywnyColors c) => AppBarTheme(
  backgroundColor: c.panelSide,
  surfaceTintColor: Colors.transparent,
  foregroundColor: c.ink,
  titleTextStyle: t.text.title.copyWith(color: c.ink),
);

/// Os controles (botões, chave, deslizador, escolha segmentada e indicador)
/// nas cores do app: o primário é o `c.accent`.
ThemeData _controlThemes(ThemeData theme, ZywnyColors c) => theme.copyWith(
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: c.accent,
      foregroundColor: c.onAccent,
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(foregroundColor: c.accent),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: c.accent,
      side: BorderSide(color: c.border),
    ),
  ),
  switchTheme: SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? c.onAccent : c.inkMuted,
    ),
    trackColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? c.accent : c.chip,
    ),
    trackOutlineColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? c.accent : c.border,
    ),
  ),
  // O primário (`c.accent`) já vem do esquema de cores.
  sliderTheme: SliderThemeData(inactiveTrackColor: c.border),
  segmentedButtonTheme: SegmentedButtonThemeData(
    style: SegmentedButton.styleFrom(
      selectedBackgroundColor: c.accentSoft,
      selectedForegroundColor: c.accentDark,
      side: BorderSide(color: c.border),
    ),
  ),
  progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
);
