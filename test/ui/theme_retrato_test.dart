// DS01: o tema montado dos tokens é o mesmo de antes, campo a campo.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/ui/theme.dart';
import 'package:zywny_ui/zywny_ui.dart';

void main() {
  test('o tema é o de antes do DS01', () {
    final t = buildAppTheme();
    expect(t.useMaterial3, isTrue);
    expect(t.colorScheme, kAppColorScheme);
    expect(t.scaffoldBackgroundColor, kLibraryBg);
    expect(t.dialogTheme.backgroundColor, kSurface);
    expect(t.dialogTheme.surfaceTintColor, Colors.transparent);
    expect(
      (t.dialogTheme.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(16),
    );
    expect(t.bottomSheetTheme.backgroundColor, kSurface);
    expect(t.bottomSheetTheme.modalBackgroundColor, kSurface);
    expect(t.snackBarTheme.backgroundColor, kInk);
    expect(t.snackBarTheme.contentTextStyle?.color, Colors.white);
    expect(t.snackBarTheme.behavior, SnackBarBehavior.floating);
    expect(t.appBarTheme.backgroundColor, kPanelSideBg);
    expect(t.appBarTheme.surfaceTintColor, Colors.transparent);
    expect(t.appBarTheme.foregroundColor, kInk);
    expect(t.appBarTheme.titleTextStyle?.fontSize, 22);
    expect(t.appBarTheme.titleTextStyle?.fontWeight, FontWeight.w600);
    expect(
      t.appBarTheme.titleTextStyle?.fontFamily,
      startsWith('SourceSerif4'),
    );
    expect(t.textTheme.bodyMedium?.color, kInk);
    expect(t.textTheme.bodyMedium?.fontFamily, startsWith('IBMPlexSans'));
    expect(t.textTheme.headlineSmall?.color, kInk);
    expect(t.filledButtonTheme.style?.backgroundColor?.resolve({}), kAccent);
    expect(
      t.filledButtonTheme.style?.foregroundColor?.resolve({}),
      Colors.white,
    );
    expect(t.textButtonTheme.style?.foregroundColor?.resolve({}), kAccent);
    expect(t.outlinedButtonTheme.style?.foregroundColor?.resolve({}), kAccent);
    expect(
      t.outlinedButtonTheme.style?.side?.resolve({}),
      const BorderSide(color: kBorder),
    );
    expect(
      t.switchTheme.thumbColor?.resolve({WidgetState.selected}),
      Colors.white,
    );
    expect(t.switchTheme.thumbColor?.resolve({}), kInkMuted);
    expect(t.switchTheme.trackColor?.resolve({WidgetState.selected}), kAccent);
    expect(t.switchTheme.trackColor?.resolve({}), kChipBg);
    expect(t.switchTheme.trackOutlineColor?.resolve({}), kBorder);
    expect(t.sliderTheme.inactiveTrackColor, kBorder);
    expect(
      t.segmentedButtonTheme.style?.backgroundColor?.resolve({
        WidgetState.selected,
      }),
      kAccentSoftBg,
    );
    expect(
      t.segmentedButtonTheme.style?.foregroundColor?.resolve({
        WidgetState.selected,
      }),
      kAccentDark,
    );
    expect(t.progressIndicatorTheme.color, kAccent);
  });

  test('DS07: o título dos diálogos é serifado, como o da barra', () {
    final t = buildAppTheme();
    expect(t.dialogTheme.titleTextStyle?.fontSize, 22);
    expect(t.dialogTheme.titleTextStyle?.fontWeight, FontWeight.w600);
    expect(t.dialogTheme.titleTextStyle?.color, kInk);
    expect(t.dialogTheme.titleTextStyle?.height, 1.45);
    expect(
      t.dialogTheme.titleTextStyle?.fontFamily,
      startsWith('SourceSerif4'),
    );
  });

  test('o esquema dos tokens é o kAppColorScheme', () {
    expect(zColorSchemeOf(ZywnyColors.classic), kAppColorScheme);
  });

  test('o tema leva os tokens', () {
    expect(buildAppTheme().extension<ZywnyTokens>(), same(ZywnyTokens.classic));
  });

  test('as constantes k… são as da paleta', () {
    expect(kInk, ZywnyColors.classic.ink);
    expect(kLibraryBg, ZywnyColors.classic.background);
    expect(kScrim, ZywnyColors.classic.scrim);
  });
}
