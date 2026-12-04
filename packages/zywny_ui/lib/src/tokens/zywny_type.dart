import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:google_fonts/google_fonts.dart';

import 'zywny_colors.dart';

/// A legenda pequena da escala.
const double _zCaptionSmall = 12;

/// A legenda da escala.
const double _zCaption = 13;

/// O texto corrido da escala.
const double _zBody = 15;

/// O título de seção da escala.
const double _zSection = 18;

/// O título de destaque da escala.
const double _zTitle = 22;

/// O número grande da escala.
const double _zDisplay = 28;

/// O maior degrau da escala.
const double _zHero = 40;

/// A cifra grande, lida de longe (56). Fica fora de [kZTypeScale] de
/// propósito: o maior degrau da escala continua o 40.
const double _zDisplayLarge = 56;

/// A escala de tamanhos de texto (DS00, decisão 3). Todo `fontSize` do app
/// deve cair num destes valores (a migração começa no DS07).
const List<double> kZTypeScale = [
  _zCaptionSmall,
  _zCaption,
  _zBody,
  _zSection,
  _zTitle,
  _zDisplay,
  _zHero,
];

/// Os estilos de texto do app (DS00).
@immutable
class ZywnyType {
  const ZywnyType({
    required this.display,
    required this.displayLarge,
    required this.title,
    required this.section,
    required this.body,
    required this.bodyStrong,
    required this.caption,
    required this.captionSmall,
    required this.label,
  });

  /// Os estilos clássicos: serifa (Source Serif 4) nos títulos, IBM Plex Sans no resto.
  factory ZywnyType.classic(ZywnyColors c) => ZywnyType(
    display: GoogleFonts.sourceSerif4(
      fontSize: _zDisplay,
      fontWeight: FontWeight.w600,
      color: c.ink,
    ),
    displayLarge: GoogleFonts.sourceSerif4(
      fontSize: _zDisplayLarge,
      fontWeight: FontWeight.w600,
      color: c.ink,
    ),
    title: GoogleFonts.sourceSerif4(
      fontSize: _zTitle,
      fontWeight: FontWeight.w600,
      color: c.ink,
    ),
    section: GoogleFonts.sourceSerif4(
      fontSize: _zSection,
      fontWeight: FontWeight.w600,
      color: c.ink,
    ),
    body: GoogleFonts.ibmPlexSans(
      fontSize: _zBody,
      fontWeight: FontWeight.w400,
      color: c.ink,
    ),
    bodyStrong: GoogleFonts.ibmPlexSans(
      fontSize: _zBody,
      fontWeight: FontWeight.w600,
      color: c.ink,
    ),
    caption: GoogleFonts.ibmPlexSans(
      fontSize: _zCaption,
      fontWeight: FontWeight.w400,
      color: c.inkCaption,
    ),
    captionSmall: GoogleFonts.ibmPlexSans(
      fontSize: _zCaptionSmall,
      fontWeight: FontWeight.w400,
      color: c.inkCaption,
    ),
    label: GoogleFonts.ibmPlexSans(
      fontSize: _zCaption,
      fontWeight: FontWeight.w600,
      color: c.ink,
    ),
  );

  /// Número grande e título de destaque.
  final TextStyle display;

  /// A cifra grande, lida de longe: a serifa do [display] em 56, fora da
  /// escala.
  final TextStyle displayLarge;

  /// A barra e o título da tela.
  final TextStyle title;

  /// O título de seção.
  final TextStyle section;

  /// O texto corrido.
  final TextStyle body;

  /// O texto corrido em destaque.
  final TextStyle bodyStrong;

  /// A legenda.
  final TextStyle caption;

  /// A legenda pequena.
  final TextStyle captionSmall;

  /// O texto de pastilha e selo.
  final TextStyle label;

  /// Os mesmos estilos com o tamanho multiplicado por [fator] (o tamanho da
  /// interface das configurações). Só o `fontSize` muda: família, peso e cor
  /// continuam os mesmos.
  ZywnyType scaled(double fator) {
    TextStyle amplia(TextStyle estilo) =>
        estilo.copyWith(fontSize: estilo.fontSize! * fator);
    return ZywnyType(
      display: amplia(display),
      displayLarge: amplia(displayLarge),
      title: amplia(title),
      section: amplia(section),
      body: amplia(body),
      bodyStrong: amplia(bodyStrong),
      caption: amplia(caption),
      captionSmall: amplia(captionSmall),
      label: amplia(label),
    );
  }
}
