import 'package:flutter/material.dart';
import 'package:zywny_ui/zywny_ui.dart';

// DS01: o tema mora no pacote zywny_ui; daqui ele é reexportado para quem já
// importava este arquivo. As constantes k… leem a paleta clássica do pacote
// (ZClassicPalette) e saem no DS14, com a migração.
export 'package:zywny_ui/zywny_ui.dart' show buildAppTheme, serifDisplay;

/// Paleta extraída do artefato "zywny — interface de estudo" (telas
/// `Celular*`). Sem pacote de fontes externo: título usa a pilha serif do
/// sistema (`serifDisplay`), o resto a sans padrão da plataforma.
const kInk = ZClassicPalette.ink;
const kInkCaption = ZClassicPalette.inkCaption;
const kInkMuted = ZClassicPalette.inkMuted;

/// Ícones "quietos" da barra de transporte larga (parar, andamento,
/// repetir, metrônomo) — mesmo `#4A4D55` do artboard, um tom mais escuro
/// que [kInkCaption].
const kIconQuiet = ZClassicPalette.iconQuiet;

const kAccent = ZClassicPalette.accent;
const kAccentDark = ZClassicPalette.accentDark;
const kAccentSoftBg = ZClassicPalette.accentSoft;

const kGoodColor = ZClassicPalette.good;
const kOkColor = ZClassicPalette.ok;
const kBadColor = ZClassicPalette.bad;
const kLowScoreColor = ZClassicPalette.lowScore;
const kScoreNeverColor = ZClassicPalette.scoreNever;

const kLibraryBg = ZClassicPalette.background;
const kLibraryCardBg = ZClassicPalette.card;
const kSurface = ZClassicPalette.surface;
const kPanelSideBg = ZClassicPalette.panelSide;
const kChipBg = ZClassicPalette.chip;

const kBorder = ZClassicPalette.border;
const kBorderSoft = ZClassicPalette.borderSoft;
const kBorderPanel = ZClassicPalette.borderPanel;

const kScrim = ZClassicPalette.scrim;

/// O esquema de cores do app, escrito à mão a partir da paleta acima. O
/// `fromSeed` gerava um primário arroxeado e superfícies lavanda: diálogos,
/// botões, interruptores e controles deslizantes não tinham a cor do resto
/// (U18, E1).
const kAppColorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: kAccent,
  onPrimary: Colors.white,
  primaryContainer: kAccentSoftBg,
  onPrimaryContainer: kAccentDark,
  secondary: kAccentDark,
  onSecondary: Colors.white,
  secondaryContainer: kAccentSoftBg,
  onSecondaryContainer: kAccentDark,
  tertiary: kGoodColor,
  onTertiary: Colors.white,
  error: kBadColor,
  onError: Colors.white,
  surface: kSurface,
  onSurface: kInk,
  onSurfaceVariant: kInkCaption,
  surfaceContainerLowest: kSurface,
  surfaceContainerLow: kPanelSideBg,
  surfaceContainer: kLibraryCardBg,
  surfaceContainerHigh: kChipBg,
  surfaceContainerHighest: kChipBg,
  outline: kBorder,
  outlineVariant: kBorderSoft,
  shadow: Colors.black,
  scrim: kScrim,
  inverseSurface: kInk,
  onInverseSurface: Colors.white,
  inversePrimary: kAccentSoftBg,
  surfaceTint: Colors.transparent,
);
