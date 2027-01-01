// JZ20 — o `improvise` na leitura: os modos, a regra (uma por exercício), o
// `pass` e as chaves da rodada (JZ21).
import 'package:test/test.dart';

import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_issue.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_course_format/course_reader.dart';
import 'package:zywny_course_format/lesson_scanner.dart';
import 'package:zywny_course_format/mark_parser.dart';
import 'package:zywny_music/click_plan.dart';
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

String _exercise(String body) =>
    '```zywny-exercise\nid: x\ntype: improvise\ntitle: X\n$body\n```\n';

String _lesson(String body) => '---\nid: um\ntitle: Um\n---\n\n$body';

/// O spec, como o `parseMark` o lê (sem a recusa do `readCourse`), e os erros
/// dele.
(ImproviseSpec?, List<CourseIssue>) _parse(String body) {
  final found = <CourseIssue>[];
  final issues = FileIssues('lessons/01-um.md', found);
  final scanned = scanLessonFile(
    _lesson(_exercise(body)),
    onError: issues.error,
  );
  final mark = scanned.segments.whereType<MarkSegment>().single;
  final block = parseMark(mark, issues, const {'media/a.musicxml'});
  final spec = (block as ExerciseMark?)?.spec;
  return (spec as ImproviseSpec?, found);
}

ImproviseSpec _ok(String body) {
  final (spec, issues) = _parse(body);
  expect(issues.map((i) => '$i'), isEmpty);
  return spec!;
}

String _error(String body) {
  final (spec, issues) = _parse(body);
  expect(spec, isNull);
  return issues.map((i) => '$i').join('\n');
}

/// Cada bloco errado e um pedaço da mensagem.
const _errors = {
  'rule: {notes: 3, span: 5}': 'uma regra só',
  'rule: {play: 2, rest: 2, notes: 3}': 'uma regra só',
  'rule: {play: 2}': '`play` pede `rest`',
  'rule: [leaps-only, not-on-one]': 'uma regra por exercício',
  'rule: leaps-onyl': 'você quis dizer `leaps-only`',
  'rule: motif': 'pede a porcentagem',
  'rule: {motif: 0}': 'motif',
  'rule: {motif: 70, notes: 3}': 'uma regra só',
  'rule: {motif: 70}\npass: {rule: 80}': 'a porcentagem é a dela',
  'mode: chord-tones\nrule: {motif: 70}': 'já tem a sua regra',
  'mode: call-response\nmotif: {score: media/a.musicxml}': '`motif` não vale',
  'motif: {bars: 1-1}': 'só vale com `rule: {motif',
  'rule: {motif: 70}\nmotif: {bars: 3}': 'quantos compassos',
  'rule: {motif: 70}\nmotif: {bars: 1-2}': 'quantos compassos',
  'rule: {motif: 70}\nmotif: {bars: 0}': 'compasso',
  'rule: {motif: 70}\nmotif: {}': 'quantos compassos',
  'motif: {score: media/nao-existe.musicxml}': 'nao-existe',
  'motif: {score: media/a.musicxml, bars: 2-1}': 'faixa crescente',
  'motif: media/a.musicxml': '`motif` precisa ser um mapa',
  'mode: in-out': '`sections` (os trechos) ou `formula`',
  'mode: in-out\nformula: fifth-of-ii\nchart: "| Dm7 |"\n'
          'sections: [{bars: 2, notes: inside}]':
      'um dos dois',
  'mode: in-out\nsections: [{bars: 2, notes: inside}]': 'começa com',
  'mode: in-out\nsections: [{bars: 2, notes: outside}]': 'começa com',
  'mode: in-out\nsections: [{bars: 2, notes: fora}]': 'notes',
  'mode: in-out\nsections: [{notes: inside}]': 'bars',
  'mode: in-out\nsections: 2': '`sections` precisa ser',
  'mode: in-out\nformula: fifth-of-ii': 'pede `chart`',
  'mode: in-out\nchart: "| Dm7 |"\nformula: fifth-of-ii\nshift: 2':
      '`shift` só vale',
  'mode: in-out\nchart: "| Dm7 |"\nformula: fifth-of-ii\n'
          'source: {scale: blues}':
      '`source` não vale com `formula`',
  'mode: in-out\nchart: "| Dm7 |"\nformula: fifth-of-ii\n'
          'rule: leaps-only':
      'já tem a sua regra',
  'mode: in-out\nchart: "| Dm7 |"\nformula: fifth-of-ii\n'
          'keys: [C]\ncycle: 4ths':
      'não valem juntos',
  'sections: [{bars: 2, notes: inside}]': '`sections` só vale',
  'formula: fifth-of-ii': '`formula` só vale',
  'shift: 2': '`shift` só vale',
  'keys: [C, F]': '`keys` só vale',
  'rule: {phrase-end: 4}': '1, 3, 5, 7 ou 9',
  'rule: {span: 20}': 'span',
  'rule: {rest-bars: all}': 'rest-bars',
  'mode: fixed-notes\nnotes: [C4]\nrule: leaps-only': 'já tem a sua regra',
  'mode: chord-tones\nrule: leaps-only': 'já tem a sua regra',
  'mode: call-response\nrule: leaps-only': 'já tem a sua regra',
  'mode: fixed-notes': 'pede `notes`',
  'notes: [C4]': '`notes` só vale',
  'mode: free\nsource: {scale: blues}': '`source` só vale',
  'source: {scale: dorian}': 'scale',
  'mode: vary-melody': 'pede `melody',
  'mode: vary-melody\nmelody: {step: 7b}': 'é só `{file',
  'melody: {file: media/a.musicxml}': '`melody` só vale',
  'rule: same-melody': 'pede `melody: {file: …}`',
  'mode: chord-tones\nrule: same-melody\nmelody: {file: media/a.musicxml}':
      'já tem a sua regra',
  'rule: same-melody\nmode: vary-melody\nmelody: {file: media/a.musicxml}':
      'já tem a sua regra',
  'mode: chord-tones\ncharacteristic: true': 'parte da regra',
  'avoid: true\nrule: leaps-only': 'parte da regra',
  'characteristic: true': 'by-chord',
  'mode: free\nscales: [dorian]': '`scales` só vale',
  'mode: chord-tones\nshow-scale: false': '`show-scale` só vale',
  'scales: [doriana]': 'você quis dizer `dorian`',
  'scales: [dorian]\nsource: {scale: blues}': 'não valem juntos',
  'scale-bars: 2': '`scale-bars` pede `scales`',
  'scales: [dorian]\nscale-bars: 0': 'scale-bars',
  'show-scale: talvez': 'show-scale',
  'click: 2-4\ntime: 3/4': 'só vale em 4/4',
  'mode: call-response\ntime: 3/4': 'é em 4/4',
  'rule: right-hand-only\nleft: charleston': 'left: none',
  'mode: free\npass: {rule: 90}': 'não há regra',
  'pass: {accuracy: 90}': 'mão esquerda',
  'bars: 8\nchoruses: 2': 'não valem juntos',
  'pass: {source: 80}': 'não vale em `improvise`',
  'mode: scales': 'mode',
};

void main() {
  _reading();
  _refusals();
}

void _reading() {
  test('o curso aceita o improvise certo (JZ21)', () async {
    final result = await readCourse(
      MemoryCourseFiles({
        'course.md': _course,
        'lessons/01-um.md': _lesson(_exercise('bpm: 90')),
      }),
    );
    expect(result.issues, isEmpty);
    expect(
      result.course!.lessons.single.exercises.single,
      isA<ImproviseSpec>(),
    );
  });

  test('o exemplo das cinco notas', () {
    final spec = _ok(
      'mode: fixed-notes\nnotes: [C4, D4, E4, G4, A4]\n'
      'chart: "| C | G | C | G |"\nkey: C\n'
      'backing: {style: ballad, bass: root}\nbars: 8\nbpm: 70\n'
      'pass: {rule: 90}',
    );
    expect(spec.type, ExerciseType.improvise);
    expect(spec.mode, ImproviseMode.fixedNotes);
    expect(spec.notes, hasLength(5));
    expect(spec.bars, 8);
    expect(spec.ruleGoal, 90);
    expect(spec.backing, isNotNull);
  });

  test('os padrões', () {
    final spec = _ok('bpm: 90');
    expect(spec.mode, ImproviseMode.scale);
    expect(spec.source, ImproviseSource.keyScale);
    expect(spec.rule, isNull);
    expect(spec.left, 'none');
    expect(spec.record, isTrue);
    expect(spec.minNotes, isNull);
    expect(spec.ruleGoal, kImproviseRuleGoal);
    expect(spec.chartText, isNull);
    expect(spec.key, 'C');
  });

  test('cada regra', () {
    final rules = {
      '{notes: 3}': NoteCountRule,
      '{span: 5}': SpanRule,
      '{max-stepwise-run: 4}': StepwiseRunRule,
      'leaps-only': LeapsOnlyRule,
      'quarters-only': QuartersOnlyRule,
      'not-on-one': NotOnOneRule,
      '{phrase-end: 3}': PhraseEndRule,
      '{phrase-bars: 3}': PhraseBarsRule,
      '{rest-bars: even}': RestBarsRule,
      '{play: 2, rest: 2}': PlayRestRule,
      '{below: C4}': BelowRule,
      'right-hand-only': RightHandOnlyRule,
      'same-melody\nmelody: {file: media/a.musicxml}': SameMelodyRule,
    };
    for (final MapEntry(key: text, value: type) in rules.entries) {
      for (final mode in ['free', 'scale']) {
        final spec = _ok('mode: $mode\nrule: $text');
        expect(spec.rule.runtimeType, type, reason: text);
      }
    }
  });

  test('scale: nota característica e nota a evitar, na grade por acorde', () {
    final spec = _ok(
      'chart: "| Dm7 | Dm7 |"\nsource: {scale: by-chord}\n'
      'characteristic: true\navoid: true\nmin-notes: 12\nchoruses: 4\n'
      'swing: auto',
    );
    expect(spec.characteristic, isTrue);
    expect(spec.avoid, isTrue);
    expect(spec.minNotes, 12);
    expect(spec.source, ImproviseSource.byChord);
  });

  test('vary-melody com arquivo', () {
    final spec = _ok('mode: vary-melody\nmelody: {file: media/a.musicxml}');
    expect(spec.melodyFile, 'media/a.musicxml');
  });

  test('same-melody com arquivo (JZ28)', () {
    final spec = _ok(
      'mode: free\nrule: same-melody\nmelody: {file: media/a.musicxml}',
    );
    expect(spec.rule, isA<SameMelodyRule>());
    expect(spec.melodyFile, 'media/a.musicxml');
  });

  test('a mão esquerda aceita accuracy', () {
    final spec = _ok('left: charleston\npass: {accuracy: 80, rule: 95}');
    expect(spec.left, 'charleston');
    expect(spec.pass.accuracy, 80);
    expect(spec.ruleGoal, 95);
  });
  _roundKeys();
  _zonesAndMotif();
}

/// `mode: in-out`, `motif:` e a regra `{motif: N}` (JZ22).
void _zonesAndMotif() {
  test('in-out com trechos', () {
    final spec = _ok(
      'mode: in-out\nchart: "| Dm7 |"\nkey: Dm\n'
      'source: {scale: minor-pentatonic}\nshift: 2\n'
      'sections: [{bars: 2, notes: inside}, {bars: 1, notes: color}, '
      '{bars: 2, notes: outside}]',
    );
    expect(spec.mode, ImproviseMode.inOut);
    expect(spec.sections.map((s) => '${s.bars} ${s.zone.wire}'), [
      '2 inside',
      '1 color',
      '2 outside',
    ]);
    expect(spec.shift, 2);
    expect(spec.ruleGoal, kImproviseZoneGoal);
    expect(spec.showScale, isTrue);
  });

  test('in-out com a fórmula em vários tons', () {
    final spec = _ok(
      'mode: in-out\nchart: "| Dm7 | G7 | Cmaj7 | % |"\n'
      'formula: fifth-of-ii\nkeys: [C, F, Bb, Eb]\nkey-start: rotate\n'
      'show-scale: false\npass: {rule: 90}',
    );
    expect(spec.formula, ImproviseFormula.fifthOfIi);
    expect(spec.keys, isA<FixedKeys>());
    expect(spec.keyStart, KeyStart.rotate);
    expect(spec.ruleGoal, 90);
    expect(spec.shift, kImproviseShift);
  });

  test('a regra do motivo, com e sem partitura', () {
    final own = _ok('mode: free\nrule: {motif: 70}');
    expect(own.motif, isNull);
    expect(own.motifBars, 1);
    final two = _ok('mode: free\nrule: {motif: 70}\nmotif: {bars: 2}');
    expect(two.motif, isNull);
    expect(two.motifBars, 2);
    expect(own.ruleGoal, 70);
    final written = _ok(
      'mode: free\nrule: {motif: 60}\n'
      'motif: {score: media/a.musicxml, bars: 1-1}',
    );
    expect(written.motif!.file, 'media/a.musicxml');
    expect('${written.motif!.bars!.from}-${written.motif!.bars!.to}', '1-1');
    // Fora da regra, o motivo é só retorno.
    final only = _ok('motif: {score: media/a.musicxml}');
    expect(only.motif!.bars, isNull);
    expect(only.rule, isNull);
  });
}

/// As chaves que a rodada usa (JZ21).
void _roundKeys() {
  test('as escalas do J37, o teclado desligado e o clique (JZ21)', () {
    final spec = _ok(
      'chart: "| G7 |"\nscales: [mixolydian, lydian-dominant, altered]\n'
      'scale-bars: 2\nshow-scale: false\nclick: 2-4\ncharacteristic: true',
    );
    expect(spec.scales, [
      ScaleKind.mixolydian,
      ScaleKind.lydianDominant,
      ScaleKind.altered,
    ]);
    expect(spec.scaleBars, 2);
    expect(spec.showScale, isFalse);
    expect(spec.click, const ClickPlan.twoAndFour());
  });

  test('uma escala só em `scales` e os padrões das chaves novas', () {
    expect(_ok('scales: dorian').scales, [ScaleKind.dorian]);
    final spec = _ok('bpm: 90');
    expect(spec.scales, isEmpty);
    expect(spec.scaleBars, kImproviseScaleBars);
    expect(spec.showScale, isTrue);
  });
}

void _refusals() {
  test('os erros', () {
    for (final MapEntry(key: body, value: message) in _errors.entries) {
      expect(_error(body), contains(message), reason: body);
    }
  });

  test('pass.rule só no improvise', () async {
    final result = await readCourse(
      MemoryCourseFiles({
        'course.md': _course,
        'lessons/01-um.md': _lesson(
          '```zywny-exercise\nid: x\ntype: find-key\ntitle: X\n'
          'notes: [C4]\npass: {rule: 90}\n```\n',
        ),
      }),
    );
    expect(result.issues.join('\n'), contains('só vale no `improvise`'));
  });
}
