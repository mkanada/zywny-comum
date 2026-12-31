// JZ23 — `source: {score}` no `echo` e `chart: {score}` nos exercícios com
// grade: a leitura, os erros, e o que a grade lida da partitura não deixa fazer.
import 'dart:convert';

import 'package:test/test.dart';

import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_course_format/course_reader.dart';
import 'package:zywny_course_format/mark_parser.dart';
import 'package:zywny_music/chord_chart.dart';
import 'package:zywny_music/chord_degree.dart';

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
    'lessons/01-um.md': '---\nid: um\ntitle: Um\n---\n\n$body',
    'media/p.musicxml': utf8.decode(utf8.encode('<score-partwise/>')),
  }),
);

String _messages(CourseReadResult result) =>
    [for (final issue in result.issues) issue.toString()].join('\n');

Future<String> _problem(String body) async => _messages(await _read(body));

String _ex(String type, String keys) =>
    '```zywny-exercise\nid: x\ntype: $type\ntitle: X\n$keys\n```\n';

String _echo(String keys) => _ex('echo', keys);

ExerciseSpec _spec(CourseReadResult result) =>
    result.course!.lessons.single.exercises.single;

void main() {
  test('source com score e every, ou bars', () async {
    var result = await _read(
      _echo('source: {score: media/p.musicxml, every: 2}\ntranspose: cycle-5'),
    );
    expect(_messages(result), isEmpty);
    var spec = _spec(result) as EchoSpec;
    var source = spec.source as EchoScoreSource;
    expect(source.every, 2);
    expect(source.bars, isNull);
    expect(spec.countFromScore, isTrue);
    expect(spec.range.from.midi, 60);

    result = await _read(
      _echo(
        'source: {score: media/p.musicxml, bars: 1-4, range: G3-G5}\n'
        'count: 12',
      ),
    );
    expect(_messages(result), isEmpty);
    spec = _spec(result) as EchoSpec;
    source = spec.source as EchoScoreSource;
    expect((source.bars!.from, source.bars!.to), (1, 4));
    expect(spec.countFromScore, isFalse);
    expect(spec.count, 12);
  });

  test('measures de 1 a 4 nas frases sorteadas; o padrão é 1', () async {
    var result = await _read(
      _echo('source: {scale: major, key: C}\nmeasures: 4'),
    );
    expect(_messages(result), isEmpty);
    expect((_spec(result) as EchoSpec).measures, 4);
    result = await _read(_echo('source: {scale: major, key: C}'));
    final spec = _spec(result) as EchoSpec;
    expect(spec.measures, 1);
    expect(spec.countFromScore, isFalse);
    expect(spec.chartScore, isNull);
    expect(spec.count, 8);
    expect(
      await _problem(_echo('source: {scale: major, key: C}\nmeasures: 5')),
      contains('measures'),
    );
  });

  test('os erros do source com score', () async {
    const file = 'media/p.musicxml';
    final cases = {
      'source: {score: $file}': 'pede um de `bars`',
      'source: {score: $file, bars: 1-2, every: 2}': 'pede um de `bars`',
      'source: {score: $file, bars: 1-5}': 'mais de quatro compassos',
      'source: {score: $file, every: 5}': 'every',
      'source: {score: $file, every: 2, key: C}': 'não vale com `score`',
      'source: {score: $file, every: 2}\nnotes: 3': '`notes` não vale',
      'source: {score: $file, every: 2}\nmeasures: 2': '`measures` não vale',
      'source: {score: $file, every: 2}\nchart: "| C |"': '`chart` não vale',
      'source: {scale: major, every: 2}': '`every` só vale com `score`',
      'source: {score: $file, licks: blues-basic}': 'quatro formas',
      'source: {score: media/nao.musicxml, every: 2}': 'nao.musicxml',
    };
    for (final MapEntry(key: keys, value: message) in cases.entries) {
      expect(await _problem(_echo(keys)), contains(message), reason: keys);
    }
  });

  test('chart com score em todo tipo que aceita grade', () async {
    const chart = 'chart: {score: media/p.musicxml}';
    final types = {
      'play-chart': 'pattern: oom-pah\n$chart',
      'target-notes': chart,
      'improvise': 'mode: scale\n$chart',
      'follow-form': 'mode: where\n$chart',
      'echo': 'source: {chord-tones: true}\n$chart',
    };
    for (final MapEntry(key: type, value: keys) in types.entries) {
      final result = await _read(_ex(type, keys));
      expect(_messages(result), isEmpty, reason: type);
      final score = switch (_spec(result)) {
        final PlayChartSpec s => s.chartScore,
        final TargetNotesSpec s => s.chartScore,
        final ImproviseSpec s => s.chartScore,
        final FollowFormSpec s => s.chartScore,
        final EchoSpec s => s.chartScore,
        _ => null,
      };
      expect(score, 'media/p.musicxml', reason: type);
    }
  });

  test('os erros do chart com score', () async {
    const file = 'media/p.musicxml';
    final cases = {
      'chart: {score: $file, key: C}': '`key` não vale com `chart: {score}`',
      'chart: {score: $file, bars: 4}': '`bars` não vale',
      'chart: {score: $file, progression: I-IV-V-I}': '`progression` não vale',
      'key: C\nchart: {score: $file}': '`key` não vale',
      'chart: {key: C}': 'pede `progression`',
      'chart: {score: media/nao.musicxml}': 'nao.musicxml',
    };
    for (final type in ['play-chart', 'follow-form', 'echo']) {
      final before = switch (type) {
        'play-chart' => 'pattern: oom-pah',
        'follow-form' => 'mode: where',
        _ => 'source: {chord-tones: true}',
      };
      for (final MapEntry(key: keys, value: message) in cases.entries) {
        // O `echo` não tem `key:` fora do `chart`.
        if (type == 'echo' && keys.startsWith('key:')) continue;
        expect(
          await _problem(_ex(type, '$before\n$keys')),
          contains(message),
          reason: '$type: $keys',
        );
      }
    }
  });

  test('o que a grade lida não deixa fazer', () async {
    final grade = ChordChart.parse('| Cm | Cm |', key: KeySpec.parse('Cm')!)!;
    Future<ExerciseSpec> follow(String keys) async {
      final result = await _read(
        _ex('follow-form', 'chart: {score: media/p.musicxml}\n$keys'),
      );
      expect(_messages(result), isEmpty, reason: keys);
      return _spec(result);
    }

    expect(
      scoreGradeProblem(
        await follow(
          'mode: intro-outro\nintro: turnaround-4\npattern: oom-pah',
        ),
        grade,
      ),
      contains('tom maior'),
    );
    expect(
      scoreGradeProblem(
        await follow('mode: enter\nenter: {section: B, pattern: oom-pah}'),
        grade,
      ),
      contains('seção `B`'),
    );
    expect(scoreGradeProblem(await follow('mode: where'), grade), isNull);
  });
}
