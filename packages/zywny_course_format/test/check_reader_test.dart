// JZ15: a marca `zywny-check` e o mapa `criteria:` do `course.md`.

import 'package:test/test.dart';
import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_course_format/course_reader.dart';

const _criteria = 'criteria:\n  "10.2": ii–V–I nos 12 tons\n';

const _exercise =
    '```zywny-exercise\nid: x\ntype: play-notes\ntitle: T\nclef: treble\n'
    'notes: {random: C4-G4, count: 12}\n```\n';

Future<CourseReadResult> _read(
  List<String> marks, {
  String criteria = _criteria,
}) => readCourse(
  MemoryCourseFiles({
    'course.md':
        '---\nformat: 1\nid: t\ntitle: T\nauthor: a\nversion: "1"\n'
        'lessons: [a]\n$criteria---\n\nOi.\n',
    'lessons/01-a.md':
        '---\nid: a\ntitle: A\n---\n\n$_exercise\n${marks.join('\n')}',
  }),
);

String _check(String body) => '```zywny-check\n$body\n```\n';

const _full = 'id: c\nquestion: Soou bem?\ncriterion: "10.2"';

String _errors(CourseReadResult read) =>
    read.issues.where((i) => i.isError).join('\n');

void main() {
  test('lê a marca e o mapa', () async {
    final read = await _read([
      _check('$_full\nrecording: x'),
      _check('id: d\nquestion: E agora?\ncriterion: "10.2"'),
    ]);
    expect(read.issues, isEmpty, reason: read.issues.join('\n'));
    final course = read.course!;
    expect(course.criteria, {'10.2': 'ii–V–I nos 12 tons'});
    final checks = course.lessons.single.blocks.whereType<CheckMark>().toList();
    expect(
      [for (final c in checks) (c.id, c.question, c.criterion, c.recording)],
      [('c', 'Soou bem?', '10.2', 'x'), ('d', 'E agora?', '10.2', null)],
    );
    expect(course.lessons.single.exercises, hasLength(1));
  });

  test('sem `criteria`, o mapa é vazio', () async {
    final read = await _read([], criteria: '');
    expect(read.issues, isEmpty);
    expect(read.course!.criteria, isEmpty);
  });

  for (final (name, body, message) in [
    ('sem id', 'question: Q\ncriterion: "10.2"', 'falta a chave obrigatória'),
    ('sem pergunta', 'id: c\ncriterion: "10.2"', 'falta a chave obrigatória'),
    ('sem critério', 'id: c\nquestion: Q', 'falta a chave obrigatória'),
    ('critério sem aspas', 'id: c\nquestion: Q\ncriterion: 10.2', 'aspas'),
    (
      'pergunta não é texto',
      'id: c\nquestion: [a]\ncriterion: "10.2"',
      'texto',
    ),
    ('chave desconhecida', '$_full\nrecord: x', 'recording'),
    ('exercício que não existe', '$_full\nrecording: y', 'não existe no curso'),
    ('id de um exercício', 'id: x\nquestion: Q\ncriterion: "10.2"', 'repetido'),
  ]) {
    test('zywny-check com erro: $name', () async {
      final read = await _read([_check(body)]);
      expect(read.course, isNull);
      expect(_errors(read), contains(message));
    });
  }

  for (final (name, criteria, message) in [
    ('não é mapa', 'criteria: [a]\n', 'precisa ser um mapa'),
    ('mapa vazio', 'criteria: {}\n', 'precisa ser um mapa'),
    ('chave sem aspas', 'criteria:\n  10.2: a\n', 'sem aspas'),
    ('chave torta', 'criteria:\n  "dez": a\n', 'capítulo.número'),
    ('valor vazio', 'criteria:\n  "10.2": ""\n', 'texto não vazio'),
    ('valor não é texto', 'criteria:\n  "10.2": [a]\n', 'texto não vazio'),
  ]) {
    test('criteria com erro: $name', () async {
      final read = await _read([], criteria: criteria);
      expect(read.course, isNull);
      expect(_errors(read), contains(message));
    });
  }

  test('critério citado e não descrito é aviso, um por critério', () async {
    final read = await _read([
      _check('id: c\nquestion: Q\ncriterion: "3.1"'),
      _check('id: d\nquestion: Q\ncriterion: "3.1"'),
    ], criteria: '');
    expect(read.course, isNotNull);
    expect(read.issues, hasLength(1));
    expect(read.issues.single.isError, isFalse);
    expect(read.issues.single.message, contains('`3.1`'));
  });
}
