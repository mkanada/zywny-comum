import 'package:flutter/material.dart';

import 'zywny_colors.dart';
import 'zywny_layout.dart';
import 'zywny_radius.dart';
import 'zywny_space.dart';
import 'zywny_type.dart';

/// Os tokens do design system (DS00), pendurados no tema como extensão.
@immutable
class ZywnyTokens extends ThemeExtension<ZywnyTokens> {
  const ZywnyTokens({
    required this.colors,
    required this.space,
    required this.radius,
    required this.text,
    required this.layout,
  });

  /// Os valores de hoje. `final`, não `const`: os estilos vêm do google_fonts.
  static final ZywnyTokens classic = ZywnyTokens(
    colors: ZywnyColors.classic,
    space: ZywnySpace.classic,
    radius: ZywnyRadius.classic,
    text: ZywnyType.classic(ZywnyColors.classic),
    layout: ZywnyLayout.classic,
  );

  /// As cores.
  final ZywnyColors colors;

  /// Os espaçamentos.
  final ZywnySpace space;

  /// Os raios de canto.
  final ZywnyRadius radius;

  /// Os estilos de texto (o grupo `type` do DS00). Chama-se `text`, e não
  /// `type`, porque `ThemeExtension.type` é a chave do mapa de extensões do
  /// tema: sobrescrevê-lo fazia `Theme.of(context).extension<ZywnyTokens>()`
  /// devolver `null`.
  final ZywnyType text;

  /// As medidas de layout.
  final ZywnyLayout layout;

  @override
  ZywnyTokens copyWith({
    ZywnyColors? colors,
    ZywnySpace? space,
    ZywnyRadius? radius,
    ZywnyType? text,
    ZywnyLayout? layout,
  }) => ZywnyTokens(
    colors: colors ?? this.colors,
    space: space ?? this.space,
    radius: radius ?? this.radius,
    text: text ?? this.text,
    layout: layout ?? this.layout,
  );

  /// Troca de tema sem animação: metade do caminho já é o outro.
  @override
  ZywnyTokens lerp(ZywnyTokens? other, double t) =>
      other == null || t < 0.5 ? this : other;

  /// Os mesmos tokens no [fator] do tamanho da interface (as configurações):
  /// espaços, raios, textos e alvo de toque multiplicados; as cores e a
  /// largura máxima da coluna não mudam. Com `1.0`, tudo igual ao original.
  ZywnyTokens scaled(double fator) => ZywnyTokens(
    colors: colors,
    space: space.scaled(fator),
    radius: radius.scaled(fator),
    text: text.scaled(fator),
    layout: layout.scaled(fator),
  );
}

/// `context.zt`: os tokens do tema (os clássicos, se o tema não os tem).
extension ZywnyTokensContext on BuildContext {
  /// Os tokens do tema.
  ZywnyTokens get zt =>
      Theme.of(this).extension<ZywnyTokens>() ?? ZywnyTokens.classic;
}
