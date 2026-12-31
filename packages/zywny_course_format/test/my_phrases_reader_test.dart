// JZ24 — `echo` com `source: {mine: true}` e `record-over:`, e o `pass.uses`
// no `improvise` e no `play-chart`: o caso certo e os erros.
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

ExerciseSpec _spec(CourseReadResult result) =>
    result.course!.lessons.single.exercises.single;

String _echo(String extra) =>
    '''
```zywny-exercise
id: x
type: echo
title: Minhas frases
source: {mine: true, key: C}
record-over: ii-V-I
$extra
```
''';

String _improvise(String extra) =>
    '''
```zywny-exercise
id: x
type: improvise
title: X
mode: free
$extra
```
''';

String _playChart(String extra) =>
    '''
```zywny-exercise
id: x
type: play-chart
title: X
chart: "| C | F | C | G |"
pattern: any
$extra
```
''';

void main() {
  test('lê source mine com record-over e o tom (padrão C)', () async {
    final result = await _read(_echo('transpose: cycle-4\ncount: 6'));
    expect(_messages(result), isEmpty);
    final spec = _spec(result) as EchoSpec;
    final source = spec.source as EchoMineSource;
    expect(source.key, 'C');
    expect(spec.recordOver, 'ii-V-I');
    expect(spec.transpose, EchoTranspose.cycle4);
    expect(spec.count, 6);
    expect(spec.range.from.midi, 60);
    expect(spec.range.to.midi, 96);
    expect(spec.countFromScore, isFalse);
  });

  test('a harmonia do record-over pode ser uma grade escrita', () async {
    final result = await _read(
      _echo('''record-over: "| C | F | G |"''')
          .replaceFirst('record-over: ii-V-I\n', ''),
    );
    expect(_messages(result), isEmpty);
    expect((_spec(result) as EchoSpec).recordOver, '| C | F | G |');
  });

  test('sem record-over: erro claro', () async {
    final result = await _read(
      _echo('').replaceFirst('record-over: ii-V-I\n', ''),
    );
    expect(_messages(result), contains('pede `record-over:`'));
  });

  test('record-over só vale com mine', () async {
    final result = await _read('''
```zywny-exercise
id: x
type: echo
title: X
source: {scale: major, key: C}
record-over: ii-V-I
```
''');
    expect(_messages(result), contains('só vale com `source: {mine: true}`'));
  });

  test('record-over inválido sugere a biblioteca', () async {
    final result = await _read(
      _echo('').replaceFirst('record-over: ii-V-I', 'record-over: ii-V-ix'),
    );
    expect(_messages(result), contains('não há a progressão `ii-V-ix`'));
    expect(_messages(result), contains('ii-V-I'));
  });

  test(
    'mine com chart, notes, figures, leaps, start ou measures: erros',
    () async {
      for (final line in [
        'chart: "| C |"',
        'notes: 3',
        'figures: [quarter]',
        'leaps: 2',
        'start: any',
        'measures: 2',
      ]) {
        final key = line.split(':').first;
        final result = await _read(_echo(line));
        expect(
          _messages(result),
          contains('`$key` não vale com `source: {mine: true}`'),
          reason: line,
        );
      }
    },
  );

  test('mine junto com outra fonte é erro', () async {
    final result = await _read('''
```zywny-exercise
id: x
type: echo
title: X
source: {mine: true, key: C, scale: major}
record-over: ii-V-I
```
''');
    expect(_messages(result), contains('pede uma das cinco formas'));
  });

  test('mine: false não é fonte', () async {
    final result = await _read('''
```zywny-exercise
id: x
type: echo
title: X
source: {mine: false}
record-over: ii-V-I
```
''');
    expect(_messages(result), contains('pede uma das cinco formas'));
  });

  test('mine com key inválida é erro', () async {
    final result = await _read(
      _echo('').replaceFirst(
        'source: {mine: true, key: C}',
        'source: {mine: true, key: H}',
      ),
    );
    expect(_messages(result), contains('key'));
  });

  test('mine: texto no lugar de bool é erro de tipo', () async {
    final result = await _read(
      _echo('').replaceFirst(
        'source: {mine: true, key: C}',
        'source: {mine: sim, key: C}',
      ),
    );
    expect(_messages(result), contains('mine'));
  });

  test('pass.uses no improvise e no play-chart', () async {
    final improv = await _read(_improvise('pass: {uses: 2}'));
    expect(_messages(improv), isEmpty);
    expect((_spec(improv) as ImproviseSpec).pass.uses, 2);

    final chart = await _read(_playChart('pass: {uses: 2}'));
    expect(_messages(chart), isEmpty);
    expect((_spec(chart) as PlayChartSpec).pass.uses, 2);
  });

  test('pass.uses: erros de tipo, valor e tipo de exercício', () async {
    final echo = await _read(_echo('pass: {uses: 2}'));
    expect(_messages(echo), contains('não vale em `echo`'));

    final zero = await _read(_improvise('pass: {uses: 0}'));
    expect(_messages(zero), contains('uses'));

    final text = await _read(_improvise('pass: {uses: duas}'));
    expect(_messages(text), contains('uses'));
  });
}
