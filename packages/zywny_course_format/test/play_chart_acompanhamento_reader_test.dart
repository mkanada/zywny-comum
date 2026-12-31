// JZ25 — as chaves do acompanhamento no `play-chart`: `shift`,
// `shift-every`, `top-voice`, `approach`, `walking-report` e `beats`. O caso
// certo, o padrão de antes e os erros (valor, tipo e combinação).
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

Future<CourseReadResult> _read(String extra, {String pattern = 'charleston'}) {
  final body =
      '''
```zywny-exercise
id: a
type: play-chart
title: A
chart: "| C | F | G | C |"
pattern: $pattern
bpm: 80
$extra```
''';
  return readCourse(
    MemoryCourseFiles({
      'course.md': _course,
      'lessons/01-um.md': _lesson(body),
    }),
  );
}

String _messages(CourseReadResult result) =>
    [for (final issue in result.issues) issue.toString()].join('\n');

PlayChartSpec _spec(CourseReadResult result) =>
    result.course!.lessons.single.exercises.single as PlayChartSpec;

void main() {
  _lendo();
  _erros();
}

void _lendo() {
  group('lê as chaves do acompanhamento', () {
    test('sem as chaves, o padrão é o de antes', () async {
      final result = await _read('');
      expect(_messages(result), isEmpty);
      final spec = _spec(result);
      expect(spec.shift, isNull);
      expect(spec.shiftEvery, kChartShiftEvery);
      expect(spec.topVoice, isNull);
      expect(spec.approachStep, isFalse);
      expect(spec.walkingReport, isFalse);
      expect(spec.beats, isNull);
    });

    test('shift fixo, em ciclo e sorteado, com shift-every', () async {
      final fixed = _spec(await _read('shift: 7\n'));
      expect(fixed.shift, const ChartShift.fixed(7));
      expect(fixed.shiftEvery, 4);

      final cycle = _spec(await _read('shift: cycle\nshift-every: 2\n'));
      expect(cycle.shift, const ChartShift.cycle());
      expect(cycle.shiftEvery, 2);

      final random = _spec(await _read('shift: random\nshift-every: 8\n'));
      expect(random.shift, const ChartShift.random());
      expect(random.shiftEvery, 8);
    });

    test('top-voice: step ou a linha escrita em graus', () async {
      final step = _spec(await _read('top-voice: step\n'));
      expect(step.topVoice, const ChartTopVoice.step());

      final line = _spec(await _read('top-voice: [3, 2, 1]\n'));
      expect(line.topVoice, const ChartTopVoice.line(['3', '2', '1']));

      final degrees = _spec(await _read('top-voice: [b7, 3, 13]\n'));
      expect(degrees.topVoice, const ChartTopVoice.line(['b7', '3', '13']));
    });

    test('approach, walking-report e beats no walking-bass', () async {
      final result = await _read(
        'approach: step\nwalking-report: true\nbeats: [3, 4]\n',
        pattern: 'walking-bass',
      );
      expect(_messages(result), isEmpty);
      final spec = _spec(result);
      expect(spec.approachStep, isTrue);
      expect(spec.walkingReport, isTrue);
      expect(spec.beats, [3, 4]);
    });

    test('beats com um tempo só', () async {
      final result = await _read('beats: [4]\n', pattern: 'walking-bass');
      expect(_messages(result), isEmpty);
      expect(_spec(result).beats, [4]);
    });
  });
}

void _erros() {
  group('os erros do leitor', () {
    test('shift fora de 0 a 7 e palavra desconhecida', () async {
      expect((await _read('shift: 8\n')).issues, isNotEmpty);
      expect(_messages(await _read('shift: 8\n')), contains('de 0 a 7'));
      final bad = _messages(await _read('shift: fast\n'));
      expect(bad, contains('`shift` aceita um número de 0 a 7'));
      expect(bad, contains('`cycle` ou `random`'));
    });

    test('shift-every sem cycle/random, e fora da faixa', () async {
      final noShift = _messages(await _read('shift-every: 4\n'));
      expect(noShift, contains('`shift-every` só vale com `shift: cycle`'));
      expect(noShift, contains('shift: random'));
      final fixed = _messages(await _read('shift: 3\nshift-every: 4\n'));
      expect(fixed, contains('`shift-every` só vale com `shift: cycle`'));
      final zero = _messages(await _read('shift: cycle\nshift-every: 0\n'));
      expect(zero, contains('`shift-every` precisa estar entre 1 e 32'));
    });

    test('top-voice com valor, grau e lista vazios', () async {
      expect(
        _messages(await _read('top-voice: fast\n')),
        contains('`top-voice` aceita `step`'),
      );
      expect(
        _messages(await _read('top-voice: [3, x]\n')),
        contains('grau que não existe em `top-voice`'),
      );
      expect(
        _messages(await _read('top-voice: []\n')),
        contains('`top-voice` precisa de pelo menos 1 item'),
      );
    });

    test('top-voice num molde que não toca o acorde', () async {
      final messages = _messages(
        await _read('top-voice: step\n', pattern: 'walking-bass'),
      );
      expect(messages, contains('`top-voice` pede um molde que toca o acorde'));
    });

    test('approach com valor errado, e sem um molde de walking', () async {
      expect(
        _messages(await _read('approach: leap\n', pattern: 'walking-bass')),
        contains('`approach` aceita step'),
      );
      expect(
        _messages(await _read('approach: step\n')),
        contains('`approach: step` pede um molde com `A`'),
      );
    });

    test('walking-report com tipo errado e sem walking', () async {
      expect(
        _messages(await _read('walking-report: 1\n', pattern: 'walking-bass')),
        contains('`walking-report` precisa ser `true` ou `false`'),
      );
      expect(
        _messages(await _read('walking-report: true\n')),
        contains('`walking-report: true` pede um molde de walking'),
      );
    });

    test(
      'beats com tipo errado, fora do compasso, repetido e sem walking',
      () async {
        final notList = _messages(
          await _read('beats: 4\n', pattern: 'walking-bass'),
        );
        expect(notList, contains('`beats` precisa ser uma lista'));
        final out = _messages(
          await _read('beats: [5]\n', pattern: 'walking-bass'),
        );
        expect(out, contains('`beats: 5` sai do compasso 4/4'));
        final repeated = _messages(
          await _read('beats: [4, 4]\n', pattern: 'walking-bass'),
        );
        expect(repeated, contains('`beats` repete `4`'));
        final noWalking = _messages(await _read('beats: [4]\n'));
        expect(noWalking, contains('`beats` pede um molde de walking'));
      },
    );
  });
}
