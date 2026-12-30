// JZ11 — `play-pattern`: os padrões `quartal-climb` e `sixth-diminished`, as
// chaves `start`, `chord-on-beats` e `voicing`, e os erros.
import 'package:test/test.dart';
import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_course_format/course_reader.dart';
import 'package:zywny_music/scale.dart';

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
    'lessons/01-um.md':
        '---\nid: um\ntitle: Um\n---\n\n'
        '```zywny-exercise\nid: p\ntype: play-pattern\ntitle: P\n'
        '$body\n```\n',
  }),
);

Future<PlayPatternSpec> _ok(String body) async {
  final result = await _read(body);
  expect(result.issues, isEmpty, reason: result.issues.join('\n'));
  return result.course!.lessons.single.exercises.single as PlayPatternSpec;
}

Future<String> _error(String body) async {
  final result = await _read(body);
  final messages = [for (final issue in result.issues) '$issue'];
  expect(messages, isNotEmpty, reason: body);
  return messages.join('\n');
}

void main() {
  _padroes();
  _chaves();
  _erros();
}

void _padroes() {
  test('sem as chaves novas, o padrão é o de antes', () async {
    final spec = await _ok('pattern: scale\nkey: C');
    expect(spec.startOnChordTone, isFalse);
    expect(spec.chordOnBeats, isFalse);
    expect(spec.drop2, isFalse);
    expect(spec.scale, ScaleKind.major);
  });

  test('quartal-climb com o modo', () async {
    final spec = await _ok(
      'pattern: quartal-climb\nscale: dorian\nkey: Eb\nhand: left\n'
      'fingering: false',
    );
    expect(spec.pattern, PatternKind.quartalClimb);
    expect(spec.scale, ScaleKind.dorian);
    // A lócria ♮2, das escalas do JZ10, também é um modo de sete notas.
    await _ok('pattern: quartal-climb\nscale: locrian-natural-2');
  });

  test('sixth-diminished: a maior por padrão, a menor e o drop 2', () async {
    final major = await _ok('pattern: sixth-diminished');
    expect(major.scale, ScaleKind.majorSixthDiminished);
    expect(major.drop2, isFalse);
    final minor = await _ok(
      'pattern: sixth-diminished\nscale: minor-sixth-diminished\n'
      'voicing: sixth-dim-drop-2',
    );
    expect(minor.scale, ScaleKind.minorSixthDiminished);
    expect(minor.drop2, isTrue);
    expect(
      (await _ok('pattern: sixth-diminished\nvoicing: sixth-dim')).drop2,
      isFalse,
    );
  });

  test('start: chord-tone e chord-on-beats', () async {
    final spec = await _ok(
      'pattern: scale\nscale: bebop-dominant\nkey: G\nstart: chord-tone\n'
      'chord-on-beats: true\ndirection: down',
    );
    expect(spec.startOnChordTone, isTrue);
    expect(spec.chordOnBeats, isTrue);
    expect(
      (await _ok('pattern: scale\nstart: root')).startOnChordTone,
      isFalse,
    );
  });
}

void _chaves() {
  test('chord-on-beats que não fecha explica', () async {
    // Uma oitava que sobe e desce fecha na maior (dó mi sol si, si sol mi dó);
    // só descendo, não.
    await _ok(
      'pattern: scale\nscale: major\nchord-on-beats: true\nfingering: false',
    );
    final message = await _error(
      'pattern: scale\nscale: major\nchord-on-beats: true\ndirection: down',
    );
    expect(message, contains('não fecha'));
    expect(message, contains('scale: major'));
    expect(message, contains('bebop-dominant'));
    expect(
      await _error(
        'pattern: scale\nscale: bebop-dominant\nchord-on-beats: true\n'
        'grouping: 3',
      ),
      contains('não fecha'),
    );
    expect(
      await _error('pattern: scale\nscale: bebop-dorian\nchord-on-beats: true'),
      contains('não fecha'),
    );
    // Sem a chave, as mesmas combinações continuam abrindo.
    await _ok('pattern: scale\nscale: bebop-dorian');
  });

  test('as chaves só valem no padrão delas', () async {
    for (final pattern in PatternKind.values) {
      final extra = pattern == PatternKind.sequence ? '\nmotif: [1, 2, 3]' : '';
      final base = 'pattern: ${pattern.wire}$extra\nfingering: false';
      if (pattern != PatternKind.scale) {
        expect(
          await _error('$base\nstart: chord-tone'),
          contains('`start` só vale com `pattern: scale`'),
        );
        expect(
          await _error('$base\nchord-on-beats: true'),
          contains('`chord-on-beats` só vale com `pattern: scale`'),
        );
      }
      if (pattern != PatternKind.sixthDiminished) {
        expect(
          await _error('$base\nvoicing: sixth-dim'),
          contains('`voicing` só vale com `pattern: sixth-diminished`'),
        );
      }
    }
  });
}

void _erros() {
  test('valores errados, tipos errados e combinações proibidas', () async {
    expect(await _error('pattern: scale\nstart: 3'), contains('start'));
    expect(
      await _error('pattern: scale\nchord-on-beats: talvez'),
      contains('chord-on-beats'),
    );
    expect(
      await _error('pattern: sixth-diminished\nvoicing: drop-2'),
      contains('sixth-dim-drop-2'),
    );
    expect(
      await _error('pattern: sixth-diminished\nscale: major'),
      contains('major-sixth-diminished'),
    );
    for (final scale in ['blues', 'bebop-major', 'whole-tone']) {
      expect(
        await _error('pattern: quartal-climb\nscale: $scale'),
        contains('sete notas'),
      );
    }
    for (final pattern in ['quartal-climb', 'sixth-diminished']) {
      expect(
        await _error('pattern: $pattern\ngrouping: 2'),
        contains('mínimas'),
      );
      expect(
        await _error('pattern: $pattern\nhand: contrary\nfingering: false'),
        contains('`hand: contrary` não vale'),
      );
    }
    for (final key in ['start: chord-tone', 'chord-on-beats: true']) {
      expect(
        await _error(
          'pattern: scale\nscale: bebop-dominant\n$key\nhand: contrary\n'
          'fingering: false',
        ),
        contains('`hand: contrary` não vale'),
      );
    }
    // A mão contrária de antes continua valendo.
    await _ok('pattern: scale\nhand: contrary\nfingering: false');
  });

  test('o dedilhado dos padrões novos só avisa', () async {
    for (final body in [
      'pattern: quartal-climb\nfingering: true',
      'pattern: sixth-diminished\nfingering: true',
      'pattern: scale\nstart: chord-tone\nfingering: true',
    ]) {
      final result = await _read(body);
      expect('${result.issues}', contains('dedilhado'), reason: body);
      expect(result.course, isNotNull, reason: body);
    }
  });
}
