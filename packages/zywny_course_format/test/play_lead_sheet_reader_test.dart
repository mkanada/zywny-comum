// EX17 — o `play-lead-sheet` na leitura: o `file` (com as cifras), o molde ou o
// estilo, o que a melodia confere (`melody`), o andamento e a mão; e os erros
// que o texto diz (sem `file`, `abc`, o tom por rodada e a base ainda não rodam,
// um estilo fora da lista que roda, `pattern` com `style`, molde desconhecido).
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

const _xml = '<score-partwise><part id="P1"></part></score-partwise>';

String _lesson(String body) => '---\nid: um\ntitle: Um\n---\n\n$body';

Future<CourseReadResult> _read(String body) => readCourse(
  MemoryCourseFiles({
    'course.md': _course,
    'lessons/01-um.md': _lesson(body),
    'media/canção.musicxml': _xml,
  }),
);

String _messages(CourseReadResult result) =>
    [for (final issue in result.issues) issue.toString()].join('\n');

PlayLeadSheetSpec _spec(CourseReadResult result) =>
    result.course!.lessons.single.exercises.single as PlayLeadSheetSpec;

Future<String> errorsOf(String body) async {
  final result = await _read(body);
  expect(result.course, isNull, reason: 'o exercício não entra');
  return _messages(result);
}

void main() {
  _parte8();
}

void _parte1() {
  test('o exemplo do molde: file, block, melodia conferida', () async {
    final result = await _read('''
```zywny-exercise
id: n2-lead-sheet-1
type: play-lead-sheet
title: Melodia e acordes
file: media/canção.musicxml
pattern: block
bpm: 70
pass: {accuracy: 80}
```
''');
    expect(
      result.issues.where((i) => i.isError),
      isEmpty,
      reason: _messages(result),
    );
    final spec = _spec(result);
    expect(spec.type, ExerciseType.playLeadSheet);
    expect(spec.file, 'media/canção.musicxml');
    expect(spec.pattern, 'block');
    expect(spec.style, isNull);
    expect(spec.melody, LeadMelody.check);
    expect(spec.bpm, 70);
    expect(spec.swing, isNull);
    expect(spec.split.midi, 60, reason: 'o padrão é C4');
  });
}

void _parte2() {
  test('o estilo 7-3 com swing e melody: free', () async {
    final result = await _read('''
```zywny-exercise
id: n5-sete-tres-embaixo
type: play-lead-sheet
title: Sete-três abaixo da melodia
file: media/canção.musicxml
style: 7-3-under-melody
melody: free
bpm: 80
swing: 62
pass: {accuracy: 80}
```
''');
    expect(
      result.issues.where((i) => i.isError),
      isEmpty,
      reason: _messages(result),
    );
    final spec = _spec(result);
    expect(spec.style, LeadStyle.sevenThreeUnderMelody);
    expect(spec.melody, LeadMelody.free);
    expect(spec.swing, 62);
    expect(spec.bpm, 80);
  });
  test('os estilos que rodam são os de LeadStyle.implemented', () {
    expect(LeadStyle.implemented, {
      LeadStyle.sevenThreeUnderMelody,
      LeadStyle.blockUnderMelody,
      LeadStyle.offBeatFill,
      LeadStyle.ballad,
      LeadStyle.lockedHands,
      LeadStyle.drop2Melody,
      LeadStyle.redGarland,
      LeadStyle.stride,
    });
  });
}

void _parte3() {
  test('a mão de `split` é a do exercício', () async {
    final result = await _read('''
```zywny-exercise
id: n2-lead-sheet-split
type: play-lead-sheet
title: Divisão em Sol
file: media/canção.musicxml
split: G3
pass: {accuracy: 80}
```
''');
    expect(
      result.issues.where((i) => i.isError),
      isEmpty,
      reason: _messages(result),
    );
    expect(_spec(result).split.midi, 55);
  });
}

void _parte4() {
  test('sem file nem abc', () async {
    final text = await errorsOf('''
```zywny-exercise
id: n2-sem-arquivo
type: play-lead-sheet
title: Sem arquivo
pass: {accuracy: 80}
```
''');
    expect(text, contains('precisa de `file`'));
  });
  test('abc ainda não roda', () async {
    final text = await errorsOf('''
```zywny-exercise
id: n2-abc
type: play-lead-sheet
title: ABC
abc: "\\"C\\" C E G c"
pass: {accuracy: 80}
```
''');
    expect(text, contains('`abc` ainda não roda'));
  });
}

void _parte5() {
  test('keys, cycle, key-start e backing rodam (JZ28)', () async {
    for (final (key, check) in [
      ('keys: [C, G]', (PlayLeadSheetSpec s) => s.keys is FixedKeys),
      ('cycle: 5ths', (PlayLeadSheetSpec s) => s.cycle == KeyCycle.fifths),
      (
        'keys: [C, G]\nkey-start: rotate',
        (PlayLeadSheetSpec s) => s.keyStart == KeyStart.rotate,
      ),
      ('backing: drums', (PlayLeadSheetSpec s) => s.backing != null),
    ]) {
      final result = await _read('''
```zywny-exercise
id: n2-tom
type: play-lead-sheet
title: Tom
file: media/canção.musicxml
$key
pass: {accuracy: 80}
```
''');
      expect(
        result.issues.where((i) => i.isError),
        isEmpty,
        reason: '$key: ${_messages(result)}',
      );
      expect(check(_spec(result)), isTrue, reason: key);
    }
  });

  test('keys e cycle errados, e key-start sem eles', () async {
    for (final (yaml, message) in [
      ('keys: [C, G]\ncycle: 5ths', 'não valem juntos'),
      ('key-start: rotate', 'só vale com `keys` ou `cycle`'),
      ('keys: [C, G, H]', 'H'),
      ('keys: [C, G]\nbacking: {style: inventado}', 'inventado'),
    ]) {
      final text = await errorsOf('''
```zywny-exercise
id: n2-tom-erro
type: play-lead-sheet
title: Tom
file: media/canção.musicxml
$yaml
pass: {accuracy: 80}
```
''');
      expect(text, contains(message), reason: yaml);
    }
  });

  test(
    'keys aceita tons menores (JZ28: o modo é conferido na geração)',
    () async {
      for (final name in ['Am', 'F#m', 'Cm', 'Gm']) {
        final result = await _read('''
```zywny-exercise
id: n2-menor-${name.replaceAll('#', 's').toLowerCase()}
type: play-lead-sheet
title: Menor
file: media/canção.musicxml
keys: [$name]
pass: {accuracy: 80}
```
''');
        expect(
          result.issues.where((i) => i.isError),
          isEmpty,
          reason: '$name: ${_messages(result)}',
        );
        expect(_spec(result).keys, isA<FixedKeys>());
      }
    },
  );
}

void _parte5b() {
  test('melody: ordered, anticipate e pass.anticipations', () async {
    final result = await _read('''
```zywny-exercise
id: n2-ordered
type: play-lead-sheet
title: Ritmo próprio
file: media/canção.musicxml
melody: ordered
anticipate: marked
pass: {accuracy: 80, anticipations: 2}
```
''');
    expect(
      result.issues.where((i) => i.isError),
      isEmpty,
      reason: _messages(result),
    );
    final spec = _spec(result);
    expect(spec.melody, LeadMelody.ordered);
    expect(spec.anticipate, LeadAnticipate.marked);
    expect(spec.pass.anticipations, 2);
    for (final level in LeadAnticipate.values) {
      final r = await _read('''
```zywny-exercise
id: n2-nivel-${level.wire}
type: play-lead-sheet
title: Nível
file: media/canção.musicxml
anticipate: ${level.wire}
pass: {accuracy: 80}
```
''');
      expect(
        r.issues.where((i) => i.isError),
        isEmpty,
        reason: '${level.wire}: ${_messages(r)}',
      );
      expect(_spec(r).anticipate, level);
    }
  });

  test('anticipated errados e combinações proibidas', () async {
    for (final (yaml, message) in [
      (
        'melody: check\npass: {accuracy: 80, anticipations: 2}',
        'pede `melody: ordered`',
      ),
      (
        'melody: free\npass: {accuracy: 80, anticipations: 2}',
        'pede `melody: ordered`',
      ),
      ('anticipate: sometime', 'sometime'),
      ('melody: orderedness', 'orderedness'),
      (
        'melody: ordered\npass: {accuracy: 80, anticipations: 0}',
        'anticipations',
      ),
      (
        'melody: ordered\npass: {accuracy: 80, anticipations: x}',
        'anticipations',
      ),
    ]) {
      final text = await errorsOf('''
```zywny-exercise
id: n2-erro-ordered
type: play-lead-sheet
title: Erro
file: media/canção.musicxml
$yaml
```
''');
      expect(text, contains(message), reason: yaml);
    }
  });
}

void _parte5c() {
  test('um estilo que ainda não roda diz isso', () async {
    final text = await errorsOf('''
```zywny-exercise
id: n2-estilo
type: play-lead-sheet
title: Locked
file: media/canção.musicxml
style: ballad-rawlins
pass: {accuracy: 80}
```
''');
    expect(text, contains('`style: ballad-rawlins` ainda não roda'));
  });

  test('locked-hands, drop-2-melody e red-garland rodam', () async {
    for (final style in ['locked-hands', 'drop-2-melody', 'red-garland']) {
      final result = await _read('''
```zywny-exercise
id: n2-$style
type: play-lead-sheet
title: Blocos
file: media/canção.musicxml
style: $style
pass: {accuracy: 80}
```
''');
      expect(
        result.issues.where((i) => i.isError),
        isEmpty,
        reason: _messages(result),
      );
      expect(_spec(result).style?.wire, style, reason: style);
    }
  });

  test('melody: free não vale com os estilos de bloco', () async {
    for (final style in ['locked-hands', 'drop-2-melody', 'red-garland']) {
      final text = await errorsOf('''
```zywny-exercise
id: n2-$style-livre
type: play-lead-sheet
title: Blocos
file: media/canção.musicxml
style: $style
melody: free
pass: {accuracy: 80}
```
''');
      expect(text, contains('`melody: free` não vale com `style: $style`'));
      expect(text, contains('os estilos de bloco precisam da melodia escrita'));
    }
  });
}

void _parte6() {
  test('pattern com style', () async {
    final text = await errorsOf('''
```zywny-exercise
id: n2-dois
type: play-lead-sheet
title: Dois
file: media/canção.musicxml
style: stride
pattern: block
pass: {accuracy: 80}
```
''');
    expect(text, contains('`pattern` não vale com `style`'));
  });
  test('um molde que não existe, com sugestão', () async {
    final text = await errorsOf('''
```zywny-exercise
id: n2-molde
type: play-lead-sheet
title: Molde
file: media/canção.musicxml
pattern: oom-pahh
pass: {accuracy: 80}
```
''');
    expect(text, contains('não há o molde `oom-pahh`'));
    expect(text, contains('oom-pah'));
  });
}

void _parte7() {
  test('melody com valor desconhecido', () async {
    final text = await errorsOf('''
```zywny-exercise
id: n2-melody
type: play-lead-sheet
title: Melody
file: media/canção.musicxml
melody: sometimes
pass: {accuracy: 80}
```
''');
    expect(text, contains('sometimes'));
  });
}

// Testes: play-lead-sheet: leitura · play-lead-sheet: erros
void _parte8() {
  group('play-lead-sheet: leitura', () {
    _parte1();
    _parte2();
    _parte3();
  });
  group('play-lead-sheet: erros', () {
    _parte4();
    _parte5();
    _parte5b();
    _parte5c();
    _parte6();
    _parte7();
  });
}
