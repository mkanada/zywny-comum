import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_round.dart';
import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';
import 'package:zywny_comum/practice/meter_result.dart';
import 'package:zywny_course_format/course_model.dart';

import 'support/course_helpers.dart';

RoundResult _r(int hits, int total, {double speed = 1.0}) =>
    RoundResult(hits: hits, total: total, speed: speed);

void main() {
  late final playNotes = specFrom('''
id: a
type: play-notes
title: A
notes: {random: C4-G4}
pass: {accuracy: 90, rounds: 3}
''');

  group('RoundResult', () {
    test('porcentagem inteira para baixo; nada a tocar conta 100', () {
      expect(_r(9, 10).percent, 90);
      expect(_r(89, 100).percent, 89);
      expect(_r(17, 19).percent, 89); // 89,47
      expect(_r(0, 0).percent, 100);
      expect(_r(0, 5).percent, 0);
      expect(_r(1, 1).percent, 100);
    });

    test('andamento em % sem erro de binário', () {
      expect(_r(1, 1, speed: 0.75).speedPercent, 75);
      expect(_r(1, 1, speed: 0.7).speedPercent, 70);
      expect(_r(1, 1, speed: 0.29).speedPercent, 29);
      expect(_r(1, 1, speed: 0.999).speedPercent, 99);
    });
  });

  group('limiar de precisão', () {
    test('90% de 90 passa, 89 não', () async {
      final spec = await specFrom(
        'id: a\ntype: play-notes\ntitle: A\nnotes: [C4]\n'
        'pass: {accuracy: 90}',
      );
      expect(PassCheck.roundPasses(spec, _r(90, 100)), isTrue);
      expect(PassCheck.roundPasses(spec, _r(89, 100)), isFalse);
      expect(PassCheck.roundPasses(spec, _r(9, 10)), isTrue);
      expect(PassCheck.roundPasses(spec, _r(17, 19)), isFalse);
      final verdict = PassCheck.evaluate(spec, [_r(89, 100)]);
      expect(verdict.roundPassed, isFalse);
      expect(verdict.exercisePassed, isFalse);
      expect(verdict.reason, '89% de 90%');
    });

    test('o padrão do autor é 90, e 100 exige tudo', () async {
      final padrao = await specFrom(
        'id: a\ntype: play-notes\ntitle: A\nnotes: [C4]',
      );
      expect(PassCheck.roundPasses(padrao, _r(9, 10)), isTrue);
      final perfeito = await specFrom(
        'id: a\ntype: play-notes\ntitle: A\nnotes: [C4]\n'
        'pass: {accuracy: 100}',
      );
      expect(PassCheck.roundPasses(perfeito, _r(11, 12)), isFalse);
      expect(PassCheck.roundPasses(perfeito, _r(12, 12)), isTrue);
    });

    test('total == 0 conta como 100%', () async {
      final spec = await specFrom(
        'id: a\ntype: play-notes\ntitle: A\nnotes: [C4]\n'
        'pass: {accuracy: 100}',
      );
      final verdict = PassCheck.evaluate(spec, [_r(0, 0)]);
      expect(verdict.roundPassed, isTrue);
      expect(verdict.exercisePassed, isTrue);
    });
  });

  group('rodadas seguidas', () {
    test(
      'aprova só na terceira seguida; uma reprovada zera o streak',
      () async {
        final spec = await playNotes;
        final history = <RoundResult>[];
        PassVerdict next(RoundResult r) {
          history.add(r);
          return PassCheck.evaluate(spec, history);
        }

        var v = next(_r(12, 12));
        expect(
          (v.streak, v.exercisePassed, v.reason),
          (1, false, '1 de 3 rodadas seguidas'),
        );
        v = next(_r(12, 12));
        expect(
          (v.streak, v.exercisePassed, v.reason),
          (2, false, '2 de 3 rodadas seguidas'),
        );
        v = next(_r(9, 12)); // 75%: reprova e zera
        expect((v.roundPassed, v.streak, v.exercisePassed), (false, 0, false));
        expect(v.reason, '75% de 90%');
        v = next(_r(12, 12));
        v = next(_r(12, 12));
        expect(v.exercisePassed, isFalse);
        v = next(_r(12, 12));
        expect((v.streak, v.exercisePassed), (3, true));
        expect(v.reason, '3 rodadas seguidas');
      },
    );

    test('histórico vazio', () async {
      final v = PassCheck.evaluate(await playNotes, const []);
      expect((v.roundPassed, v.streak, v.exercisePassed), (false, 0, false));
      expect(v.reason, '0 de 3 rodadas seguidas');
    });

    test('depois de aprovado, o streak continua contando', () async {
      final v = PassCheck.evaluate(await playNotes, [
        for (var i = 0; i < 5; i++) _r(12, 12),
      ]);
      expect((v.streak, v.exercisePassed), (5, true));
    });
  });

  group('andamento (`speed`)', () {
    test('rhythm: exige o andamento, e a razão diz quanto faltou', () async {
      final spec = await specFrom(
        'id: r\ntype: rhythm\ntitle: R\nfigures: [quarter]\n'
        'pass: {accuracy: 85, speed: 100}',
      );
      final slow = PassCheck.evaluate(spec, [_r(10, 10, speed: 0.5)]);
      expect(slow.roundPassed, isFalse);
      expect(slow.reason, 'faltou andamento: 50% de 100%');
      final both = PassCheck.evaluate(spec, [_r(8, 10, speed: 0.5)]);
      expect(both.reason, '80% de 85%; faltou andamento: 50% de 100%');
      expect(
        PassCheck.evaluate(spec, [_r(9, 10, speed: 1.0)]).exercisePassed,
        isTrue,
      );
      expect(PassCheck.roundPasses(spec, _r(10, 10, speed: 1.2)), isTrue);
    });

    test('play-score: só vale em tempo real', () async {
      final wait = await specFrom(
        'id: p\ntype: play-score\ntitle: P\nabc: "X:1\\nK:C\\nCDEF|"\n'
        'mode: wait',
      );
      final realtime = await specFrom(
        'id: p\ntype: play-score\ntitle: P\nabc: "X:1\\nK:C\\nCDEF|"\n'
        'mode: realtime\npass: {speed: 75}',
      );
      // No modo espera o andamento da rodada é irrelevante.
      expect(PassCheck.roundPasses(wait, _r(10, 10, speed: 0.1)), isTrue);
      expect(PassCheck.roundPasses(realtime, _r(10, 10, speed: 0.74)), isFalse);
      expect(PassCheck.roundPasses(realtime, _r(10, 10, speed: 0.75)), isTrue);
    });

    test('play-score com mode: hold: o andamento vale (ND04)', () async {
      final hold = await specFrom(
        'id: p\ntype: play-score\ntitle: P\nabc: "X:1\\nK:C\\nCDEF|"\n'
        'mode: hold\npass: {speed: 75}',
      );
      expect(PassCheck.speedApplies(hold), isTrue);
      expect(PassCheck.roundPasses(hold, _r(10, 10, speed: 0.74)), isFalse);
      expect(PassCheck.roundPasses(hold, _r(10, 10, speed: 0.75)), isTrue);
    });

    test('nos outros tipos o `speed` é ignorado', () async {
      final spec = await playNotes;
      expect(PassCheck.speedApplies(spec), isFalse);
      expect(PassCheck.roundPasses(spec, _r(12, 12, speed: 0.1)), isTrue);
      final choice = await specFrom(
        'id: c\ntype: choice\ntitle: C\nquestion: Q\noptions: [a, b]\n'
        'answer: a',
      );
      expect(PassCheck.speedApplies(choice), isFalse);
    });
  });

  group('medidores (EX08)', () {
    MeterResult meter(
      String id,
      double value, {
      double? target,
      bool? passed,
    }) => MeterResult(
      id: id,
      value: value,
      target: target,
      passed: passed,
      sentence: 'frase',
    );

    RoundResult withMeters(int hits, int total, List<MeterResult> meters) =>
        RoundResult(
          hits: hits,
          total: total,
          meters: {for (final m in meters) m.id: m},
        );

    late final realtimeLegato = specFrom(
      'id: a\ntype: play-score\ntitle: A\nabc: "CDEF|"\nmode: realtime\n'
      'pass: {legato: 85}',
    );

    test(
      'um medidor pedido que reprova não deixa passar, mesmo com a precisão',
      () async {
        final spec = await realtimeLegato;
        final round = withMeters(95, 100, [
          meter('legato', 70, target: 85, passed: false),
        ]);

        expect(PassCheck.roundPasses(spec, round), isFalse);
        final verdict = PassCheck.evaluate(spec, [round]);
        expect(verdict.roundPassed, isFalse);
        expect(verdict.reason, 'legato: 70% de 85%');
      },
    );

    test('sem a chave no pass, o mesmo resultado passa', () async {
      final spec = await specFrom(
        'id: a\ntype: play-score\ntitle: A\nabc: "CDEF|"\nmode: realtime',
      );
      final round = withMeters(95, 100, const []);

      expect(PassCheck.roundPasses(spec, round), isTrue);
    });

    test('um medidor sem dado (NaN, sem reprova) não reprova', () async {
      final spec = await realtimeLegato;
      final round = withMeters(95, 100, [
        meter('legato', double.nan, target: 85),
      ]);

      expect(PassCheck.roundPasses(spec, round), isTrue);
    });

    test('a precisão e o medidor aparecem juntos no motivo', () async {
      final spec = await realtimeLegato;
      final round = withMeters(80, 100, [
        meter('legato', 70, target: 85, passed: false),
      ]);

      expect(
        PassCheck.evaluate(spec, [round]).reason,
        '80% de 90%; legato: 70% de 85%',
      );
    });

    test('o motivo de equilíbrio, acentos, regularidade e swing', () async {
      final balance = await specFrom(
        'id: a\ntype: play-score\ntitle: A\nabc: "CDEF|"\n'
        'pass: {balance: 10}',
      );
      final steady = await specFrom(
        'id: a\ntype: play-score\ntitle: A\nabc: "CDEF|"\nmode: realtime\n'
        'pass: {steadiness: 40, swing: "60-70"}',
      );
      final lowBalance = withMeters(100, 100, [
        meter('balance', 4, target: 10, passed: false),
      ]);
      final late = withMeters(100, 100, [
        meter('steadiness', 55, target: 40, passed: false),
        meter('swing', 45, passed: false),
      ]);

      expect(
        PassCheck.evaluate(balance, [lowBalance]).reason,
        'equilíbrio: a melodia está só 4 mais forte (alvo 10)',
      );
      expect(
        PassCheck.evaluate(steady, [late]).reason,
        'regularidade: desvio de 55 ms (alvo 40)',
      );
    });

    test('o swing passa dentro da faixa e reprova fora dela', () async {
      final spec = await specFrom(
        'id: a\ntype: play-score\ntitle: A\nabc: "CDEF|"\nmode: realtime\n'
        'pass: {swing: "60-70"}',
      );
      final dentro = withMeters(100, 100, [meter('swing', 66, passed: true)]);
      final fora = withMeters(100, 100, [meter('swing', 45, passed: false)]);

      expect(PassCheck.roundPasses(spec, dentro), isTrue);
      expect(
        PassCheck.evaluate(spec, [fora]).reason,
        'swing: 45% fora da faixa 60-70',
      );
    });

    test('meterTargets e requestedMeters: só o que o pass pede', () {
      const pass = PassCriteria(legato: 85, dynamics: true, swing: (60, 70));

      expect(PassCheck.meterTargets(pass), {'legato': 85, 'dynamics': 80});
      expect(PassCheck.requestedMeters(pass), {'legato', 'dynamics', 'swing'});
      expect(PassCheck.requestedMeters(const PassCriteria()), isEmpty);
    });

    test('meterGoals: uma meta por medidor pedido, e nada sem eles', () {
      expect(
        PassCheck.meterGoals(
          const PassCriteria(legato: 85, dynamics: true, swing: (60, 70)),
        ),
        ['legato ≥85%', 'dinâmica ≥80%', 'swing 60-70%'],
      );
      expect(PassCheck.meterGoals(const PassCriteria()), isEmpty);
    });

    test('meterName dá o nome em português', () {
      expect(PassCheck.meterName('dynamics'), 'dinâmica');
      expect(PassCheck.meterName('accents'), 'acentos');
      expect(PassCheck.meterName('choruses'), 'voltas');
    });
  });

  // EX22: o andamento sobe e desce por rodada (Pike 19); o exercício passa na
  // meta, e o `speed` não vale com a escada.
  group('tempo-ladder (EX22)', () {
    late final ladderSpec = specFrom('''
id: escada
type: play-pattern
title: Escada
pattern: scale
scale: major
keys: [G]
octaves: 1
mode: realtime
pass: {accuracy: 90, tempo-ladder: {from: 60, to: 96, step: 4, back: 8}}
''');

    RoundResult at(int bpm, {int hits = 10, int total = 10}) =>
        RoundResult(hits: hits, total: total, tempo: bpm);

    test('3 rodadas limpas a partir de 60, com step 4, dão 72', () async {
      final ladder = (await ladderSpec).pass.tempoLadder!;
      var bpm = ladder.from;
      for (var i = 0; i < 3; i++) {
        bpm = PassCheck.nextTempo(ladder, bpm, passed: true);
      }
      expect(bpm, 72);
    });

    test('uma reprovada volta a 64 (back 8)', () async {
      final ladder = (await ladderSpec).pass.tempoLadder!;
      expect(PassCheck.nextTempo(ladder, 72, passed: false), 64);
    });

    test('nunca desce do começo nem sobe da meta', () async {
      final ladder = (await ladderSpec).pass.tempoLadder!;
      expect(PassCheck.nextTempo(ladder, 62, passed: false), 60);
      expect(PassCheck.nextTempo(ladder, 94, passed: true), 96);
      expect(PassCheck.nextTempo(ladder, 96, passed: true), 96);
    });

    test('a meta em 96 passa o exercício; abaixo dela, não', () async {
      final spec = await ladderSpec;
      expect(PassCheck.evaluate(spec, [at(96)]).exercisePassed, isTrue);
      final below = PassCheck.evaluate(spec, [at(92)]);
      expect(below.exercisePassed, isFalse);
      expect(below.reason, contains('a próxima sai em ♩ 96'));
    });

    test('o andamento do `speed` não vale com a escada', () async {
      expect(PassCheck.speedApplies(await ladderSpec), isFalse);
    });

    test('a rodada reprovada na precisão diz a próxima', () async {
      final spec = await ladderSpec;
      final verdict = PassCheck.evaluate(spec, [at(72, hits: 5)]);
      expect(verdict.roundPassed, isFalse);
      expect(verdict.reason, contains('a próxima sai em ♩ 64'));
    });

    test('um passo parcial não entra no veredito', () async {
      final spec = await ladderSpec;
      final partial = RoundResult(hits: 0, total: 10, partial: true);
      expect(PassCheck.evaluate(spec, [at(96), partial]).streak, 1);
      expect(
        PassCheck.evaluate(spec, [partial]).reason,
        'nenhuma rodada ainda',
      );
    });

    test('o andamento guardado volta para a faixa da escada', () async {
      final ladder = (await ladderSpec).pass.tempoLadder!;
      expect(PassCheck.clampTempo(ladder, 10), 60);
      expect(PassCheck.clampTempo(ladder, 200), 96);
      expect(PassCheck.clampTempo(ladder, 80), 80);
    });
  });
}
