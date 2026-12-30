// JZ13b — `pass: {rubato}`: só no `play-score` em tempo real, e cada chave que
// mede contra o relógio é recusada junto.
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

const _score = 'type: play-score\nfile: media/m.musicxml\n';
const _realtime = '${_score}mode: realtime\n';

Future<CourseReadResult> _read(String exercise) => readCourse(
  MemoryCourseFiles({
    'course.md': _course,
    'lessons/01-um.md':
        '---\nid: um\ntitle: Um\n---\n\n'
        '```zywny-exercise\nid: a\ntitle: A\n$exercise```\n',
    'media/m.musicxml': '<score-partwise/>',
  }),
);

Future<PassCriteria> _ok(String exercise) async {
  final result = await _read(exercise);
  expect(
    result.issues.where((i) => i.isError),
    isEmpty,
    reason: result.issues.join('\n'),
  );
  return result.course!.lessons.single.exercises.single.pass;
}

Future<String> _error(String exercise) async {
  final result = await _read(exercise);
  final errors = result.issues.where((i) => i.isError).toList();
  expect(errors, isNotEmpty, reason: exercise);
  return errors.map((i) => '$i').join('\n');
}

String _with(String pass, {String keys = ''}) =>
    '$_realtime${keys}pass: {rubato: "80-130"$pass}\n';

void main() {
  test('a faixa entra no pass; sem a chave, nada', () async {
    expect((await _ok(_with(''))).rubato, (80, 130));
    expect((await _ok('${_realtime}pass: {accuracy: 80}\n')).rubato, isNull);
  });

  test('vale com os medidores que não olham o relógio', () async {
    final pass = await _ok(
      _with(
        ', pedal: 70, legato: 80, dynamics: true, balance: 10, evenness: 8, '
        'together: 40, accents: 5',
        keys: 'hand: both\nbpm: 60\nmeasures: "1-8"\nkeys: [C, F]\n',
      ),
    );
    expect((pass.rubato, pass.pedal), ((80, 130), 70));
  });

  test('valor errado e tipo errado', () async {
    for (final value in const ['"130-80"', '"10-130"', '80-300', 'sim', '5']) {
      await _error('${_realtime}pass: {rubato: $value}\n');
    }
  });

  test('só no play-score em tempo real', () async {
    for (final mode in const ['', 'mode: wait\n', 'mode: hold\n']) {
      expect(
        await _error('$_score${mode}pass: {rubato: "80-130"}\n'),
        contains('rubato'),
      );
    }
    for (final type in const [
      'type: rhythm\nfigures: [quarter]\n',
      'type: play-pattern\npattern: scale\nmode: realtime\n',
      'type: play-chart\nchart: "| C |"\npattern: boogie\n',
    ]) {
      expect(
        await _error('${type}pass: {rubato: "80-130"}\n'),
        contains('só vale no `play-score`'),
      );
    }
  });

  test('chaves do exercício que medem contra o relógio', () async {
    const keys = {
      'click': 'click: all\n',
      'swing': 'swing: 66\n',
      'curtain': 'curtain: true\n',
      'student': 'student: ["a b"]\n',
    };
    for (final MapEntry(:key, :value) in keys.entries) {
      expect(
        await _error(_with('', keys: value)),
        contains('`$key` não vale com `rubato`'),
      );
    }
  });

  test('chaves do pass que medem contra o relógio', () async {
    const passes = {
      'speed': 'speed: 90',
      'swing': 'swing: "60-70"',
      'steadiness': 'steadiness: 40',
      'staccato': 'staccato: 80',
      'tempo-ladder': 'tempo-ladder: {from: 60, to: 90, step: 5, back: 5}',
    };
    for (final MapEntry(:key, :value) in passes.entries) {
      expect(
        await _error(_with(', $value')),
        contains('`$key` não vale com `rubato`'),
      );
    }
    await _error(_with(', click-turn: 0'));
    await _error(_with(', click-return: 80'));
  });
}
