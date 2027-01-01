// TC02, parte 2 e TC05: o relatório que a tela entrega ao fim de cada rodada que
// conta. É um dado puro (sem o `midi_input_service`, que traz o Flutter), para que
// a rotina (`lib/rotina/`) o leia sem trazer Flutter. `exercise_time_sink.dart`
// reexporta a classe.

import '../score_round.dart';

/// O que a rodada entrega ao fim: o exercício (o treino e o id da fonte, que numa
/// trilha é o passo) e o resultado (acertos, erros, compassos com erro).
class ExerciseRoundReport {
  const ExerciseRoundReport({
    required this.treino,
    required this.exercicio,
    required this.resultado,
    this.errosPorCompasso = const {},
    this.aprovada,
  });

  /// O treino (o `SightTrack` e os outros ids de treino), ou `null` fora deles.
  final String? treino;

  /// O id da fonte do exercício (`ExerciseSource.id`).
  final String exercicio;

  /// O resultado da rodada (`RoundResult`).
  final RoundResult resultado;

  /// Os erros de cada compasso com erro, pelo número que a partitura mostra (o `n`
  /// do Verovio, ou a posição do compasso na rodada quando ela não tem o número).
  /// Vazio sem erro. TC08: o relatório do professor mostra os compassos.
  final Map<String, int> errosPorCompasso;

  /// Se a rodada cumpriu o `pass` do exercício, pelo que a fonte diz
  /// (`ExerciseSource.aprovada`); `null` nos treinos, que têm a regra da trilha.
  final bool? aprovada;
}
