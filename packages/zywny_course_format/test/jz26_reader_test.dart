// JZ26 — as chaves novas: no `rhythm`, `cells`, `count`, `show: name` e
// `swing` (J15); no `play-chart`, `judge-hand`, `right-tasks`, `task-every` e
// `leap: silent` (J20 e J22). O caso certo, o padrão de antes e os erros.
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

String _lesson(String body) => '---\nid: um\ntitle: Um\n---\n\n$body';

Future<CourseReadResult> _read(String body) => readCourse(
  MemoryCourseFiles({'course.md': _course, 'lessons/01-um.md': _lesson(body)}),
);

String _messages(CourseReadResult result) =>
    [for (final issue in result.issues) issue.toString()].join('\n');

String _rhythm(String extra) =>
    '```zywny-exercise\nid: r\ntype: rhythm\ntitle: R\n$extra```\n';

String _chart(String extra, {String pattern = 'stride'}) =>
    '```zywny-exercise\nid: c\ntype: play-chart\ntitle: C\n'
    'chart: "| C | F |"\npattern: $pattern\nbpm: 80\n$extra```\n';

void main() {
  group('rhythm: cells, count, show e swing', () {
    test('sem as chaves novas o padrão é o de antes', () async {
      final result = await _read(
        _rhythm('groove: charleston\nbpm: 100\npass: {accuracy: 85}\n'),
      );
      expect(_messages(result), isEmpty);
      final spec = result.course!.lessons.single.exercises.single as RhythmSpec;
      expect(spec.cells, isNull);
      expect(spec.count, 1);
      expect(spec.showName, isFalse);
      expect(spec.swingValue, isNull);
    });

    test('cells, count, show: name e swing são lidos', () async {
      final result = await _read(
        _rhythm(
          'cells: c19\ncount: 8\nshow: name\nswing: auto\n'
          'bpm: 116\npass: {accuracy: 85, swing: auto}\n',
        ),
      );
      expect(_messages(result), isEmpty);
      final spec = result.course!.lessons.single.exercises.single as RhythmSpec;
      expect(spec.cells, 'c19');
      expect(spec.count, 8);
      expect(spec.showName, isTrue);
      expect(spec.swingAuto, isTrue);
      expect(spec.swing, isNull);
      expect(spec.swingValue!.at(60), 67);
    });

    test('uma célula só pelo nome, e o swing fixo', () async {
      final result = await _read(
        _rhythm(
          'cells: red-garland\nswing: 66\nbpm: 90\npass: {accuracy: 85}\n',
        ),
      );
      expect(_messages(result), isEmpty);
      final spec = result.course!.lessons.single.exercises.single as RhythmSpec;
      expect(spec.cells, 'red-garland');
      expect(spec.count, 1);
      expect(spec.swing, 66);
    });

    test(
      'erros: cells errado, com groove, count sem cells, show sem cells',
      () async {
        final badCells = _messages(
          await _read(_rhythm('cells: c99\nbpm: 80\n')),
        );
        expect(badCells, contains('`cells` aceita'));
        final withGroove = _messages(
          await _read(
            _rhythm(
              'cells: c6e\ngroove: charleston\nbpm: 80\npass: {accuracy: 80}\n',
            ),
          ),
        );
        expect(withGroove, contains('`cells` não vale com `groove`'));
        final count = _messages(
          await _read(
            _rhythm(
              'groove: charleston\ncount: 8\nbpm: 80\npass: {accuracy: 80}\n',
            ),
          ),
        );
        expect(count, contains('`count` só vale com `cells`'));
        final show = _messages(
          await _read(
            _rhythm(
              'groove: charleston\nshow: name\nbpm: 80\npass: {accuracy: 80}\n',
            ),
          ),
        );
        expect(show, contains('`show: name` pede `cells`'));
        final badShow = _messages(
          await _read(_rhythm('cells: c6e\nshow: score\nbpm: 80\n')),
        );
        expect(badShow, contains('`show` aceita name'));
      },
    );

    test(
      'erros: count fora da faixa, measures com cells, time de outra fórmula',
      () async {
        final out = _messages(
          await _read(_rhythm('cells: c6e\ncount: 41\nbpm: 80\n')),
        );
        expect(out, contains('`count` precisa estar entre 1 e 40'));
        final measures = _messages(
          await _read(
            _rhythm('cells: c6e\nmeasures: 4\nbpm: 80\npass: {accuracy: 80}\n'),
          ),
        );
        expect(measures, contains('`measures` não vale com `cells`'));
        final time = _messages(
          await _read(
            _rhythm('cells: c6e\ntime: 3/4\nbpm: 80\npass: {accuracy: 80}\n'),
          ),
        );
        expect(time, contains('as células são de 4/4'));
        final hands = _messages(
          await _read(
            _rhythm('cells: c6e\nhands: two\nbpm: 80\npass: {accuracy: 80}\n'),
          ),
        );
        expect(hands, contains('`cells` toca só a mão direita'));
      },
    );

    test('o swing errado e fora da faixa', () async {
      final bad = _messages(
        await _read(_rhythm('cells: c6e\nswing: fast\nbpm: 80\n')),
      );
      expect(bad, contains('swing'));
      final out = _messages(
        await _read(_rhythm('cells: c6e\nswing: 80\nbpm: 80\n')),
      );
      expect(out, contains('swing'));
    });
  });

  group('play-chart: judge-hand, right-tasks, task-every e leap', () {
    test('sem as chaves novas o padrão é o de antes', () async {
      final result = await _read(_chart('pass: {accuracy: 80}\n'));
      expect(_messages(result), isEmpty);
      final spec =
          result.course!.lessons.single.exercises.single as PlayChartSpec;
      expect(spec.judgeHand, isNull);
      expect(spec.rightTasks, isNull);
      expect(spec.taskEvery, kChartTaskEvery);
      expect(spec.leap, isNull);
    });

    test('judge-hand: left e as tarefas da direita', () async {
      final result = await _read(
        _chart(
          'choruses: 2\njudge-hand: left\n'
          'right-tasks: [none, long, offbeat, melody, free]\n'
          'task-every: 4\npass: {accuracy: 80}\n',
          pattern: 'c5a-bass-chord',
        ),
      );
      expect(_messages(result), isEmpty);
      final spec =
          result.course!.lessons.single.exercises.single as PlayChartSpec;
      expect(spec.judgeHand, ChartJudgeHand.left);
      expect(spec.rightTasks, [
        RightTask.none,
        RightTask.long,
        RightTask.offbeat,
        RightTask.melody,
        RightTask.free,
      ]);
      expect(spec.taskEvery, 4);
    });

    test('leap: silent com stride', () async {
      final result = await _read(
        _chart('leap: silent\npass: {accuracy: 80}\n'),
      );
      expect(_messages(result), isEmpty);
      final spec =
          result.course!.lessons.single.exercises.single as PlayChartSpec;
      expect(spec.leap, ChartLeap.silent);
    });

    test(
      'erros: judge-hand e leap com valor errado, leap sem stride',
      () async {
        final judge = _messages(
          await _read(_chart('judge-hand: right\npass: {accuracy: 80}\n')),
        );
        expect(judge, contains('`judge-hand` aceita left'));
        final leap = _messages(
          await _read(
            _chart('leap: loud\npass: {accuracy: 80}\n', pattern: 'stride'),
          ),
        );
        expect(leap, contains('`leap` aceita silent'));
        final noStride = _messages(
          await _read(
            _chart(
              'leap: silent\npass: {accuracy: 80}\n',
              pattern: 'charleston',
            ),
          ),
        );
        expect(noStride, contains('`leap: silent` pede o molde `stride`'));
      },
    );

    test(
      'erros: right-tasks com tipo, valor e task-every sem tarefas',
      () async {
        final type = _messages(
          await _read(_chart('right-tasks: 4\npass: {accuracy: 80}\n')),
        );
        expect(type, contains('`right-tasks` precisa ser uma lista'));
        final value = _messages(
          await _read(
            _chart('right-tasks: [none, fast]\npass: {accuracy: 80}\n'),
          ),
        );
        expect(value, contains('`fast` não é uma tarefa da direita'));
        expect(value, contains('use none, long, offbeat, melody, free'));
        final empty = _messages(
          await _read(_chart('right-tasks: []\npass: {accuracy: 80}\n')),
        );
        expect(empty, contains('`right-tasks` precisa de pelo menos 1 item'));
        final every = _messages(
          await _read(_chart('task-every: 4\npass: {accuracy: 80}\n')),
        );
        expect(every, contains('`task-every` só vale com `right-tasks`'));
        final zero = _messages(
          await _read(
            _chart(
              'right-tasks: [none]\ntask-every: 0\npass: {accuracy: 80}\n',
            ),
          ),
        );
        expect(zero, contains('`task-every` precisa estar entre 1 e 32'));
      },
    );
  });
}
