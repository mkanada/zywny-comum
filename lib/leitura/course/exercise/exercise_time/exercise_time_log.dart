// O registro onde a visita de um exercício põe os totais (TC07). O aprendizado grava
// no `ExerciseTimeCubit` (os minutos do aparelho e, com conta, a cópia da conta); o app
// do aluno põe os totais no progresso da rotina do item, sem tocar nos minutos do
// aprendizado. A visita só conhece esta interface. Dart puro.

import 'training_session.dart';

/// Quem guarda os totais de uma visita (o tempo na tela e o tocando).
abstract interface class ExerciseTimeLog {
  /// Põe os totais atuais na entrada [sessao] (a visita já a atualizou em
  /// `naTela` e `tocando`). [terminou] marca a saída da tela.
  void update(
    TrainingSession sessao, {
    required int naTela,
    required int tocando,
    bool terminou = false,
  });
}
