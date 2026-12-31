// JZ13 — os medidores novos do `pass`: cada chave nos tipos que a aceitam e os
// erros (valor, tipo de exercício, combinação).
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

Future<CourseReadResult> _read(String exercise) => readCourse(
  MemoryCourseFiles({
    'course.md': _course,
    'lessons/01-um.md':
        '---\nid: um\ntitle: Um\n---\n\n```zywny-exercise\n$exercise```\n',
    'media/m.musicxml': '<score-partwise/>',
  }),
);

const _accented = '{grid: 4, left: "B . . .", right: ". C> C C"}';

const _exercises = {
  'rhythm': 'type: rhythm\nfigures: [quarter]\n',
  'duo': 'type: rhythm\nright: "X X X X"\nleft: "X . X ."\nmeasures: 2\n',
  'play-score': 'type: play-score\nfile: media/m.musicxml\nmode: realtime\n',
  'play-pattern': 'type: play-pattern\npattern: scale\nmode: realtime\n',
  'play-chart': 'type: play-chart\nchart: "| C |"\npattern: boogie\n',
  'chart-accent': 'type: play-chart\nchart: "| C |"\npattern: $_accented\n',
  'walking': 'type: play-chart\nchart: "| C |"\npattern: walking-bass\n',
  'follow-where':
      'type: follow-form\nmode: where\n'
      'chart: "| C | F | G | C | C | F | G | C |"\n',
  'play-lead-sheet': 'type: play-lead-sheet\nfile: media/m.musicxml\n',
  'lead-free': 'type: play-lead-sheet\nfile: media/m.musicxml\nmelody: free\n',
};

String _exercise(String type, String pass) =>
    'id: a\ntitle: A\n${_exercises[type]}pass: $pass\n';

Future<PassCriteria> _pass(String type, String pass) async {
  final result = await _read(_exercise(type, pass));
  expect(
    result.issues.where((i) => i.isError),
    isEmpty,
    reason: '$type $pass: ${result.issues.join('\n')}',
  );
  return result.course!.lessons.single.exercises.single.pass;
}

Future<String> _error(String type, String pass) async {
  final result = await _read(_exercise(type, pass));
  final errors = result.issues.where((i) => i.isError).join('\n');
  expect(errors, isNotEmpty, reason: '$type $pass');
  return errors;
}

void main() {
  test('o padrão não muda: sem as chaves, nada é pedido', () async {
    final pass = await _pass('play-score', '{accuracy: 90}');
    expect(pass.offbeatAccent, isNull);
    expect(pass.fill, isNull);
    expect(pass.steadinessHand, isNull);
    final number = await _pass('play-score', '{steadiness: 40}');
    expect(number.steadiness, 40);
    expect(number.steadinessHand, isNull);
  });

  test('`offbeat-accent` é uma faixa nos tipos de partitura', () async {
    for (final type in ['rhythm', 'duo', 'play-score', 'play-pattern']) {
      final pass = await _pass(type, '{offbeat-accent: "4-20"}');
      expect(pass.offbeatAccent, (4, 20));
    }
  });

  test('`offbeat-accent` errado', () async {
    for (final value in ['"20-4"', '"0-80"', '12', 'auto']) {
      expect(
        await _error('play-score', '{offbeat-accent: $value}'),
        contains('faixa crescente'),
      );
    }
    expect(
      await _error('play-chart', '{offbeat-accent: "4-20"}'),
      contains('não vale em `play-chart`'),
    );
  });

  test('`steadiness: {hand, max}`', () async {
    final types = [
      'duo',
      'play-score',
      'play-pattern',
      'play-chart',
      'play-lead-sheet',
    ];
    for (final type in types) {
      // O `play-pattern` sem `hand` é só da direita.
      final hand = type == 'play-pattern' ? 'right' : 'left';
      final pass = await _pass(type, '{steadiness: {hand: $hand, max: 30}}');
      expect(pass.steadiness, 30);
      expect(pass.steadinessHand, hand);
    }
  });

  test('`steadiness` errado', () async {
    for (final value in [
      '5',
      '"x"',
      '{hand: both, max: 30}',
      '{hand: left}',
      '{max: 30}',
      '{hand: left, max: 5}',
    ]) {
      await _error('play-score', '{steadiness: $value}');
    }
    // O `follow-form` não conta como tempo real no leitor: nenhum `steadiness`
    // passa nele.
    await _error('follow-where', '{steadiness: 40}');
    for (final type in ['rhythm', 'play-pattern']) {
      expect(
        await _error(type, '{steadiness: {hand: left, max: 30}}'),
        contains('`steadiness` com `hand`'),
      );
    }
    expect(
      await _error('lead-free', '{steadiness: {hand: right, max: 30}}'),
      contains('melody: free'),
    );
  });

  test('`balance` e `evenness` na grade', () async {
    for (final type in ['play-chart', 'play-lead-sheet', 'lead-free']) {
      final pass = await _pass(type, '{balance: 15, evenness: 8}');
      expect((pass.balance, pass.evenness), (15, 8));
    }
    await _pass('play-chart', '{balance: 15, balance-voice: right}');
    // O `walking-bass` é uma nota por vez.
    expect(
      await _error('walking', '{balance: 15}'),
      contains('nunca pede duas'),
    );
    expect(
      await _error('walking', '{balance: 15, balance-voice: left}'),
      contains('só toca uma'),
    );
    await _error('play-lead-sheet', '{balance: 15, balance-voice: right}');
    await _error('follow-where', '{balance: 15}');
  });

  test('`accents` na grade pede acento no molde ou na melodia', () async {
    await _pass('chart-accent', '{accents: 8}');
    await _pass('play-lead-sheet', '{accents: 8}');
    expect(
      await _error('play-chart', '{accents: 8}'),
      contains('acento (`C>`)'),
    );
    expect(await _error('lead-free', '{accents: 8}'), contains('melody: free'));
  });

  test('`together` vale na partitura e nos blocos da lead sheet', () async {
    for (final type in ['rhythm', 'duo', 'play-score', 'play-pattern']) {
      final pass = await _pass(type, '{together: 40}');
      expect(pass.together, 40);
    }
    for (final style in ['locked-hands', 'drop-2-melody', 'red-garland']) {
      final result = await _read(
        'id: a\ntitle: A\ntype: play-lead-sheet\nfile: media/m.musicxml\n'
        'style: $style\npass: {together: 40}\n',
      );
      expect(
        result.issues.where((i) => i.isError),
        isEmpty,
        reason: '$style: ${result.issues.join('\n')}',
      );
      expect(result.course!.lessons.single.exercises.single.pass.together, 40);
    }
    for (final style in [null, 'ballad', 'stride']) {
      final result = await _read(
        'id: a\ntitle: A\ntype: play-lead-sheet\nfile: media/m.musicxml\n'
        '${style == null ? '' : 'style: $style\n'}pass: {together: 40}\n',
      );
      expect(
        result.issues.where((i) => i.isError).map((i) => i.message).join('\n'),
        contains(
          '`together` no `play-lead-sheet` só vale nos estilos de bloco',
        ),
      );
    }
    await _error('follow-where', '{together: 40}');
  });

  test('`fill` pede `balance-voice` de mão, no `play-score`', () async {
    final pass = await _pass('play-score', '{fill: 8, balance-voice: right}');
    expect((pass.fill, pass.balanceVoice), (8, 'right'));
    expect(await _error('play-score', '{fill: 8}'), contains('balance-voice'));
    expect(
      await _error('play-score', '{fill: 8, balance-voice: top}'),
      contains('a mão da melodia'),
    );
    expect(
      await _error('play-pattern', '{fill: 8, balance-voice: right}'),
      contains('não vale em `play-pattern`'),
    );
    await _error('play-score', '{fill: 0, balance-voice: right}');
    expect(
      await _error('play-score', '{balance-voice: right}'),
      contains('`balance` ou `fill`'),
    );
  });
}
