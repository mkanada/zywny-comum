// DS01: o contraste das cores do token clássico, medido pela WCAG 2. Os pares
// que passam em AA (≥ 4,5) podem levar texto; os que não passam só servem para
// ornamento — o guia diz "não use para texto".
//
// Desde o DS07 as cores de significado (`inkMuted`, `ok`, `lowScore`, `bad`,
// `good`) também levam texto sobre `surface`, `card`, `background` e
// `panelSide`.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

/// A razão de contraste WCAG 2 entre duas cores opacas.
double contraste(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final (claro, escuro) = la > lb ? (la, lb) : (lb, la);
  return (claro + 0.05) / (escuro + 0.05);
}

void main() {
  final c = ZywnyColors.classic;
  _textosSobreFundos(c);
  _destaquesSobreFundos(c);
  _coresFortes(c);
  _coresDeSignificado(c);
  _paresSemAa(c);
  _tonsDasPastilhas(c);
  _tonsDosSelos(c);
}

/// Os fundos em que texto normal aparece no app.
Map<String, Color> _fundos(ZywnyColors c) => {
  'background': c.background,
  'card': c.card,
  'surface': c.surface,
  'panelSide': c.panelSide,
  'chip': c.chip,
};

void _textosSobreFundos(ZywnyColors c) {
  void sobreOsFundos(String nome, Color cor) {
    for (final MapEntry(key: fundo, value: valor) in _fundos(c).entries) {
      expect(
        contraste(cor, valor),
        greaterThanOrEqualTo(4.5),
        reason: '$nome sobre $fundo',
      );
    }
  }

  test('ink sobre os fundos', () => sobreOsFundos('ink', c.ink));
  test(
    'inkCaption sobre os fundos',
    () => sobreOsFundos('inkCaption', c.inkCaption),
  );
  test(
    'iconQuiet sobre os fundos',
    () => sobreOsFundos('iconQuiet', c.iconQuiet),
  );
  test('accent sobre os fundos', () => sobreOsFundos('accent', c.accent));
  test(
    'accentDark sobre os fundos',
    () => sobreOsFundos('accentDark', c.accentDark),
  );
}

void _destaquesSobreFundos(ZywnyColors c) {
  test('accentDark sobre accentSoft', () {
    expect(
      contraste(c.accentDark, c.accentSoft),
      greaterThanOrEqualTo(4.5),
      reason: 'accentDark sobre accentSoft',
    );
  });

  test('inkCaption sobre accentSoft', () {
    expect(
      contraste(c.inkCaption, c.accentSoft),
      greaterThanOrEqualTo(4.5),
      reason: 'inkCaption sobre accentSoft',
    );
  });
}

void _coresFortes(ZywnyColors c) {
  void minimo(String nome, Color cor, Map<String, Color> fundos) {
    for (final MapEntry(key: fundo, value: valor) in fundos.entries) {
      expect(
        contraste(cor, valor),
        greaterThanOrEqualTo(4.5),
        reason: '$nome sobre $fundo',
      );
    }
  }

  test('onAccent sobre o destaque e as cores fortes', () {
    minimo('onAccent', c.onAccent, {
      'accent': c.accent,
      'ink': c.ink,
      'bad': c.bad,
      'good': c.good,
    });
  });
}

// As cores de significado levam texto sobre os quatro fundos principais. Os
// quatro fundos são os mesmos de `_textosSobreFundos`, menos `chip` (os pares
// sobre `chip` estão em `_paresSemAa`).
void _coresDeSignificado(ZywnyColors c) {
  final fundos = <String, Color>{
    'surface': c.surface,
    'card': c.card,
    'background': c.background,
    'panelSide': c.panelSide,
  };

  void sobreOsFundos(String nome, Color cor) {
    for (final MapEntry(key: fundo, value: valor) in fundos.entries) {
      expect(
        contraste(cor, valor),
        greaterThanOrEqualTo(4.5),
        reason: '$nome sobre $fundo',
      );
    }
  }

  test(
    'inkMuted sobre surface, card, background e panelSide',
    () => sobreOsFundos('inkMuted', c.inkMuted),
  );
  test(
    'ok sobre surface, card, background e panelSide',
    () => sobreOsFundos('ok', c.ok),
  );
  test(
    'lowScore sobre surface, card, background e panelSide',
    () => sobreOsFundos('lowScore', c.lowScore),
  );
  test(
    'bad sobre surface, card, background e panelSide',
    () => sobreOsFundos('bad', c.bad),
  );
  test(
    'good sobre surface, card, background e panelSide',
    () => sobreOsFundos('good', c.good),
  );
}

// O texto de cada tom de `ZPill` sobre o fundo da própria pastilha.
void _tonsDasPastilhas(ZywnyColors c) {
  for (final tom in ZTone.values) {
    test('ZTone.$tom: texto sobre o fundo do mesmo tom', () {
      final cores = zToneColors(c, tom);
      expect(
        contraste(cores.text, cores.background),
        greaterThanOrEqualTo(4.5),
        reason: 'ZTone.$tom sobre o próprio fundo',
      );
    });
  }
}

// O texto de cada `ZBadgeTone` sobre o fundo do selo (no `outline`, sobre
// `surface`, que é o fundo do cartão de trás).
void _tonsDosSelos(ZywnyColors c) {
  final fundos = <ZBadgeTone, Color>{
    ZBadgeTone.strong: c.accent,
    ZBadgeTone.soft: c.accentSoft,
    ZBadgeTone.neutral: c.chip,
    ZBadgeTone.outline: c.surface,
  };
  final textos = <ZBadgeTone, Color>{
    ZBadgeTone.strong: c.onAccent,
    ZBadgeTone.soft: c.accentDark,
    ZBadgeTone.neutral: c.inkCaption,
    ZBadgeTone.outline: c.inkCaption,
  };
  for (final MapEntry(key: tom, value: fundo) in fundos.entries) {
    test('ZBadgeTone.$tom: texto sobre o fundo do selo', () {
      expect(
        contraste(textos[tom]!, fundo),
        greaterThanOrEqualTo(4.5),
        reason: 'ZBadgeTone.$tom sobre o próprio fundo',
      );
    });
  }
}

// Os pares abaixo NÃO chegam a 4,5: ficam documentados para o guia dizer
// "não use para texto". Sobre `chip` (o fundo de pastilha) as cores de
// significado ficam logo abaixo de AA (≈ 4,42 a 4,46); o guia diz para não pôr
// texto nessas cores sobre `chip`.
void _paresSemAa(ZywnyColors c) {
  test('inkMuted sobre chip fica abaixo de AA', () {
    expect(
      contraste(c.inkMuted, c.chip),
      lessThan(4.5),
      reason: 'inkMuted sobre chip (≈4,42)',
    );
  });

  test('ok sobre chip fica abaixo de AA', () {
    expect(
      contraste(c.ok, c.chip),
      lessThan(4.5),
      reason: 'ok sobre chip (≈4,44)',
    );
  });

  test('lowScore sobre chip fica abaixo de AA', () {
    expect(
      contraste(c.lowScore, c.chip),
      lessThan(4.5),
      reason: 'lowScore sobre chip (≈4,44)',
    );
  });

  test('bad sobre chip fica abaixo de AA', () {
    expect(
      contraste(c.bad, c.chip),
      lessThan(4.5),
      reason: 'bad sobre chip (≈4,43)',
    );
  });

  test('good sobre chip fica abaixo de AA', () {
    expect(
      contraste(c.good, c.chip),
      lessThan(4.5),
      reason: 'good sobre chip (≈4,46)',
    );
  });
}
