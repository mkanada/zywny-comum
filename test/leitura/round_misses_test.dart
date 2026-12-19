// UX01 — o texto do painel do resultado conta as notas que faltaram, não só as
// teclas erradas (a rodada "93% · 15 de 16 de primeira · nenhum erro" não pode
// sair com a rodada sem limpa).
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_round.dart';
import 'package:zywny_comum/leitura/course/exercise/round_misses.dart';

// Uma rodada de tempo real como a `ScoreRoundRunner` a entrega: o `total` é o do
// relatório (as notas da partitura mais as teclas erradas), `notes` o total menos
// as teclas erradas, `errors` as erradas mais as perdidas, e `missed` as perdidas.
RoundResult _timed({
  required int hits,
  required int total,
  required int wrong,
  required int missed,
}) => RoundResult(
  hits: hits,
  total: total,
  notes: total - wrong,
  errors: wrong + missed,
  missed: missed,
);

void main() {
  group('roundErrorsText, a rodada de tempo real (aceite do UX01)', () {
    test('limpa: nenhum erro', () {
      final r = _timed(hits: 16, total: 16, wrong: 0, missed: 0);
      expect(roundErrorsText(result: r, wrongKeys: 0), 'nenhum erro');
    });

    test('1 tecla errada, sem nota faltando', () {
      final r = _timed(hits: 15, total: 16, wrong: 1, missed: 0);
      expect(roundErrorsText(result: r, wrongKeys: 1), '1 erro');
    });

    test('1 nota não tocada, sem tecla errada: não diz "nenhum erro"', () {
      final r = _timed(hits: 15, total: 16, wrong: 0, missed: 1);
      // O painel antigo leria wrongKeys = 0 e diria "nenhum erro".
      final text = roundErrorsText(result: r, wrongKeys: 0);
      expect(text, '1 nota não tocada');
      expect(text, isNot(contains('nenhum erro')));
    });

    test('nada tocado: nenhuma nota tocada', () {
      final r = _timed(hits: 0, total: 16, wrong: 0, missed: 16);
      final text = roundErrorsText(result: r, wrongKeys: 0);
      expect(text, 'nenhuma nota tocada');
      expect(text, isNot(contains('nenhum erro')));
    });

    test('erro e notas não tocadas juntos', () {
      final r = _timed(hits: 13, total: 16, wrong: 1, missed: 2);
      expect(
        roundErrorsText(result: r, wrongKeys: 1),
        '1 erro · 2 notas não tocadas',
      );
    });

    test('nota tocada fora do tempo: não é erro, mas não é limpa', () {
      const r = RoundResult(hits: 15, total: 16, notes: 16, errors: 0);
      final text = roundErrorsText(result: r, wrongKeys: 0);
      expect(text, '1 nota fora do tempo');
      expect(text, isNot(contains('nenhum erro')));
    });

    test('a conta do tempo real vale mesmo sem a das teclas erradas', () {
      final r = _timed(hits: 15, total: 16, wrong: 0, missed: 1);
      expect(roundErrorsText(result: r), '1 nota não tocada');
    });

    test('nada para contar: sem nota avaliada, sem erro', () {
      final r = _timed(hits: 0, total: 0, wrong: 0, missed: 0);
      expect(roundErrorsText(result: r, wrongKeys: 0), 'nenhum erro');
    });
  });

  test('sem a conta das perdidas, o erro conta como tecla errada', () {
    const r = RoundResult(hits: 15, total: 16, notes: 15, errors: 1);
    expect(roundErrorsText(result: r), '1 erro');
  });

  group('roundErrorsText, fora do tempo real', () {
    test('perguntas (sem teclas erradas nem conta): nada a dizer', () {
      const r = RoundResult(hits: 2, total: 3);
      expect(roundErrorsText(result: r), isNull);
    });

    test('modo espera: as teclas erradas, como antes', () {
      const limpa = RoundResult(hits: 4, total: 4);
      expect(roundErrorsText(result: limpa, wrongKeys: 0), 'nenhum erro');
      expect(roundErrorsText(result: limpa, wrongKeys: 2), '2 erros');
      const fora = RoundResult(hits: 3, total: 4);
      expect(roundErrorsText(result: fora, wrongKeys: 0), 'com erro');
    });
  });

  group('roundMissCause (o veredito diz a causa)', () {
    test('a nota que faltou', () {
      final r = _timed(hits: 15, total: 16, wrong: 0, missed: 1);
      expect(roundMissCause(r), 'faltou 1 nota');
      expect(
        roundNotCountedWhy(r),
        'faltou 1 nota: a rodada não conta para subir',
      );
    });

    test('mais de uma nota que faltou', () {
      final r = _timed(hits: 14, total: 16, wrong: 0, missed: 2);
      expect(roundMissCause(r), 'faltaram 2 notas');
    });

    test('a nota fora do tempo', () {
      const r = RoundResult(hits: 15, total: 16, notes: 16, errors: 0);
      expect(roundMissCause(r), '1 nota fora do tempo');
    });

    test('tecla errada: o "com erro" de sempre', () {
      final r = _timed(hits: 15, total: 16, wrong: 1, missed: 0);
      expect(roundMissCause(r), isNull);
      expect(roundNotCountedWhy(r), 'com erro: a rodada não conta para subir');
    });

    test('limpa, ou sem a conta do tempo real: sem causa', () {
      final limpa = _timed(hits: 16, total: 16, wrong: 0, missed: 0);
      expect(roundMissCause(limpa), isNull);
      const pergunta = RoundResult(hits: 2, total: 3);
      expect(roundMissCause(pergunta), isNull);
    });
  });
}
