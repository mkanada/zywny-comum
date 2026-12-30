// JZ14: `criterion:` no exercício, em qualquer tipo.

import 'package:test/test.dart';
import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_course_format/course_reader.dart';
import 'package:zywny_course_format/vocabulary.dart';

Future<CourseReadResult> _read(List<String> exercises) => readCourse(
  MemoryCourseFiles({
    'course.md':
        '---\nformat: 1\nid: t\ntitle: T\nauthor: a\nversion: "1"\n'
        'lessons: [a]\n'
        // JZ15: critério citado sem texto é aviso.
        'criteria:\n  "10.2": a\n  "10.10": b\n---\n\nOi.\n',
    'lessons/01-a.md':
        '---\nid: a\ntitle: A\n---\n\n'
        '${[for (final e in exercises) '```zywny-exercise\n$e\n```\n'].join('\n')}',
  }),
);

String _notes(String id, [String extra = '']) =>
    'id: $id\ntype: play-notes\ntitle: T\nclef: treble\n'
    'notes: {random: C4-G4, count: 12}\n$extra';

List<ExerciseMark> _marks(CourseReadResult read) =>
    read.course!.lessons.single.blocks.whereType<ExerciseMark>().toList();

void main() {
  test('todo tipo aceita a chave', () {
    for (final type in ExerciseType.values) {
      expect(exerciseKeys(type).keys, contains('criterion'), reason: type.wire);
    }
  });

  test('vários exercícios citam o mesmo critério; sem a chave, nulo', () async {
    final read = await _read([
      _notes('x', 'criterion: "10.2"'),
      _notes('y', 'criterion: "10.2"'),
      'id: z\ntype: choice\ntitle: T\nquestion: Q?\noptions: [a, b]\n'
          'answer: a\ncriterion: "10.10"',
      _notes('w'),
    ]);
    expect(read.issues, isEmpty, reason: read.issues.join('\n'));
    expect(
      [for (final m in _marks(read)) m.criterion],
      ['10.2', '10.2', '10.10', null],
    );
  });

  for (final wrong in [
    '10.2',
    '10.10',
    '10',
    '"10"',
    '"10.0"',
    '"0.1"',
    '"a.1"',
    '"10.2.1"',
    '""',
    '[10, 2]',
    'true',
  ]) {
    test('criterion: $wrong é erro', () async {
      final read = await _read([_notes('x', 'criterion: $wrong')]);
      expect(read.course, isNull);
      expect(
        read.issues.join('\n'),
        contains('`criterion` é `capítulo.número` entre aspas'),
      );
    });
  }
}
