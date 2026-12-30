// JZ09 — `continuous`, `forms: alternate`, `show: chart | key | next` e
// `pass: {keys: N}` na leitura do `play-chart`, com os erros.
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

Future<CourseReadResult> _read(String exercise) => readCourse(
  MemoryCourseFiles({
    'course.md': _course,
    'lessons/01-um.md':
        '---\nid: um\ntitle: Um\n---\n\n```zywny-exercise\n$exercise```\n',
  }),
);

const _base =
    'id: a\ntitle: A\ntype: play-chart\n'
    'chart: {progression: ii-V-I, key: C}\npattern: charleston\n';

const _rootless = 'voicing: rootless-a\n';

Future<PlayChartSpec> _spec(String extra, {String base = _base}) async {
  final result = await _read('$base$extra');
  expect(result.issues, isEmpty, reason: result.issues.join('\n'));
  return result.course!.lessons.single.exercises.single as PlayChartSpec;
}

Future<String> _errorOf(String extra, {String base = _base}) async {
  final result = await _read('$base$extra');
  final errors = result.issues.where((i) => i.isError).join('\n');
  expect(errors, isNotEmpty, reason: extra);
  return errors;
}

void main() {
  group('o que abre', _accepted);
  group('o que é erro', _refused);
}

void _accepted() {
  test('sem as chaves, nada muda', () async {
    final spec = await _spec('keys: [C, F]\n');
    expect(spec.continuous, isFalse);
    expect(spec.alternateForms, isFalse);
    expect(spec.show, ChartShow.chords);
    expect(spec.pass.keys, isNull);
  });

  test('continuous com cycle, com lista e com all', () async {
    for (final keys in [
      'cycle: whole-tone\n',
      'keys: [C, F]\n',
      'keys: all\n',
    ]) {
      expect((await _spec('${keys}continuous: true\n')).continuous, isTrue);
    }
  });

  test('forms, show e pass.keys', () async {
    for (final voicing in kFormShapes.keys) {
      final spec = await _spec('voicing: $voicing\nforms: alternate\n');
      expect(spec.alternateForms, isTrue, reason: voicing);
    }
    for (final show in ['chart', 'key', 'next']) {
      final spec = await _spec(
        'cycle: 5ths\ncontinuous: true\nshow: $show\npass: {keys: 12}\n',
      );
      expect(spec.show.wire, show);
      expect(spec.pass.keys, 12);
    }
  });
}

void _refused() {
  test('continuous sem tons, com random, com tipo errado', () async {
    expect(await _errorOf('continuous: true\n'), contains('pede os tons'));
    expect(
      await _errorOf('keys: random\ncontinuous: true\n'),
      contains('use `all`'),
    );
    expect(await _errorOf('continuous: sim\n'), contains('continuous'));
  });

  test('o limite de 192 compassos', () async {
    // 12 tons × 4 compassos × 4 voltas = 192; a quinta passa.
    await _spec('cycle: 5ths\ncontinuous: true\nchoruses: 4\n');
    expect(
      await _errorOf('cycle: 5ths\ncontinuous: true\nchoruses: 5\n'),
      contains('240 compassos'),
    );
    // Sem `continuous`, as 5 voltas seguem valendo.
    await _spec('cycle: 5ths\nchoruses: 5\n');
  });

  test('forms: o molde sem formas, sem ordem e sem acorde', () async {
    expect(await _errorOf('forms: alternate\n'), contains('formas A e B'));
    for (final voicing in [
      'voicing: block\n',
      'voicing: [3, b7]\n',
      'voicing: 7-3\n',
    ]) {
      expect(
        await _errorOf('${voicing}forms: alternate\n'),
        contains('formas A e B'),
        reason: voicing,
      );
    }
    expect(
      await _errorOf('${_rootless}voice-order: false\nforms: alternate\n'),
      contains('voice-order: false'),
    );
    expect(
      await _errorOf('${_rootless}forms: alterna\n'),
      contains('alternate'),
    );
    expect(
      await _errorOf(
        '${_rootless}forms: alternate\n',
        base: _base.replaceFirst(
          'pattern: charleston',
          'pattern: {grid: 4, left: "1 . 5 .", right: ". . . ."}',
        ),
      ),
      contains('não toca o acorde'),
    );
    // As duas formas têm de caber em cada cifra atacada.
    expect(
      await _errorOf(
        'voicing: shell-13\nforms: alternate\n',
        base: _base.replaceFirst(
          'chart: {progression: ii-V-I, key: C}',
          'chart: "| Csus4 |"',
        ),
      ),
      contains('uma das formas'),
    );
  });

  test('show key e next, e pass.keys, pedem continuous', () async {
    for (final show in ['key', 'next']) {
      expect(await _errorOf('show: $show\n'), contains('continuous: true'));
    }
    expect(await _errorOf('pass: {keys: 2}\n'), contains('continuous: true'));
    expect(
      await _errorOf('keys: [C, F]\ncontinuous: true\npass: {keys: 3}\n'),
      contains('mais tons limpos'),
    );
    expect(
      await _errorOf('cycle: 5ths\ncontinuous: true\npass: {keys: 0}\n'),
      contains('keys'),
    );
    final other = await _errorOf(
      'pass: {keys: 2}\n',
      base: 'id: a\ntitle: A\ntype: rhythm\nfigures: [quarter]\n',
    );
    expect(other, contains('keys'));
  });
}
