// JZ06 — os moldes novos e o `voicing:` por graus no leitor: a lista certa, os
// erros, a faixa em que o molde tem de caber e a grade do `play-chart`.
import 'package:test/test.dart';
import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_course_format/course_reader.dart';
import 'package:zywny_course_format/vocabulary.dart';

const _course = '''---
format: 1
id: t
title: T
author: a
version: "1"
lessons: [um]
---

Oi.
''';

Future<CourseReadResult> _read(String body) => readCourse(
  MemoryCourseFiles({
    'course.md': _course,
    'lessons/01-um.md':
        '---\nid: um\ntitle: Um\n---\n\n```zywny-exercise\nid: x\n'
        'title: X\n$body\npass: {accuracy: 80}\n```\n',
  }),
);

Future<CourseReadResult> _chord(String keys, {String chords = '[G7alt]'}) =>
    _read('type: play-chord\nchords: $chords\n$keys');

Future<CourseReadResult> _chart(
  String keys, {
  String chart = '| Dm7 |',
  String pattern = 'block',
}) => _read('type: play-chart\nchart: "$chart"\npattern: $pattern\n$keys');

String _issues(CourseReadResult result) => result.issues.join('\n');

T _spec<T extends ExerciseSpec>(CourseReadResult result) {
  expect(result.hasErrors, isFalse, reason: _issues(result));
  return result.course!.lessons.single.exercises.single as T;
}

const _novos = [
  'two-hand-a',
  'two-hand-b',
  'rootless-3',
  'so-what-9',
  'sixth-dim',
  'sixth-dim-drop-2',
  'five-voice',
];

void main() {
  _moldes();
  _graus();
  _faixa();
  _grade();
  _unattacked();
}

void _moldes() {
  test('os nomes novos entram no `voicing:`', () async {
    expect(kVoicingShapes.keys, containsAll(_novos));
    for (final molde in _novos) {
      final cifra = molde.startsWith('sixth') ? '[C6]' : '[Dm7]';
      final spec = _spec<PlayChordSpec>(
        await _chord('voicing: $molde', chords: cifra),
      );
      expect(spec.voicing, molde);
      expect(spec.voicingDegrees, isNull);
    }
  });

  test('um molde que a cifra não forma é erro', () async {
    for (final (molde, cifra) in const [
      ('sixth-dim', 'Cmaj7'),
      ('two-hand-a', 'Dm7b5'),
      ('five-voice', 'C'),
    ]) {
      final result = await _chord('voicing: $molde', chords: '[$cifra]');
      expect(_issues(result), contains('`$molde` não cabe em `$cifra`'));
    }
  });
}

void _graus() {
  group('a lista de graus', () {
    test('é lida, de baixo para cima', () async {
      final result = await _chord(
        'voicing: [b7, b9, 3, b13]\nvoice-order: false',
      );
      final spec = _spec<PlayChordSpec>(result);
      expect(spec.voicingDegrees, ['b7', 'b9', '3', 'b13']);
      expect(spec.voicing, 'b7 b9 3 b13');
      expect(_issues(result), isEmpty, reason: 'lista tem ordem: sem aviso');
      final chart = _spec<PlayChartSpec>(await _chart('voicing: [b3, 5, b7]'));
      expect(chart.voicingDegrees, ['b3', '5', 'b7']);
    });

    for (final (nome, lista, erro) in const [
      ('grau repetido', '[3, b7, 3]', 'grau repetido em `voicing`: `3`'),
      ('a mesma nota com dois nomes', '[b3, "#9"]', 'grau repetido'),
      ('grau que não existe', '[3, b8]', 'grau que não existe'),
      (
        'molde e graus juntos',
        '[rootless-a, 9]',
        'é um molde ou uma lista de graus, não os dois',
      ),
      ('um grau só', '[3]', 'pelo menos dois'),
      ('lista vazia', '[]', 'voicing'),
    ]) {
      test('$nome é erro', () async {
        expect(_issues(await _chord('voicing: $lista')), contains(erro));
      });
    }

    test('texto, número e mapa que não são molde são erro', () async {
      for (final valor in ['"b7 b9 3"', '7', '{a: 1}']) {
        final result = await _chord('voicing: $valor');
        expect(_issues(result), contains('`voicing` aceita'), reason: valor);
      }
    });

    test('com `inversion` é erro', () async {
      final result = await _chord('voicing: [3, b7]\ninversion: root');
      expect(_issues(result), contains('tire `inversion`'));
    });
  });
}

void _faixa() {
  group('o molde novo tem de caber na faixa efetiva', () {
    for (final (nome, keys, cifra) in const [
      ('two-hand-a numa oitava', 'voicing: two-hand-a\nrange: C3-C4', '[G7]'),
      (
        'so-what-9 só na esquerda',
        'voicing: so-what-9\nhand: left\nrange: C3-C5',
        '[Dm7]',
      ),
      ('graus numa quinta', 'voicing: [b7, b9, 3]\nrange: C3-G3', '[G7]'),
    ]) {
      test('$nome é erro', () async {
        final result = await _chord(keys, chords: cifra);
        expect(result.hasErrors, isTrue);
        expect(_issues(result), contains('não cabe'));
      });
    }

    test('com faixa larga, passa', () async {
      _spec<PlayChordSpec>(
        await _chord('voicing: two-hand-a\nrange: C2-C6', chords: '[G7]'),
      );
    });
  });
}

void _grade() {
  group('o molde tem de se montar em toda cifra da grade', () {
    test('rootless numa tríade é erro', () async {
      final result = await _chart('voicing: rootless-a', chart: '| Dm7 | C |');
      expect(result.hasErrors, isTrue);
      expect(_issues(result), contains('`rootless-a` não cabe em `C`'));
    });

    test('pela progressão da biblioteca também', () async {
      final result = await _read(
        'type: play-chart\nchart: {progression: ii-V-I, key: C}\n'
        'pattern: block\nvoicing: sixth-dim',
      );
      expect(_issues(result), contains('`sixth-dim` não cabe em'));
    });

    test('a grade que forma o molde passa', () async {
      _spec<PlayChartSpec>(
        await _chart('voicing: two-hand-a', chart: '| Dm7 G7 | Cmaj7 | N.C. |'),
      );
      _spec<PlayChartSpec>(
        await _chart('voicing: sixth-dim-drop-2', chart: '| C6 Ddim7 |'),
      );
    });
  });
}

void _unattacked() {
  group('a cifra que o molde não ataca com o acorde não é conferida', () {
    for (final (nome, chart, pattern) in const [
      ('molde sem `C` (walking-bass)', '| C |', 'walking-bass'),
      (
        'molde próprio só de graus',
        '| C |',
        '{grid: 4, left: "B . 5 .", right: ". . . ."}',
      ),
      (
        'a tríade entra depois do único `C`',
        '| Dm7 C |',
        '{grid: 4, left: "B . 5 .", right: "C . . ."}',
      ),
    ]) {
      test(nome, () async {
        final result = await _chart(
          'voicing: rootless-a',
          chart: chart,
          pattern: pattern,
        );
        _spec<PlayChartSpec>(result);
      });
    }

    test('com o `C` sobre a tríade, continua recusando', () async {
      final result = await _chart(
        'voicing: rootless-a',
        chart: '| Dm7 C |',
        pattern: '{grid: 4, left: "B . 5 .", right: "C . C ."}',
      );
      expect(result.hasErrors, isTrue);
      expect(_issues(result), contains('`rootless-a` não cabe em `C`'));
    });
  });
}
