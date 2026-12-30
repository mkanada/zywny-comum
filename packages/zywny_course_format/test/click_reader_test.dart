// JZ07 — `click:` na leitura: as palavras e o mapa, em cada tipo com tempo, e
// os erros (valor, tipo, combinação).
import 'package:test/test.dart';

import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_course_format/course_reader.dart';
import 'package:zywny_music/click_plan.dart';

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
    'media/m.musicxml': '<score-partwise/>',
  }),
);

/// Um exercício de cada tipo com tempo, sem `click:`.
const _exercises = {
  'rhythm': 'type: rhythm\nfigures: [quarter]\n',
  'play-score': 'type: play-score\nfile: media/m.musicxml\nmode: realtime\n',
  'play-pattern': 'type: play-pattern\npattern: scale\nmode: realtime\n',
  'play-chord': 'type: play-chord\nchords: [C, G]\nbpm: 80\n',
  'play-chart': 'type: play-chart\nchart: "| C |"\npattern: boogie\n',
  'echo': 'type: echo\nsource: {scale: major, key: C}\n',
  'harmonize': 'type: harmonize\nmelody: {file: media/m.musicxml}\n',
  'target-notes': 'type: target-notes\nchart: "| C |"\n',
  'follow-form':
      'type: follow-form\nmode: where\n'
      'chart: "| C | F | G | C | C | F | G | C |"\n',
  'play-lead-sheet': 'type: play-lead-sheet\nfile: media/m.musicxml\n',
};

String _exercise(String type, [String extra = '']) =>
    'id: a\ntitle: A\n${_exercises[type]}$extra';

Future<ExerciseSpec> _spec(String exercise) async {
  final result = await _read(exercise);
  expect(result.issues, isEmpty, reason: result.issues.join('\n'));
  return result.course!.lessons.single.exercises.single;
}

Future<String> _errorOf(String exercise) async {
  final result = await _read(exercise);
  final errors = result.issues.where((i) => i.isError).join('\n');
  expect(errors, isNotEmpty, reason: exercise);
  return errors;
}

void main() {
  for (final type in _exercises.keys) {
    test('$type: sem a chave é `null`; com ela, o plano', () async {
      expect((await _spec(_exercise(type))).click, isNull);
      final spec = await _spec(_exercise(type, 'click: {on: 4, off: 2}\n'));
      expect(spec.click, const ClickPlan.onOff(4, 2));
    });
  }

  test('as palavras', () async {
    for (final (word, plan) in const [
      ('all', ClickPlan.all()),
      ('2-4', ClickPlan.twoAndFour()),
      ('farol', ClickPlan.beacon()),
      ('none', ClickPlan.none()),
    ]) {
      final spec = await _spec(_exercise('play-chart', 'click: $word\n'));
      expect(spec.click, plan);
    }
  });

  test('`metronome` sozinho segue como era', () async {
    final spec = await _spec(
      _exercise('play-chart', 'metronome: false\n'),
    ) as PlayChartSpec;
    expect(spec.metronome, isFalse);
    expect(spec.click, isNull);
  });

  test('valor que não existe, com sugestão', () async {
    final error = await _errorOf(_exercise('play-chart', 'click: farrol\n'));
    expect(error, contains('`click` aceita all, 2-4, farol, none'));
    expect(error, contains('você quis dizer `farol`'));
  });

  test('tipo errado e mapa errado', () async {
    for (final value in ['4', 'true', '[all]']) {
      expect(
        await _errorOf(_exercise('play-chart', 'click: $value\n')),
        contains('`click` aceita'),
      );
    }
    expect(
      await _errorOf(_exercise('play-chart', 'click: {on: 4}\n')),
      contains('falta a chave obrigatória `off` em `click`'),
    );
    expect(
      await _errorOf(_exercise('play-chart', 'click: {on: 0, off: 4}\n')),
      contains('on'),
    );
    expect(
      await _errorOf(_exercise('play-chart', 'click: {on: 4, off: 4, x: 1}\n')),
      contains('x'),
    );
  });

  test('`click` e `metronome` juntos são erro', () async {
    expect(
      await _errorOf(_exercise('play-chart', 'click: all\nmetronome: true\n')),
      contains('`click` e `metronome` não valem juntos'),
    );
  });

  test('`2-4` só em 4/4 (e C)', () async {
    for (final exercise in [
      _exercise('rhythm', 'time: 3/4\nclick: 2-4\n'),
      _exercise(
        'play-chart',
        'time: 6/8\nclick: 2-4\n',
      ).replaceAll('boogie', 'any'),
      _exercise('target-notes', 'time: 3/4\nclick: 2-4\n'),
      _exercise('follow-form', 'time: 2/4\nclick: 2-4\n'),
      _exercise('play-chord', 'beats: 3\nclick: 2-4\n'),
    ]) {
      expect(await _errorOf(exercise), contains('`click: 2-4` só vale em 4/4'));
    }
    await _spec(
      _exercise(
        'play-chart',
        'time: C\nclick: 2-4\n',
      ).replaceAll('boogie', 'any'),
    );
    await _spec(_exercise('play-chord', 'beats: 4\nclick: 2-4\n'));
  });

  test('sem andamento, é aviso', () async {
    for (final exercise in [
      'id: a\ntitle: A\ntype: play-score\nfile: media/m.musicxml\n'
          'click: 2-4\n',
      'id: a\ntitle: A\ntype: play-pattern\npattern: scale\nclick: all\n',
      'id: a\ntitle: A\ntype: play-chord\nchords: [C, G]\nclick: all\n',
    ]) {
      final result = await _read(exercise);
      expect(result.issues.where((i) => i.isError), isEmpty);
      expect(result.issues.join(), contains('`click` não tem efeito'));
    }
  });

  test('tipo sem tempo não aceita a chave', () async {
    expect(
      await _errorOf(
        'id: a\ntitle: A\ntype: find-key\nnotes: [C4]\nclick: all\n',
      ),
      contains('click'),
    );
  });

  group('JZ08: `click-turn` e `click-return`', _passKeys);
}

const _meterTypes = ['play-score', 'play-pattern', 'play-chart'];

void _passKeys() {
  for (final type in _meterTypes) {
    group(type, () => _passKeysOf(type));
  }
  _passKeyErrors();
}

void _passKeysOf(String type) {
  test('cada chave com o `click` dela', () async {
    final turn = await _spec(
      _exercise(type, 'click: 2-4\npass: {click-turn: 0}\n'),
    );
    expect(turn.pass.clickTurn, 0);
    final back = await _spec(
      _exercise(type, 'click: {on: 4, off: 4}\npass: {click-return: 75}\n'),
    );
    expect(back.pass.clickReturn, 75);
  });

  test('sem as chaves, `null`', () async {
    final pass = (await _spec(_exercise(type))).pass;
    expect((pass.clickTurn, pass.clickReturn), (null, null));
  });

  test('sem o `click` que explica, ou com outro, é erro', () async {
    for (final click in ['', 'click: all\n', 'click: {on: 4, off: 4}\n']) {
      expect(
        await _errorOf(_exercise(type, '${click}pass: {click-turn: 0}\n')),
        contains('`click-turn` pede `click: 2-4`'),
      );
    }
    for (final click in ['', 'click: 2-4\n', 'click: all\n']) {
      expect(
        await _errorOf(_exercise(type, '${click}pass: {click-return: 75}\n')),
        contains('click'),
      );
    }
  });
}

void _passKeyErrors() {
  test('valor e tipo errados', () async {
    for (final pass in [
      '{click-turn: -1}',
      '{click-turn: sim}',
      '{click-turn: 21}',
    ]) {
      await _errorOf(_exercise('play-chart', 'click: 2-4\npass: $pass\n'));
    }
    for (final pass in ['{click-return: 5}', '{click-return: auto}']) {
      await _errorOf(
        _exercise('play-chart', 'click: {on: 4, off: 4}\npass: $pass\n'),
      );
    }
  });

  test('não vale no modo espera nem nos outros tipos', () async {
    expect(
      await _errorOf(
        'id: a\ntitle: A\ntype: play-pattern\npattern: scale\n'
        'click: 2-4\npass: {click-turn: 0}\n',
      ),
      contains('modo espera'),
    );
    for (final type in _exercises.keys.where((t) => !_meterTypes.contains(t))) {
      expect(
        await _errorOf(_exercise(type, 'click: 2-4\npass: {click-turn: 0}\n')),
        contains('`click-turn` não vale'),
        reason: type,
      );
    }
  });
}
