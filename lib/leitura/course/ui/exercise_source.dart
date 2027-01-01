import 'dart:math';

import 'package:flutter/widgets.dart' show BuildContext;
import 'package:zywny_course_format/course_model.dart' show PassCriteria;

import 'package:zywny_comum/leitura/course/exercise/course_use.dart';
import 'package:zywny_comum/leitura/course/exercise/pass_check.dart'
    show PassVerdict;
import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

/// De onde a tela de exercício tira as rodadas e o que conta como passagem:
/// a lição do curso (`CourseExerciseSource`), os treinos na escada (a
/// leitura, o "só ouvido" e os acordes), a prévia de um passo à frente e o
/// nivelamento. Os membros com corpo têm o valor da maioria das fontes; cada
/// fonte troca só o que é dela.
abstract class ExerciseSource {
  /// O título da barra da tela.
  String get title;

  /// Identifica o exercício (a tela usa para guardar o que já mostrou).
  String get id;

  /// O treino a que o exercício pertence ("leitura", "acordes"…). `null` nos
  /// cursos e na prévia: só a entrada nos exercícios de treino é gravada.
  String? get trainingId => null;

  /// A meta do exercício, em uma linha.
  String get goal;

  /// Andamento inicial (1,0 é o escrito).
  double get startSpeed => 1.0;

  /// Precisa de teclado MIDI (o aviso de conexão depende disso).
  bool get needsMidi;

  /// Sem teclado, a partitura se vê (parada) e só o play pede o teclado. `false`
  /// pede o teclado para tudo (os exercícios do curso, D-LIC-SEM-TECLADO).
  bool get canViewWithoutKeyboard => false;

  /// Só se ouve: a partitura fica parada à vista, o play toca o exemplo (as
  /// duas mãos, sem avaliar) e nada é gravado. É a prévia de um passo à frente.
  bool get listenOnly => false;

  /// Depois de ouvir a rodada (o botão "ouvir"), a mesma rodada volta, parada
  /// à vista, em vez de um sorteio novo. A prévia já faz isso; o treino
  /// integrado também, para o aluno tocar o que acabou de ouvir (T17).
  bool get repeatsAfterListen => false;

  /// O `pass` do exercício: os medidores que ele pede são medidos na rodada
  /// (EX08). Sem ele, nenhum medidor é pedido.
  PassCriteria get pass => const PassCriteria();

  /// Os medidores que a rodada mede só para mostrar no resultado, pelo id: sem
  /// alvo, não reprovam nem marcam compassos (ES00, D-ES-IGUAL).
  Set<String> get shownMeters => const {};

  /// Perguntas (`find-key`, `name-note`…) em vez de partitura.
  bool get isQuestion => false;

  /// A rodada de partitura é em tempo real: o andamento e o metrônomo valem.
  bool get isRealtime;

  /// Sorteia ou monta a próxima rodada. [roundIndex] é a rodada da sessão, de 0
  /// (EX05: o tom do `play-score` depende dela).
  Future<ExerciseRound> nextRound(Random rng, {int roundIndex = 0});

  /// Se [repeatRound] refaz a última rodada igual: a tela então oferece
  /// "Tocar de novo" no resultado.
  bool get canRepeatRound => false;

  /// Refaz a última rodada, com o mesmo conteúdo. Só com [canRepeatRound].
  Future<ExerciseRound> repeatRound() =>
      throw UnsupportedError('$runtimeType não repete rodadas.');

  /// O veredito depois da última rodada de [history].
  PassVerdict verdict(List<RoundResult> history);

  /// Se a rodada [result] cumpre sozinha o `pass` do exercício do curso (sem a conta das
  /// rodadas seguidas); `null` nos treinos, que têm a regra da trilha.
  bool? aprovada(RoundResult result) => null;

  /// Melhor % guardado antes da rodada atual, para o painel comparar; `null`
  /// onde o progresso é por passo, e não por rodada.
  int? get bestPercent => null;

  /// Guarda o resultado da rodada.
  Future<void> recordRound(RoundResult result);

  /// A rodada que acabou de terminar emenda na próxima, sem painel.
  bool get chainsNextRound => false;

  /// A linha da escada de andamento (EX22: "♩ 72 → meta 96"); `null` quando o
  /// exercício não tem escada, e então o andamento é o da barra.
  String? get tempoLine => null;

  /// O texto do botão que pede a próxima rodada no painel.
  String get nextRoundLabel => 'Outra rodada';

  /// Quantas rodadas o exercício pede (o `pass.rounds`), para a legenda "rodada
  /// 2 de 4" de uma rodada transposta (EX05); `null` quando não se diz.
  int? get roundsPlanned => null;

  /// O texto do botão que sai do exercício, no painel do resultado.
  String get backLabel => 'Voltar';

  /// O que o botão "Use este exercício" mostra para a rodada [round] (issue 4):
  /// o bloco que o professor cola na lição e os arquivos que ele cita. `null`
  /// quando a origem não tem equivalente no curso (a prévia, o nivelamento) e
  /// o botão não aparece.
  CourseUse? courseUseOf(ExerciseRound round) => null;

  /// A linha "Para a próxima" do resumo de uma passagem completa (EX22, Pike 26):
  /// o pior compasso e o andamento em que ele saiu limpo numa parte. `null` onde
  /// o exercício não tem partes do reforço.
  String? startLineOf(RoundResult result) => null;

  /// A festa que a rodada que acabou de ser gravada (`recordRound`) merece, se
  /// merece (a camada da música feita: o parabéns e a pergunta do que vem agora).
  /// A tela de exercício a chama depois de mostrar o resultado e faz o que ela
  /// devolve. Sem festa, o painel segue como sempre.
  Future<ExerciseAfter> celebrate(BuildContext context) async =>
      ExerciseAfter.panel;
}

/// O que a tela de exercício faz depois da festa ([ExerciseSource.celebrate]).
enum ExerciseAfter {
  /// Fica no painel do resultado.
  panel,

  /// Começa a próxima rodada na hora.
  nextRound,

  /// Sai da tela do exercício.
  exit,
}
