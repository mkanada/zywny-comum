import 'dart:ui' show Color;

/// A paleta "clássica" (a de hoje). Os valores moram aqui, em `static const`,
/// porque o campo de um objeto `const` não é expressão constante: assim
/// `ZywnyColors.classic` lê o mesmo valor. As constantes `k…` do zywny_comum,
/// que liam estes mesmos valores, foram removidas no DS14; a paleta é a fonte.
abstract final class ZClassicPalette {
  static const ink = Color(0xFF1C1D20);
  static const inkCaption = Color(0xFF5B5E66);
  static const inkMuted = Color(0xFF696B73); // DS07: escurecida até AA
  static const iconQuiet = Color(0xFF4A4D55);
  static const accent = Color(0xFF2F5BD3);
  static const accentDark = Color(0xFF1F3F9E);
  static const accentSoft = Color(0xFFE3E9FA);
  static const onAccent = Color(0xFFFFFFFF); // o branco do tema
  static const good = Color(0xFF0E795E); // DS07: escurecida até AA
  static const ok = Color(0xFF965F00); // DS07: escurecida até AA
  static const bad = Color(0xFFBF3E29); // DS07: escurecida até AA
  // DS07: só fundo suave (avisos, pastilhas); o texto usa good/ok/bad.
  static const goodTint = Color(0xFF0E7A5F);
  static const okTint = Color(0xFFC07A00);
  static const badTint = Color(0xFFC8412B);
  static const lowScore = Color(0xFF686B72); // DS07: escurecida até AA
  static const scoreNever = Color(0xFFDDD9D0);
  static const background = Color(0xFFEEECE7);
  static const card = Color(0xFFF4F2ED);
  static const surface = Color(0xFFFFFFFF);
  static const panelSide = Color(0xFFFBFAF7);
  static const chip = Color(0xFFECEAE4);
  static const border = Color(0xFFD2CEC4);
  static const borderSoft = Color(0xFFE2DED5);
  static const borderPanel = Color(0xFFDDD9D0);
  static const scrim = Color(0x611C1D22);
  static const shadow = Color(0xFF000000); // o preto do tema
}
