import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

void main() {
  _parte1();
  _parte2();
  _parte3();
  _parte4();
  _parte5();
  _parte6();
}

void _parte1() {
  test('ZywnyColors.classic tem os valores de hoje', () {
    expect(ZywnyColors.classic.ink, const Color(0xFF1C1D20));
    expect(ZywnyColors.classic.inkCaption, const Color(0xFF5B5E66));
    expect(ZywnyColors.classic.inkMuted, const Color(0xFF696B73));
    expect(ZywnyColors.classic.iconQuiet, const Color(0xFF4A4D55));
    expect(ZywnyColors.classic.accent, const Color(0xFF2F5BD3));
    expect(ZywnyColors.classic.accentDark, const Color(0xFF1F3F9E));
    expect(ZywnyColors.classic.accentSoft, const Color(0xFFE3E9FA));
    expect(ZywnyColors.classic.onAccent, const Color(0xFFFFFFFF));
    expect(ZywnyColors.classic.good, const Color(0xFF0E795E));
    expect(ZywnyColors.classic.ok, const Color(0xFF965F00));
    expect(ZywnyColors.classic.bad, const Color(0xFFBF3E29));
    expect(ZywnyColors.classic.goodTint, const Color(0xFF0E7A5F));
    expect(ZywnyColors.classic.okTint, const Color(0xFFC07A00));
    expect(ZywnyColors.classic.badTint, const Color(0xFFC8412B));
    expect(ZywnyColors.classic.lowScore, const Color(0xFF686B72));
    expect(ZywnyColors.classic.scoreNever, const Color(0xFFDDD9D0));
    expect(ZywnyColors.classic.background, const Color(0xFFEEECE7));
    expect(ZywnyColors.classic.card, const Color(0xFFF4F2ED));
    expect(ZywnyColors.classic.surface, const Color(0xFFFFFFFF));
    expect(ZywnyColors.classic.panelSide, const Color(0xFFFBFAF7));
    expect(ZywnyColors.classic.chip, const Color(0xFFECEAE4));
    expect(ZywnyColors.classic.border, const Color(0xFFD2CEC4));
    expect(ZywnyColors.classic.borderSoft, const Color(0xFFE2DED5));
    expect(ZywnyColors.classic.borderPanel, const Color(0xFFDDD9D0));
    expect(ZywnyColors.classic.scrim, const Color(0x611C1D22));
    expect(ZywnyColors.classic.shadow, const Color(0xFF000000));
  });

  test('ZywnySpace.classic tem os degraus do DS00', () {
    final space = ZywnySpace.classic;
    expect(space.xxs, 2);
    expect(space.xs, 4);
    expect(space.s, 8);
    expect(space.m, 12);
    expect(space.l, 16);
    expect(space.xl, 24);
    expect(space.xxl, 32);
    expect(space.of(ZSpace.m), 12);
    expect(space.of(ZSpace.xxl), 32);
  });
}

void _parte2() {
  test('ZywnyRadius.classic e ZywnyLayout.classic têm os valores de hoje', () {
    expect(ZywnyRadius.classic.s, 8);
    expect(ZywnyRadius.classic.m, 12);
    expect(ZywnyRadius.classic.l, 16);
    expect(ZywnyRadius.classic.pill, 999);
    expect(ZywnyLayout.classic.maxContentWidth, 720);
    expect(ZywnyLayout.classic.minTouchTarget, 48);
  });

  test('os estilos clássicos usam a escala e as famílias certas', () {
    final type = ZywnyTokens.classic.text;
    final estilos = [
      type.display,
      type.title,
      type.section,
      type.body,
      type.bodyStrong,
      type.caption,
      type.captionSmall,
      type.label,
    ];
    for (final estilo in estilos) {
      expect(kZTypeScale, contains(estilo.fontSize));
    }
    for (final estilo in [type.display, type.title, type.section]) {
      expect(estilo.fontFamily, startsWith('SourceSerif4'));
    }
    for (final estilo in [
      type.body,
      type.bodyStrong,
      type.caption,
      type.captionSmall,
      type.label,
    ]) {
      expect(estilo.fontFamily, startsWith('IBMPlexSans'));
    }
  });
}

void _parte3() {
  testWidgets('context.zt lê os tokens do tema', (tester) async {
    ZywnyTokens? doTema;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [ZywnyTokens.classic]),
        home: Builder(
          builder: (context) {
            doTema = context.zt;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(doTema, same(ZywnyTokens.classic));

    ZywnyTokens? semExtensao;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            semExtensao = context.zt;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(semExtensao, same(ZywnyTokens.classic));
  });

  test('lerp troca de tema sem animação', () {
    final outro = ZywnyTokens.classic.copyWith(
      radius: const ZywnyRadius(s: 1, m: 2, l: 3, pill: 4),
    );
    expect(ZywnyTokens.classic.lerp(outro, 0.4), same(ZywnyTokens.classic));
    expect(ZywnyTokens.classic.lerp(outro, 0.6), same(outro));
  });
}

void _parte4() {
  testWidgets('a extensão se acha pelo tipo (ThemeExtension.type intacto)', (
    tester,
  ) async {
    // Um campo chamado `type` sobrescrevia o ThemeExtension.type, a chave do
    // mapa de extensões: o extension<ZywnyTokens>() devolvia null.
    final outros = ZywnyTokens.classic.copyWith(
      space: const ZywnySpace(xxs: 1, xs: 2, s: 3, m: 4, l: 5, xl: 6, xxl: 7),
    );
    expect(outros.type, ZywnyTokens);
    final tema = ThemeData(extensions: [outros]);
    expect(tema.extension<ZywnyTokens>(), same(outros));
    ZywnyTokens? lido;
    await tester.pumpWidget(
      MaterialApp(
        theme: tema,
        home: Builder(
          builder: (context) {
            lido = context.zt;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(lido, same(outros));
  });
}

void _parte5() {
  test(
    'displayLarge: 56, fora da escala, com a serifa, o peso e a cor do display',
    () {
      final type = ZywnyTokens.classic.text;
      expect(type.displayLarge.fontSize, 56);
      expect(kZTypeScale, isNot(contains(56)));
      expect(kZTypeScale.last, 40);
      expect(type.displayLarge.fontFamily, type.display.fontFamily);
      expect(type.displayLarge.fontWeight, type.display.fontWeight);
      expect(type.displayLarge.color, type.display.color);
    },
  );
}

void _parte6() {
  test('scaled multiplica espaços, raios, textos e alvo de toque', () {
    final ampliado = ZywnyTokens.classic.scaled(1.5);
    expect(ampliado.space.m, 18);
    expect(ampliado.space.xxl, 48);
    expect(ampliado.radius.m, 18);
    expect(ampliado.radius.pill, 999);
    expect(ampliado.text.body.fontSize, 15 * 1.5);
    expect(ampliado.text.displayLarge.fontSize, 56 * 1.5);
    expect(ampliado.text.title.fontFamily, contains('SourceSerif4'));
    expect(ampliado.text.body.fontFamily, contains('IBMPlexSans'));
    expect(ampliado.layout.minTouchTarget, 48 * 1.5);
  });

  test('scaled não mexe nas cores nem na largura máxima da coluna', () {
    final ampliado = ZywnyTokens.classic.scaled(1.5);
    expect(ampliado.colors, same(ZywnyTokens.classic.colors));
    expect(ampliado.layout.maxContentWidth, 720);
  });

  test('scaled(1.0) repete os valores clássicos', () {
    final igual = ZywnyTokens.classic.scaled(1.0);
    expect(igual.space.m, ZywnySpace.classic.m);
    expect(igual.radius.l, ZywnyRadius.classic.l);
    expect(igual.text.body.fontSize, ZywnyTokens.classic.text.body.fontSize);
    expect(igual.layout.minTouchTarget, ZywnyLayout.classic.minTouchTarget);
  });

  testWidgets('o tema escalado chega ao context.zt', (tester) async {
    ZywnyTokens? lido;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(ZywnyTokens.classic.scaled(2.0)),
        home: Builder(
          builder: (context) {
            lido = context.zt;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(lido?.space.m, 24);
    expect(lido?.text.body.fontSize, 30);
  });
}
