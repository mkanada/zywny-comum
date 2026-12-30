// EX20 — o `follow-form` na leitura: o modo, a grade (como no `play-chart`), as
// chaves de cada modo (`questions`, `enter`, `cues` com o `pattern`) e os erros
// de combinação; a pausa e as trocas (JZ17); a apresentação (`intro-outro`,
// JZ18).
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

FollowFormSpec _only(CourseReadResult result) =>
    result.course!.lessons.single.exercises.single as FollowFormSpec;

void main() {
  _parte14();
  _parte15();
  _parte16();
  _parte17();
  _apresentacao();
  _apresentacaoErros();
  _pulo();
}

void _parte1() {
  test('o exemplo n3 (blues por progressão) com os padrões', () async {
    final result = await _read('''
```zywny-exercise
id: n3-onde-estamos
type: follow-form
title: Em que compasso estamos?
mode: where
chart: {progression: blues-12, key: F}
backing: {style: shuffle, bass: walking}
questions: 6
bpm: 100
pass: {accuracy: 70}
```
''');
    expect(_messages(result), isEmpty);
    final spec = _only(result);
    expect(spec.type, ExerciseType.followForm);
    expect(spec.mode, FollowMode.where);
    expect(spec.progression, 'blues-12');
    expect(spec.key, 'F');
    expect(spec.questions, 6);
    expect(spec.answerWindow, 4, reason: 'o padrão');
    expect(spec.choruses, 2, reason: 'o padrão');
    expect(spec.bpm, 100);
    expect(spec.split.midi, 60, reason: 'o padrão C4');
    expect(spec.backing!.style.name, 'shuffle');
    expect(spec.pattern, isNull);
    expect(spec.enter, isNull);
    expect(spec.cues, isEmpty);
  });
}

void _parte2() {
  test('`answer-window` e `choruses` valem com `where`', () async {
    final result = await _read('''
```zywny-exercise
id: w
type: follow-form
title: W
mode: where
chart: "| C | Am | F | G |"
key: C
questions: 3
answer-window: 6
choruses: 1
pass: {accuracy: 70}
```
''');
    expect(_messages(result), isEmpty);
    final spec = _only(result);
    expect(spec.answerWindow, 6);
    expect(spec.choruses, 1);
    expect(spec.chartText, '| C | Am | F | G |');
  });
  test('`questions` fora de `where` é erro', () async {
    final result = await _read('''
```zywny-exercise
id: w
type: follow-form
title: W
mode: enter
chart: "| C | Am | F | G |"
key: C
enter: {bars: 3-4, pattern: block}
questions: 3
pass: {accuracy: 70}
```
''');
    expect(
      _messages(result),
      contains('`questions` só vale com `mode: where`'),
    );
  });
}

void _parte3() {
  test('o exemplo n3 (entrada no compasso 11 e 12)', () async {
    final result = await _read('''
```zywny-exercise
id: n3-turnaround
type: follow-form
title: Entre no turnaround
mode: enter
chart: {progression: blues-12, key: G}
enter: {bars: 11-12, pattern: block}
choruses: 3
backing: {style: shuffle, bass: walking}
bpm: 90
pass: {accuracy: 80}
```
''');
    expect(_messages(result), isEmpty);
    final spec = _only(result);
    expect(spec.mode, FollowMode.enter);
    expect(spec.choruses, 3);
    final enter = spec.enter!;
    expect(enter.bars.toString(), '11-12');
    expect(enter.section, isNull);
    expect(enter.pattern.name, 'block');
  });
}

void _parte4() {
  test('`section:` aponta uma seção da grade', () async {
    final result = await _read('''
```zywny-exercise
id: e
type: follow-form
title: Entre na ponte
mode: enter
chart: |
  A: | C | F | C | G |
  B: | Am | F | G | G |
enter: {section: B, pattern: block}
pass: {accuracy: 70}
```
''');
    expect(_messages(result), isEmpty);
    expect(_only(result).enter!.section, 'B');
  });
  test('`bars` além do fim da grade é erro', () async {
    final result = await _read('''
```zywny-exercise
id: e
type: follow-form
title: E
mode: enter
chart: "| C | Am | F | G |"
key: C
enter: {bars: 3-6, pattern: block}
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('a grade tem 4'));
  });
}

void _parte5() {
  test('`section` que a grade não tem é erro', () async {
    final result = await _read('''
```zywny-exercise
id: e
type: follow-form
title: E
mode: enter
chart: "| C | Am | F | G |"
key: C
enter: {section: B, pattern: block}
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('não há a seção `B`'));
  });
  test('`enter` sem `bars` nem `section` é erro', () async {
    final result = await _read('''
```zywny-exercise
id: e
type: follow-form
title: E
mode: enter
chart: "| C | Am | F | G |"
key: C
enter: {pattern: block}
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('um dos dois'));
  });
}

void _parte6() {
  test('`enter` de outro modo é erro, e o modo enter sem ele também', () async {
    final result = await _read('''
```zywny-exercise
id: e
type: follow-form
title: E
mode: enter
chart: "| C | Am | F | G |"
key: C
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('`mode: enter` pede `enter`'));
  });
}

void _parte7() {
  test('o exemplo n4 (sinais com seções), com o molde', () async {
    final result = await _read('''
```zywny-exercise
id: n4-gospel-sinais
type: follow-form
title: Siga o regente
mode: cues
chart: |
  A: | C | F | C | G |
  B: | Am | F | G | G |
  C: | F | G | C | C |
cues: [again, next, back-to-A, end]
pattern: straight-beat
bpm: 84
pass: {accuracy: 75}
```
''');
    expect(_messages(result), isEmpty);
    final spec = _only(result);
    expect(spec.mode, FollowMode.cues);
    expect(spec.cues, [
      FormSignal.again,
      FormSignal.next,
      FormSignal.backToA,
      FormSignal.end,
    ]);
    expect(spec.pattern!.name, 'straight-beat');
  });
}

void _parte8() {
  test('sem `cues`, são `again`, `next` e `end`', () async {
    final result = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: |
  A: | C | F | C | G |
  B: | Am | F | G | G |
pattern: block
pass: {accuracy: 70}
```
''');
    expect(_messages(result), isEmpty);
    expect(_only(result).cues, [
      FormSignal.again,
      FormSignal.next,
      FormSignal.end,
    ]);
  });
  test('um sinal só, sem lista', () async {
    final result = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: "| C | Am | F | G |"
key: C
cues: end
pattern: block
pass: {accuracy: 70}
```
''');
    expect(_messages(result), isEmpty);
    expect(_only(result).cues, [FormSignal.end]);
  });
}

void _parte9() {
  test('sem `pattern` é erro', () async {
    final result = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: "| C | Am | F | G |"
key: C
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('`mode: cues` pede `pattern`'));
  });
  test('um sinal que não existe, com a sugestão', () async {
    final result = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: "| C | Am | F | G |"
key: C
cues: [agan, end]
pattern: block
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('você quis dizer `again`'));
  });
}

void _parte10() {
  test('sem `end` nem `tag`, a forma não acaba', () async {
    final result = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: "| C | Am | F | G |"
key: C
cues: [again]
pattern: block
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('precisa de `end` ou `tag`'));
  });
}

void _parte11() {
  test('`bridge` sem a seção `B:` é erro', () async {
    final result = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: |
  A: | C | F | C | G |
  B: | Am | F | G | G |
cues: [bridge, end]
pattern: block
pass: {accuracy: 70}
```
''');
    expect(_messages(result), isEmpty, reason: 'a grade tem a seção B');
    final bad = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: "| C | Am | F | G |"
key: C
cues: [bridge, end]
pattern: block
pass: {accuracy: 70}
```
''');
    expect(_messages(bad), contains('`bridge` vai para a seção `B:`'));
  });
}

void _parte12() {
  test('`next` numa grade de uma seção só é erro', () async {
    final result = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: "| C | Am | F | G |"
key: C
cues: [next, end]
pattern: block
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('pede uma grade com mais de uma seção'));
  });
  test('`tag` com menos de quatro compassos é erro', () async {
    final result = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: "| C | F | G |"
key: C
cues: [tag]
pattern: block
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('`tag` volta quatro compassos'));
  });
}

void _parte13() {
  test('`choruses` com `cues` é erro', () async {
    final result = await _read('''
```zywny-exercise
id: c
type: follow-form
title: C
mode: cues
chart: "| C | Am | F | G |"
key: C
choruses: 2
cues: [end]
pattern: block
pass: {accuracy: 70}
```
''');
    expect(_messages(result), contains('`choruses` não vale com `mode: cues`'));
  });
}

// Testes: follow-form: where · follow-form: enter · follow-form: cues
void _parte14() {
  group('follow-form: where', () {
    _parte1();
    _parte2();
  });
  group('follow-form: enter', () {
    _parte3();
    _parte4();
    _parte5();
    _parte6();
  });
  group('follow-form: cues', () {
    _parte7();
    _parte8();
    _parte9();
    _parte10();
    _parte11();
    _parte12();
    _parte13();
  });
}

// Testes: follow-form: o modo que não existe
void _parte15() {
  group('follow-form: o modo que não existe', () {
    test('um modo que não existe, com a sugestão', () async {
      final result = await _read('''
```zywny-exercise
id: x
type: follow-form
title: X
mode: wheres
chart: "| C | Am | F | G |"
key: C
pass: {accuracy: 70}
```
''');
      expect(_messages(result), contains('você quis dizer `where`'));
    });
  });
}

String _pause(String mode, String extra, {String accuracy = 'accuracy: 70'}) =>
    '''
```zywny-exercise
id: x
type: follow-form
title: X
mode: $mode
chart: {progression: blues-12, key: F}
$extra
pass: {$accuracy}
```
''';

// JZ17 — `mode: break`.
void _parte16() {
  group('follow-form: break', () {
    test('os padrões: dois últimos compassos e silêncio', () async {
      final result = await _read(_pause('break', ''));
      expect(_messages(result), isEmpty);
      final spec = _only(result);
      expect(spec.mode, FollowMode.breakBars);
      expect(spec.breakBars, isNull);
      expect(spec.breakTask, BreakTask.silent);
      expect(spec.choruses, 2);
    });

    test('a pausa pela execução e o solo', () async {
      final result = await _read(
        _pause('break', 'break-bars: 9-24\nbreak-task: solo\nchoruses: 3'),
      );
      expect(_messages(result), isEmpty);
      final spec = _only(result);
      expect((spec.breakBars!.from, spec.breakBars!.to), (9, 24));
      expect(spec.breakTask, BreakTask.solo);
    });

    for (final (name, extra, message) in [
      ('a pausa sem volta', 'break-bars: 9-24', 'não cabe: a execução tem 24'),
      ('a pausa além do fim', 'break-bars: 30-31', 'não cabe'),
      ('sem pausa e uma volta só', 'choruses: 1', 'sem `break-bars`'),
      ('faixa ao contrário', 'break-bars: "8-4"', 'faixa crescente'),
      ('tarefa que não existe', 'break-task: cantar', 'silent'),
      ('split', 'split: C4', '`split` não vale'),
      ('trade-bars no break', 'trade-bars: 4', 'só vale com `mode: trading`'),
    ]) {
      test('erro: $name', () async {
        final result = await _read(_pause('break', extra));
        expect(_messages(result), contains(message));
        expect(result.course, isNull);
      });
    }

    for (final key in ['steadiness: 40', 'swing: "55-65"', 'choruses: 2']) {
      test('erro: o medidor `$key` não se mede aqui', () async {
        final result = await _read(
          _pause('break', '', accuracy: 'accuracy: 70, $key'),
        );
        expect(_messages(result), contains('não vale com `mode: break`'));
        expect(result.course, isNull);
      });
    }

    test('break-task fora do break', () async {
      final result = await _read(_pause('where', 'break-task: solo'));
      expect(_messages(result), contains('só vale com `mode: break`'));
    });
  });
}

// JZ17 — `mode: trading`.
void _parte17() {
  group('follow-form: trading', () {
    test('de 4 por padrão, e de 8', () async {
      final four = await _read(_pause('trading', 'backing: drums'));
      expect(_messages(four), isEmpty);
      expect(_only(four).tradeBars, 4);
      final eight = await _read(
        _pause('trading', 'backing: drums\ntrade-bars: 8'),
      );
      expect(_messages(eight), isEmpty);
      expect(_only(eight).tradeBars, 8);
    });

    for (final (name, extra, message) in [
      ('sem base', '', 'pede a bateria'),
      (
        'base sem bateria',
        'backing: {drums: false, bass: walking}',
        'pede a bateria',
      ),
      ('troca que não existe', 'backing: drums\ntrade-bars: 6', '`trade-bars`'),
      (
        'sem vez da bateria',
        'backing: drums\ntrade-bars: 8\nchoruses: 1\nchart: "| C | F |"',
        'não sobra vez',
      ),
      ('split', 'backing: drums\nsplit: C4', '`split` não vale'),
      ('break-bars no trading', 'break-bars: 3-4', 'só vale com `mode: break`'),
    ]) {
      test('erro: $name', () async {
        var body = _pause('trading', extra);
        if (extra.contains('chart:')) {
          body = body.replaceFirst(
            'chart: {progression: blues-12, key: F}\n',
            '',
          );
        }
        final result = await _read(body);
        expect(_messages(result), contains(message));
        expect(result.course, isNull);
      });
    }
  });
}

String _show(
  String extra, {
  String chart = '{progression: blues-12, key: F}',
}) =>
    '''
```zywny-exercise
id: x
type: follow-form
title: X
mode: intro-outro
chart: $chart
pattern: block
$extra
pass: {accuracy: 80}
```
''';

void _apresentacao() {
  group('follow-form: a apresentação (intro-outro)', () {
    test('um nome, uma lista, `random` e a contagem do aluno', () async {
      final one = await _read(
        _show('intro: turnaround-4\nending: [basie, chromatic]'),
      );
      expect(_messages(one), isEmpty);
      final spec = _only(one);
      expect(spec.mode, FollowMode.introOutro);
      expect(spec.intros, [FormIntro.turnaround4]);
      expect(spec.endings, [FormEnding.basie, FormEnding.chromatic]);
      expect(spec.countInBy, CountInBy.app, reason: 'o padrão');
      expect(spec.pattern!.name, 'block');

      final random = await _read(_show('intro: random\ncount-in-by: student'));
      expect(_messages(random), isEmpty);
      expect(_only(random).intros, FormIntro.values);
      expect(_only(random).endings, isEmpty);
      expect(_only(random).countInBy, CountInBy.student);
    });
  });
}

void _apresentacaoErros() {
  group('follow-form: os erros da apresentação', () {
    for (final (name, body, message) in [
      ('sem intro nem ending', _show(''), 'pede `intro`, `ending`'),
      (
        'sem pattern',
        _show('intro: vamp').replaceFirst('pattern: block\n', ''),
        'pede `pattern`',
      ),
      ('introdução que não existe', _show('intro: fanfarra'), 'fanfarra'),
      ('final do tipo errado', _show('ending: 3'), '`ending`'),
      ('contagem errada', _show('intro: vamp\ncount-in-by: banda'), 'banda'),
      ('choruses', _show('intro: vamp\nchoruses: 2'), '`choruses` não vale'),
      (
        'tom menor',
        _show('intro: vamp', chart: '{progression: blues-12, key: Am}'),
        'só vale em tom maior',
      ),
      (
        'tom menor na lista',
        _show('intro: vamp\nkeys: [F, Gm]'),
        'só vale em tom maior',
      ),
      ('3/4', _show('intro: vamp\ntime: 3/4'), 'só vale em 4/4'),
      (
        'last-8 numa grade curta',
        _show('intro: last-8', chart: '"| C | F |"\nkey: C'),
        'últimos oito compassos',
      ),
      (
        'medidor de voltas',
        _show('intro: vamp')
            .replaceFirst('{accuracy: 80}', '{accuracy: 80, choruses: 1}'),
        '`choruses` não vale',
      ),
    ]) {
      test('erro: $name', () async {
        final result = await _read(body);
        expect(_messages(result), contains(message));
        expect(result.course, isNull);
      });
    }

    test('`count-in-by` e `intro` só com `intro-outro`', () async {
      final result = await _read('''
```zywny-exercise
id: x
type: follow-form
title: X
mode: where
chart: "| C | Am | F | G |"
key: C
count-in-by: student
pass: {accuracy: 70}
```
''');
      expect(_messages(result), contains('só vale com `mode: intro-outro`'));
    });
  });
}

String _jump(
  String extra, {
  String backing = '{style: swing, bass: walking}',
}) =>
    '''
```zywny-exercise
id: pulo
type: follow-form
title: Ache o 1
mode: jump
chart: {progression: blues-12, key: F}
backing: $backing
$extra
```
''';

void _pulo() {
  group('jump e pass.form (JZ19)', () {
    test('o jump lê, com dois saltos por padrão', () async {
      final result = await _read(_jump('pass: {accuracy: 60}'));
      expect(_messages(result), isEmpty);
      final spec = _only(result);
      expect(spec.mode, FollowMode.jump);
      expect(spec.choruses, 2);
      expect(spec.pass.form, isNull);
    });

    test('pass.form vale no cues', () async {
      final result = await _read('''
```zywny-exercise
id: sinais
type: follow-form
title: Siga
mode: cues
chart: |
  A: | C | F | C | G |
  B: | Am | F | G | G |
pattern: block
pass: {form: 100}
```
''');
      expect(_messages(result), isEmpty);
      expect(_only(result).pass.form, 100);
    });

    Future<void> refused(String body, String text) async =>
        expect(_messages(await _read(body)), contains(text));

    test('o jump pede a base com o baixo', () async {
      await refused(
        _jump('bpm: 100', backing: 'drums'),
        'pede a base com o baixo',
      );
    });

    test('o jump recusa split, medidores, form e grade de um acorde', () async {
      await refused(_jump('split: C4'), '`split` não vale com `mode: jump`');
      await refused(
        _jump('pass: {swing: auto}'),
        '`swing` não vale com `mode: jump`',
      );
      await refused(_jump('pass: {form: 100}'), '`form` não vale com');
      await refused('''
```zywny-exercise
id: um
type: follow-form
title: Um
mode: jump
chart: "| Dm7 | % | % | % |"
backing: {style: swing, bass: walking}
```
''', 'mais de um acorde');
      await refused('''
```zywny-exercise
id: curta
type: follow-form
title: Curta
mode: jump
chart: "| C | F | G |"
backing: {style: swing, bass: walking}
```
''', '4 compassos ou mais');
      await refused('''
```zywny-exercise
id: tarde
type: follow-form
title: Tarde
mode: jump
chart: "| C | % | % | F |"
backing: {style: swing, bass: walking}
```
''', 'mude logo depois do 1');
    });

    test('pass.form com valor, tipo e exercício errados', () async {
      for (final value in ['0', '101', 'sim']) {
        final result = await _read(_jump('pass: {form: $value}'));
        expect(result.issues, isNotEmpty, reason: value);
      }
      await refused('''
```zywny-exercise
id: onde
type: follow-form
title: Onde
mode: where
chart: {progression: blues-12, key: F}
pass: {form: 100}
```
''', '`form` não vale com `mode: where`');
    });
  });
}
