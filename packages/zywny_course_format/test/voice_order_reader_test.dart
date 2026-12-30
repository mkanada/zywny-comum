// JZ05 — a chave `voice-order` do `play-chord`, do `play-chart` e do
// `target-notes`: o padrão, o desligado e os erros.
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

/// Um exercício de [type] só, com as chaves [keys] além do mínimo.
Future<CourseReadResult> _read(
  String type,
  String keys, {
  String chords = '[Dm7]',
}) {
  final base = switch (type) {
    'play-chord' => 'chords: $chords',
    'play-chart' => 'chart: "| Dm7 |"\npattern: block',
    _ => 'chart: "| Dm7 |"\nkey: C',
  };
  return readCourse(
    MemoryCourseFiles({
      'course.md': _course,
      'lessons/01-um.md':
          '---\nid: um\ntitle: Um\n---\n\n```zywny-exercise\nid: x\n'
          'type: $type\ntitle: X\n$base\n$keys\npass: {accuracy: 80}\n```\n',
    }),
  );
}

bool _orderOf(ExerciseSpec spec) => switch (spec) {
  PlayChordSpec(:final voiceOrder) => voiceOrder,
  PlayChartSpec(:final voiceOrder) => voiceOrder,
  TargetNotesSpec(:final voiceOrder) => voiceOrder,
  _ => throw StateError('tipo sem voice-order'),
};

String _issues(CourseReadResult result) => result.issues.join('\n');

void main() {
  const molde = {
    'play-chord': 'voicing',
    'play-chart': 'voicing',
    'target-notes': 'left',
  };
  for (final MapEntry(key: type, value: key) in molde.entries) {
    group(type, () {
      test('liga por padrão e desliga com `voice-order: false`', () async {
        for (final (keys, expected) in [
          ('$key: rootless-a', true),
          ('$key: rootless-a\nvoice-order: true', true),
          ('$key: rootless-a\nvoice-order: false', false),
        ]) {
          final result = await _read(type, keys);
          expect(_issues(result), isEmpty, reason: keys);
          final spec = result.course!.lessons.single.exercises.single;
          expect(_orderOf(spec), expected, reason: keys);
        }
      });

      test('sem molde é erro', () async {
        final result = await _read(type, 'voice-order: true');
        expect(_issues(result), contains('`voice-order` só vale com um molde'));
        expect(result.issues.where((i) => i.isError), isNotEmpty);
      });

      test('valor que não é sim ou não é erro', () async {
        for (final value in ['talvez', '2', '[true]']) {
          final result = await _read(
            type,
            '$key: rootless-a\nvoice-order: $value',
          );
          expect(
            result.issues.where((i) => i.isError),
            isNotEmpty,
            reason: value,
          );
          expect(_issues(result), contains('voice-order'), reason: value);
        }
      });

      test('num molde sem ordem, avisa que não muda nada', () async {
        final result = await _read(type, '$key: 7-3\nvoice-order: true');
        expect(result.issues.where((i) => i.isError), isEmpty);
        expect(_issues(result), contains('não tem ordem de vozes'));
      });
    });
  }

  group('o molde tem de caber na faixa (`play-chord`)', () {
    Future<CourseReadResult> read(String chords, String keys) =>
        _read('play-chord', '$keys\nvoicing: rootless-a', chords: chords);

    test('cabe: faixa de duas oitavas, ou a ordem desligada', () async {
      for (final keys in [
        'range: C3-C5',
        'hand: left\nrange: C2-C5',
        'hand: left\nrange: C3-C5\nvoice-order: false',
      ]) {
        final result = await read('{qualities: [m7], count: 4}', keys);
        expect(_issues(result), isEmpty, reason: keys);
      }
      // Só as fundamentais que o sorteio pode tirar.
      final result = await read(
        '{qualities: [m7], roots: [A], count: 4}',
        'hand: left\nrange: C3-C5',
      );
      expect(_issues(result), isEmpty);
    });

    test('estreita com a ordem cobrada: erro com as duas saídas', () async {
      for (final chords in [
        '{qualities: [m7], count: 4}',
        '{degrees: [ii7], count: 12, sequence: cycle-5}',
        '[Dm7, Ebm7, Bbm7]',
      ]) {
        final result = await read(chords, 'hand: left\nrange: C3-C5');
        final text = _issues(result);
        expect(text, contains('não cabe'), reason: chords);
        expect(text, contains('entre C3 e B3 (com `hand: left`)'));
        expect(text, contains('largue a faixa (`range`)'));
        expect(text, contains('use `voice-order: false`'));
        expect(result.issues.where((i) => i.isError), isNotEmpty);
      }
    });

    test('nem sem a ordem: o erro não sugere desligá-la', () async {
      final result = await read('[Dm7]', 'range: C3-E3');
      expect(_issues(result), contains('largue a faixa'));
      expect(_issues(result), isNot(contains('voice-order: false')));
    });

    test('a faixa toda do outro lado do `split`', () async {
      final result = await read('[Dm7]', 'hand: left\nrange: C5-C6');
      expect(_issues(result), contains('do outro lado do `split`'));
    });
  });

  test('`left: root` não é molde', () async {
    final result = await _read(
      'target-notes',
      'left: root\nvoice-order: false',
    );
    expect(_issues(result), contains('`voice-order` só vale com um molde'));
  });
}
