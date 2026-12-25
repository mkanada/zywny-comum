// EX23 — o `quiz` na leitura: as três formas de pergunta (`answer`, `order` e
// `key`), os padrões, e o que o leitor recusa.
import 'package:test/test.dart';
import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_course_format/course_reader.dart';

const _course =
    '---\nformat: 1\nid: t\ntitle: T\nauthor: a\nversion: "1"\n'
    'lessons: [um]\n---\n\nOi.\n';

Future<CourseReadResult> _read(String extra) => readCourse(
  MemoryCourseFiles({
    'course.md': _course,
    'lessons/01-um.md':
        '---\nid: um\ntitle: Um\n---\n\n'
        '```zywny-exercise\nid: q\ntype: quiz\ntitle: Q\n$extra\n```\n',
    'media/a.png': 'x',
    'media/a.musicxml': '<score-partwise/>',
  }),
);

/// As mensagens de erro de um `quiz` com as perguntas [items], uma por linha.
Future<String> _errors(List<String> items, {String extra = ''}) async {
  final result = await _read(
    'questions:\n${items.map((i) => '  - $i').join('\n')}\n$extra',
  );
  return result.issues.map((i) => i.message).join('\n');
}

void main() {
  test('as três formas de pergunta, com os padrões', () async {
    final result = await _read(
      'questions:\n'
      '  - {ask: A?, answer: sim, wrong: [não], why: Porque., image: media/a.png}\n'
      '  - {ask: B?, answer: 3, wrong: [1, 2], group: g}\n'
      '  - {order: [a, b, c]}\n'
      '  - {key: Em, file: media/a.musicxml}\n'
      'pass: {time-limit: 10}',
    );
    expect(result.issues, isEmpty);
    final spec = result.course!.lessons.single.exercises.single as QuizSpec;
    expect((spec.count, spec.choices, spec.pass.timeLimit), (4, 4, 10));
    final [first, second, third, fourth] = spec.questions;
    expect((first as QuizChoice).wrong, ['não']);
    expect((first.why, first.image), ('Porque.', 'media/a.png'));
    expect((second as QuizChoice).answer, '3', reason: 'número vira texto');
    expect(second.wrong, ['1', '2']);
    expect(second.group, 'g');
    expect((third as QuizOrder).order, ['a', 'b', 'c']);
    expect((fourth as QuizKey).key, 'Em');
    expect(fourth.score, isA<FileSource>());
  });

  _erros();
}

void _erros() {
  // A pergunta (ou as perguntas), e um pedaço da mensagem.
  const casos = <String, (List<String>, String)>{
    'sem resposta': (['{ask: A?}'], 'precisa de uma resposta'),
    'duas respostas': (
      ['{ask: A?, answer: x, order: [a, b, c]}'],
      'só uma resposta',
    ),
    'sem ask': (['{answer: x, wrong: [y]}'], 'precisa de `ask`'),
    'a certa entre as erradas': (
      ['{ask: A?, answer: x, wrong: [x, y]}'],
      'a resposta certa',
    ),
    'errada repetida': (['{ask: A?, answer: x, wrong: [y, y]}'], 'repete'),
    'wrong com order': (
      ['{order: [a, b, c], wrong: [d]}'],
      '`wrong` só vale com `answer`',
    ),
    'item repetido': (['{order: [a, b, a]}'], 'repete um item'),
    'itens demais': (['{order: [a, b, c, d, e, f, g, h, i]}'], 'até 8'),
    'tom sem partitura': (['{key: G}'], 'mostra uma partitura'),
    'tom com imagem': (
      ['{key: G, abc: "G|", image: media/a.png}'],
      'mostra uma partitura',
    ),
    'abc e file': (
      ['{key: G, abc: "G|", file: media/a.musicxml}'],
      'use só um',
    ),
    'chave desconhecida': (
      ['{ask: A?, answer: x, wrongs: [y]}'],
      'chave desconhecida',
    ),
    'arquivo que não existe': (
      ['{key: G, file: media/b.musicxml}'],
      'não existe na pasta',
    ),
  };
  for (final MapEntry(key: name, value: (items, message)) in casos.entries) {
    test('recusa: $name', () async {
      expect(await _errors(items), contains(message));
    });
  }

  test(
    'sem erradas possíveis no grupo é erro; o `count` cabe na lista',
    () async {
      expect(
        await _errors([
          '{ask: A?, answer: x, group: g}',
          '{ask: B?, answer: y, group: h}',
        ]),
        contains('wrong'),
      );
      expect(
        await _errors(['{order: [a, b, c]}'], extra: 'count: 2'),
        contains('passa das 1 perguntas'),
      );
    },
  );
}
