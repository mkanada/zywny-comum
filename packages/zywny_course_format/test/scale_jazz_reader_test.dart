// JZ10 — as escalas do método no leitor: aceitas no `play-pattern` (nos padrões
// que leem o `scale:`) e no `echo`, com a sugestão no nome errado.
import 'package:test/test.dart';
import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_course_format/course_reader.dart';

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

const _scales = [
  'major-blues',
  'bebop-major',
  'bebop-dorian',
  'locrian-natural-2',
  'major-sixth-diminished',
  'minor-sixth-diminished',
];

Future<CourseReadResult> _read(String body) => readCourse(
  MemoryCourseFiles({
    'course.md': _course,
    'lessons/01-um.md':
        '---\nid: um\ntitle: Um\n---\n\n```zywny-exercise\n$body```\n',
  }),
);

String _pattern(String scale, String pattern) =>
    '''
id: p
type: play-pattern
title: P
pattern: $pattern
scale: $scale
${pattern == 'sequence' ? 'motif: [1, 2, 3, 1]\n' : ''}''';

List<String> _messages(CourseReadResult result) => [
  for (final issue in result.issues) issue.toString(),
];

void main() {
  _porEscala();
  _erros();
}

void _porEscala() {
  for (final scale in _scales) {
    test('`$scale` entra nos padrões que leem a escala', () async {
      for (final pattern in ['scale', 'three-note', 'sequence']) {
        final result = await _read(_pattern(scale, pattern));
        expect(_messages(result), isEmpty, reason: pattern);
        final spec =
            result.course!.lessons.single.exercises.single as PlayPatternSpec;
        expect(spec.scale.wire, scale);
      }
    });

    test('`$scale` é erro nos padrões que não leem a escala', () async {
      for (final pattern in [
        'five-finger',
        'arpeggio',
        'chromatic',
        'broken-chord',
        'diatonic-chords',
      ]) {
        final result = await _read(_pattern(scale, pattern));
        expect(
          _messages(result).join('\n'),
          contains('`scale: $scale` só vale com `pattern: scale'),
          reason: pattern,
        );
      }
    });

    test('`$scale` entra no `source` do echo', () async {
      final result = await _read('''
id: e
type: echo
title: E
source: {scale: $scale, key: C, range: C4-C6}
''');
      expect(_messages(result), isEmpty);
      final spec = result.course!.lessons.single.exercises.single as EchoSpec;
      expect((spec.source as EchoScaleSource).scale.wire, scale);
    });
  }
}

void _erros() {
  test('as escalas antigas seguem aceitas em qualquer padrão', () async {
    final result = await _read(_pattern('dorian', 'arpeggio'));
    expect(_messages(result), isEmpty);
  });

  test('nome errado sugere o certo, no play-pattern e no echo', () async {
    final pattern = await _read(_pattern('bebop-mayor', 'scale'));
    expect(_messages(pattern).join('\n'), contains('`bebop-major`'));
    final echo = await _read('''
id: e
type: echo
title: E
source: {scale: locrian-natural, key: C}
''');
    expect(_messages(echo).join('\n'), contains('`locrian-natural-2`'));
  });

  test('`fingering: true` nas escalas novas avisa que não há dedos', () async {
    for (final scale in _scales) {
      final result = await _read(
        '${_pattern(scale, 'scale')}fingering: true\n',
      );
      expect(
        _messages(result).join('\n'),
        contains('sem dedilhado'),
        reason: scale,
      );
    }
  });
}
