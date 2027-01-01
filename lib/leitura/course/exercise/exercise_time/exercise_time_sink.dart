// TC02, parte 2 (docs/plano/TC00-tres-apps-no-mesmo-repositorio.md, nó 2): a
// interface por onde a tela do exercício entrega para fora o que aconteceu no
// treino. A parte comum não decide quem guarda: o aprendizado grava os minutos no
// aparelho e, com conta e Firestore, manda a cópia para a conta (ver
// `lib/app/aprendizado_exercise_time_sink.dart`); o app do aluno, no TC08, mandará
// o resultado da rodada ao professor. Dart puro: nada de Firestore aqui.

import 'package:zywny_midi/midi_input_service.dart';

import 'exercise_round_detail.dart';
import 'exercise_round_report.dart';

import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_visit.dart';

export 'exercise_round_detail.dart';
export 'exercise_round_report.dart';

/// Para onde a tela do exercício entrega o tempo de treino e o fim das rodadas.
/// A tela recebe uma implementação pelo construtor de `CourseScreenDeps`.
abstract interface class ExerciseTimeSink {
  /// Abre a entrada no exercício [exercicio] do treino [treino] (`null`: o
  /// exercício não é de treino, e não há o que contar). Devolve a visita, que a
  /// tela fecha com `end()` ao sair, ou `null`. Não espera nada: o exercício
  /// começa já. [notes] são as teclas do aparelho, para contar o tempo tocando.
  ExerciseVisit? begin({
    required String? treino,
    required String exercicio,
    required Stream<PlayedNote> notes,
  });

  /// A rodada começou (a tela a chama ao montar uma nova, antes de tocar): o que o
  /// teclado tocar daqui até o fim dela é a execução da rodada (TC08). Não chega
  /// na rodada do aluno virtual.
  void roundStarted();

  /// O fim de uma rodada que conta, já gravada pela fonte (o progresso). A rodada
  /// parcial (um passo que não é o último da cadeia) e a do aluno virtual não
  /// chegam aqui.
  void roundFinished(ExerciseRoundReport relatorio);

  /// A tela grava o detalhe das rodadas (TC13): a rodada sai com ids estáveis, para o
  /// professor repintar a partitura pelos ids.
  bool get gravaRodadas;

  /// O detalhe de toda rodada que acabou ou foi interrompida, também a parcial e a que não
  /// conta, menos a do aluno virtual e o treino dos compassos difíceis da grade
  /// (`repeatWorstChart`, que não é rodada: fica fora do TC13). Chega **antes** do `roundFinished` da mesma rodada, e
  /// a rodada interrompida chega antes do `roundStarted` da seguinte.
  void roundRecorded(ExerciseRoundDetail detalhe);

  /// O que a barra da rodada mostra no lugar do objetivo da fonte (UX21 E13: a meta da
  /// rotina, no app do aluno). `null`: a barra mostra o objetivo da fonte.
  String? get metaDaBarra;
}

/// O nulo: não conta nada. Para a tela que não grava tempo (testes, o roteiro de
/// capturas, a prévia).
class NoExerciseTimeSink implements ExerciseTimeSink {
  const NoExerciseTimeSink();

  @override
  ExerciseVisit? begin({
    required String? treino,
    required String exercicio,
    required Stream<PlayedNote> notes,
  }) => null;

  @override
  void roundStarted() {}

  @override
  void roundFinished(ExerciseRoundReport relatorio) {}

  @override
  bool get gravaRodadas => false;

  @override
  void roundRecorded(ExerciseRoundDetail detalhe) {}

  @override
  String? get metaDaBarra => null;
}
