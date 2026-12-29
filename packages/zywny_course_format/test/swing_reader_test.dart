// JZ01 — `swing:` e `pass.swing:` na leitura: o número, a faixa, `auto` e o
// valor inválido, em cada tipo de exercício que os aceita.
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

String _messages(CourseReadResult result) => result.issues.join('\n');

/// Um exercício de cada tipo que tem `swing:`, sem a chave.
const _exercises = {
  'play-chart': '''
id: a
type: play-chart
title: A
chart: "| C |"
pattern: boogie
''',
  'echo': '''
id: a
type: echo
title: A
source: {scale: major, key: C}
''',
  'target-notes': '''
id: a
type: target-notes
title: A
chart: "| C |"
''',
  'follow-form': '''
id: a
type: follow-form
title: A
mode: where
chart: "| C | F | G | C | C | F | G | C |"
''',
  'play-lead-sheet': '''
id: a
type: play-lead-sheet
title: A
file: media/m.musicxml
''',
};

SwingValue? _swingOf(ExerciseSpec spec) => switch (spec) {
  PlayChartSpec(:final swingValue) => swingValue,
  EchoSpec(:final swingValue) => swingValue,
  TargetNotesSpec(:final swingValue) => swingValue,
  FollowFormSpec(:final swingValue) => swingValue,
  PlayLeadSheetSpec(:final swingValue) => swingValue,
  _ => throw StateError('sem swing'),
};

Future<ExerciseSpec> _spec(String exercise) async {
  final result = await _read(exercise);
  expect(_messages(result), isEmpty);
  return result.course!.lessons.single.exercises.single;
}

void main() {
  for (final MapEntry(key: type, value: base) in _exercises.entries) {
    group(type, () {
      test('sem `swing` é o de sempre', () async {
        final swing = _swingOf(await _spec(base));
        expect(swing, type == 'echo' ? const SwingValue.fixed(50) : isNull);
      });

      test('número', () async {
        final swing = _swingOf(await _spec('${base}swing: 62\n'));
        expect(swing, const SwingValue.fixed(62));
        expect(swing!.at(200), 62);
      });

      test('auto', () async {
        final swing = _swingOf(await _spec('${base}swing: auto\n'));
        expect(swing, const SwingValue.auto());
        expect((swing!.at(60), swing.at(200)), (67, 58));
      });

      for (final bad in ['49', '76', 'automatico', '"60-70"', 'true']) {
        test('inválido: $bad', () async {
          final result = await _read('${base}swing: $bad\n');
          expect(result.course, isNull);
          expect(
            _messages(result),
            contains('`swing` precisa ser um número de 50 a 75, ou `auto`'),
          );
        });
      }
    });
  }

  test('`swing: auto` pede colcheias no molde, como o número', () async {
    final result = await _read(
      'id: a\ntype: play-chart\ntitle: A\nchart: "| C |"\n'
      'pattern: oom-pah\nswing: auto\n',
    );
    expect(_messages(result), contains('`swing` pede colcheias no molde'));
  });

  group('pass.swing', () {
    final base = _exercises['play-chart']!;

    test('auto cobra a faixa do andamento', () async {
      final pass = (await _spec('${base}pass: {swing: auto}\n')).pass;
      expect(pass.swing, isNull);
      expect(pass.asksSwing, isTrue);
      expect(pass.swingRangeAt(60), (61, 73));
      expect(pass.swingRangeAt(200), (54, 64));
    });

    test('a faixa escrita vale em qualquer andamento', () async {
      final pass = (await _spec('${base}pass: {swing: "60-70"}\n')).pass;
      expect((pass.swingAuto, pass.swingRangeAt(200)), (false, (60, 70)));
    });

    test('sem a chave não pede nada', () async {
      final pass = (await _spec(base)).pass;
      expect((pass.asksSwing, pass.swingRangeAt(60)), (false, null));
    });

    for (final bad in ['65', 'automatico', '"70-60"', 'true']) {
      test('inválido: $bad', () async {
        final result = await _read('${base}pass: {swing: $bad}\n');
        expect(result.course, isNull);
        expect(_messages(result), contains('ou `auto`'));
      });
    }
  });

  group('play-score (JZ04)', _playScore);
}

void _playScore() {
  const base = '''
id: a
type: play-score
title: A
abc: "cdef gabc"
mode: realtime
''';

  test('sem `swing` é nulo; número e `auto`', () async {
    SwingValue? swingOf(ExerciseSpec spec) =>
        (spec as PlayScoreSpec).swingValue;
    expect(swingOf(await _spec(base)), isNull);
    expect(
      swingOf(await _spec('${base}swing: 62\n')),
      const SwingValue.fixed(62),
    );
    expect(
      swingOf(await _spec('${base}swing: auto\n')),
      const SwingValue.auto(),
    );
  });

  test('fora de 50-75 ou tipo errado é erro', () async {
    for (final value in ['49', '76', 'muito', 'true']) {
      final result = await _read('${base}swing: $value\n');
      expect(_messages(result), contains('swing'), reason: value);
      expect(result.issues.where((i) => i.isError), isNotEmpty);
    }
  });

  test('no modo espera avisa que não tem efeito', () async {
    final result = await _read(
      '${base.replaceFirst('mode: realtime', 'mode: wait')}swing: auto\n',
    );
    expect(result.issues.where((i) => i.isError), isEmpty);
    expect(_messages(result), contains('não tem efeito no modo espera'));
  });

  test('ABC em compasso composto é erro', () async {
    for (final abc in [
      r'X:1\nL:1/8\nM:6/8\nK:C\ncde fga',
      r'[M:12/8]cde fga',
    ]) {
      final result = await _read(
        '${base.replaceFirst('"cdef gabc"', '"$abc"')}swing: auto\n',
      );
      expect(_messages(result), contains('compasso composto'), reason: abc);
    }
  });
}
