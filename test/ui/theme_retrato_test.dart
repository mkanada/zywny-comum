// DS01: o tema montado dos tokens é o mesmo de antes, campo a campo.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

void main() {
  test('o tema é o de antes do DS01', () {
    final t = buildAppTheme();
    expect(t.useMaterial3, isTrue);
    expect(t.colorScheme, zColorSchemeOf(ZywnyColors.classic));
    expect(t.scaffoldBackgroundColor, ZClassicPalette.background);
    expect(t.dialogTheme.backgroundColor, ZClassicPalette.surface);
    expect(t.dialogTheme.surfaceTintColor, Colors.transparent);
    expect(
      (t.dialogTheme.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(16),
    );
    expect(t.bottomSheetTheme.backgroundColor, ZClassicPalette.surface);
    expect(t.bottomSheetTheme.modalBackgroundColor, ZClassicPalette.surface);
    expect(t.snackBarTheme.backgroundColor, ZClassicPalette.ink);
    expect(t.snackBarTheme.contentTextStyle?.color, Colors.white);
    expect(t.snackBarTheme.behavior, SnackBarBehavior.floating);
    expect(t.appBarTheme.backgroundColor, ZClassicPalette.panelSide);
    expect(t.appBarTheme.surfaceTintColor, Colors.transparent);
    expect(t.appBarTheme.foregroundColor, ZClassicPalette.ink);
    expect(t.appBarTheme.titleTextStyle?.fontSize, 22);
    expect(t.appBarTheme.titleTextStyle?.fontWeight, FontWeight.w600);
    expect(
      t.appBarTheme.titleTextStyle?.fontFamily,
      startsWith('SourceSerif4'),
    );
    expect(t.textTheme.bodyMedium?.color, ZClassicPalette.ink);
    expect(t.textTheme.bodyMedium?.fontFamily, startsWith('IBMPlexSans'));
    expect(t.textTheme.headlineSmall?.color, ZClassicPalette.ink);
    expect(
      t.filledButtonTheme.style?.backgroundColor?.resolve({}),
      ZClassicPalette.accent,
    );
    expect(
      t.filledButtonTheme.style?.foregroundColor?.resolve({}),
      Colors.white,
    );
    expect(
      t.textButtonTheme.style?.foregroundColor?.resolve({}),
      ZClassicPalette.accent,
    );
    expect(
      t.outlinedButtonTheme.style?.foregroundColor?.resolve({}),
      ZClassicPalette.accent,
    );
    expect(
      t.outlinedButtonTheme.style?.side?.resolve({}),
      const BorderSide(color: ZClassicPalette.border),
    );
    expect(
      t.switchTheme.thumbColor?.resolve({WidgetState.selected}),
      Colors.white,
    );
    expect(t.switchTheme.thumbColor?.resolve({}), ZClassicPalette.inkMuted);
    expect(
      t.switchTheme.trackColor?.resolve({WidgetState.selected}),
      ZClassicPalette.accent,
    );
    expect(t.switchTheme.trackColor?.resolve({}), ZClassicPalette.chip);
    expect(
      t.switchTheme.trackOutlineColor?.resolve({}),
      ZClassicPalette.border,
    );
    expect(t.sliderTheme.inactiveTrackColor, ZClassicPalette.border);
    expect(
      t.segmentedButtonTheme.style?.backgroundColor?.resolve({
        WidgetState.selected,
      }),
      ZClassicPalette.accentSoft,
    );
    expect(
      t.segmentedButtonTheme.style?.foregroundColor?.resolve({
        WidgetState.selected,
      }),
      ZClassicPalette.accentDark,
    );
    expect(t.progressIndicatorTheme.color, ZClassicPalette.accent);
  });

  test('DS07: o título dos diálogos é serifado, como o da barra', () {
    final t = buildAppTheme();
    expect(t.dialogTheme.titleTextStyle?.fontSize, 22);
    expect(t.dialogTheme.titleTextStyle?.fontWeight, FontWeight.w600);
    expect(t.dialogTheme.titleTextStyle?.color, ZClassicPalette.ink);
    expect(t.dialogTheme.titleTextStyle?.height, 1.45);
    expect(
      t.dialogTheme.titleTextStyle?.fontFamily,
      startsWith('SourceSerif4'),
    );
  });

  test('DS14: o tema usa o esquema dos tokens', () {
    expect(buildAppTheme().colorScheme, zColorSchemeOf(ZywnyColors.classic));
  });

  test('o tema leva os tokens', () {
    expect(buildAppTheme().extension<ZywnyTokens>(), same(ZywnyTokens.classic));
  });
}
