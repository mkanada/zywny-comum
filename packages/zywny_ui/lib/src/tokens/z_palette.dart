import 'dart:ui' show Color;

/// A paleta "clássica" (a de hoje). Os valores moram aqui, em `static const`,
/// porque o campo de um objeto `const` não é expressão constante: assim
/// `ZywnyColors.classic` e as constantes `k…` do zywny_comum leem o mesmo valor.
abstract final class ZClassicPalette {
  static const ink = Color(0xFF1C1D20); // kInk
  static const inkCaption = Color(0xFF5B5E66); // kInkCaption
  static const inkMuted = Color(0xFF9A9CA3); // kInkMuted
  static const iconQuiet = Color(0xFF4A4D55); // kIconQuiet
  static const accent = Color(0xFF2F5BD3); // kAccent
  static const accentDark = Color(0xFF1F3F9E); // kAccentDark
  static const accentSoft = Color(0xFFE3E9FA); // kAccentSoftBg
  static const onAccent = Color(0xFFFFFFFF); // Colors.white do tema
  static const good = Color(0xFF0E7A5F); // kGoodColor
  static const ok = Color(0xFFC07A00); // kOkColor
  static const bad = Color(0xFFC8412B); // kBadColor
  static const lowScore = Color(0xFF8A8D94); // kLowScoreColor
  static const scoreNever = Color(0xFFDDD9D0); // kScoreNeverColor
  static const background = Color(0xFFEEECE7); // kLibraryBg
  static const card = Color(0xFFF4F2ED); // kLibraryCardBg
  static const surface = Color(0xFFFFFFFF); // kSurface
  static const panelSide = Color(0xFFFBFAF7); // kPanelSideBg
  static const chip = Color(0xFFECEAE4); // kChipBg
  static const border = Color(0xFFD2CEC4); // kBorder
  static const borderSoft = Color(0xFFE2DED5); // kBorderSoft
  static const borderPanel = Color(0xFFDDD9D0); // kBorderPanel
  static const scrim = Color(0x611C1D22); // kScrim
  static const shadow = Color(0xFF000000); // Colors.black do tema
}
