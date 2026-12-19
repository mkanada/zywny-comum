import 'package:meta/meta.dart';

import 'exercise_round.dart';

// UX01 — o painel do resultado e o veredito contam as notas que faltaram, não só
// as teclas erradas. Puro (sem Flutter): o painel e os vereditos da leitura, do
// nivelamento, do Eco e da trilha integrada usam o mesmo texto.

/// As notas de uma rodada de tempo real, contadas como a avaliação as conta.
@immutable
class TimedMisses {
  const TimedMisses({
    required this.total,
    required this.hits,
    required this.wrong,
    required this.missed,
    required this.late,
  });

  /// As notas avaliadas (`RoundResult.total`).
  final int total;

  /// As acertadas de primeira (`RoundResult.hits`).
  final int hits;

  /// Teclas erradas (a nota que soou e não era a esperada).
  final int wrong;

  /// Notas perdidas: não tocadas no tempo, nem dentro da janela.
  final int missed;

  /// Notas tocadas fora do tempo, dentro da janela: não são erro, mas também
  /// não são acerto.
  final int late;

  /// Notas que o aluno tocou (a perdida não entra).
  int get played => total - missed;
}

/// A conta das notas da rodada [result], ou `null` quando ela não é de tempo real
/// (perguntas, modo espera). Só o tempo real traz `notes`, `errors` e `missed`
/// (ver `ScoreRoundRunner._finish`). No tempo real o `total` é o do relatório
/// (`StageResult.fromReport`): as notas da partitura **mais** as teclas erradas;
/// `notes` são só as notas da partitura, `errors` as erradas mais as perdidas, e
/// `missed` as perdidas. Sem `missed`, todo erro conta como tecla errada (nunca sai "nenhum
/// erro" de uma rodada com erro).
TimedMisses? timedMissesOf(RoundResult result) {
  final notes = result.notes;
  final errors = result.errors;
  if (notes == null || errors == null) return null;
  final missed = (result.missed ?? 0).clamp(0, errors);
  final wrong = errors - missed;
  final late = _atLeastZero(result.total - result.hits - wrong - missed);
  return TimedMisses(
    total: result.total,
    hits: result.hits,
    wrong: wrong,
    missed: missed,
    late: late,
  );
}

/// O que o painel de resultado diz sobre os erros da rodada, em português:
/// "nenhum erro", "1 erro · 2 notas não tocadas", "nenhuma nota tocada"…
///
/// Com a conta de tempo real ([timedMissesOf]), conta também as notas que
/// faltaram e as tocadas fora do tempo: "nenhum erro" só sai numa rodada sem
/// erro e sem nota faltando. [wrongKeys] são as teclas erradas do runner; sem a
/// conta de tempo real (modo espera), é o que o painel tem. `null` quando a
/// rodada não tem erro para contar (perguntas): o painel não diz nada.
String? roundErrorsText({required RoundResult result, int? wrongKeys}) {
  final m = timedMissesOf(result);
  if (m == null) {
    if (wrongKeys == null) return null;
    if (wrongKeys > 0) return _plural(wrongKeys, '1 erro', '$wrongKeys erros');
    // Modo espera: "de primeira" abaixo do feito sem tecla errada não diz "nenhum
    // erro", que seria mentira.
    return result.hits < result.total ? 'com erro' : 'nenhum erro';
  }
  if (m.total > 0 && m.played == 0) return 'nenhuma nota tocada';
  final parts = [
    if (m.wrong > 0) _plural(m.wrong, '1 erro', '${m.wrong} erros'),
    if (m.missed > 0)
      _plural(m.missed, '1 nota não tocada', '${m.missed} notas não tocadas'),
    if (m.late > 0)
      _plural(m.late, '1 nota fora do tempo', '${m.late} notas fora do tempo'),
  ];
  if (parts.isNotEmpty) return parts.join(' · ');
  return m.hits < m.total ? 'com erro' : 'nenhum erro';
}

/// O motivo da rodada que não conta, quando é uma nota que faltou ("faltou 1
/// nota") ou tocada fora do tempo ("1 nota fora do tempo"); `null` quando há
/// tecla errada (o "com erro" de sempre), quando não há nada a dizer e fora do
/// tempo real.
String? roundMissCause(RoundResult result) {
  final m = timedMissesOf(result);
  if (m == null || m.wrong > 0) return null;
  if (m.missed > 0) {
    return m.missed == 1 ? 'faltou 1 nota' : 'faltaram ${m.missed} notas';
  }
  if (m.late > 0) {
    return m.late == 1
        ? '1 nota fora do tempo'
        : '${m.late} notas fora do tempo';
  }
  return null;
}

/// A frase do veredito quando a rodada não conta pela regra de sempre (sem erro
/// nenhum): a causa de [roundMissCause], ou "com erro".
String roundNotCountedWhy(RoundResult result) =>
    '${roundMissCause(result) ?? 'com erro'}: a rodada não conta para subir';

String _plural(int n, String one, String many) => n == 1 ? one : many;

int _atLeastZero(int n) => n < 0 ? 0 : n;
