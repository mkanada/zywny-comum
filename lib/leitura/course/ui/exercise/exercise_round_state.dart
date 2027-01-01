// BL30b: o estado da rodada da tela do exercício (`ExerciseRoundCubit`): o número
// da rodada, se carrega, se toca, o resultado e o veredito, o histórico e o que
// a tela mostra no lugar da partitura. O que só o curso mostra (a pergunta, a
// grade) vai no `extra`; quem é do curso o preenche (`course_round_extra.dart`).
// Os objetos que movem a rodada (o executor, o player, a vista) ficam no Cubit,
// fora do estado.

import 'package:zywny_bloc/zywny_bloc.dart';

import 'package:zywny_comum/leitura/course/exercise/course_use.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';

/// A marca de "não mexer" nos campos anuláveis do `copyWith` (o `null` também é
/// um valor: uma rodada limpa o resultado com ele).
const Object _manter = Object();

/// O que uma rodada traz além da partitura. A base não conhece perguntas nem
/// grades: quem precisa delas (o curso) estende esta classe.
abstract class RoundExtra extends Equatable {
  const RoundExtra();
}

/// A rodada sem extra: a de partitura.
class NoRoundExtra extends RoundExtra {
  const NoRoundExtra();

  @override
  List<Object?> get props => [];
}

/// O que a tela da rodada mostra. Imutável: cada mudança é um estado novo.
class ExerciseRoundState extends Equatable {
  const ExerciseRoundState({
    this.roundNumber = 0,
    this.loading = true,
    this.error,
    this.running = false,
    this.result,
    this.verdict,
    this.errors,
    this.previousBest,
    this.repeating = false,
    this.startedRound = false,
    this.history = const [],
    this.courseUse,
    this.extra = const NoRoundExtra(),
    this.serial = 0,
  });

  /// A rodada mostrada (sobe a cada uma montada, e o aluno virtual a repõe).
  final int roundNumber;

  /// A rodada está sendo montada.
  final bool loading;

  /// A mensagem que vai no lugar da partitura (`null` sem erro).
  final String? error;

  /// A rodada está tocando (pode estar pausada: ver `ExerciseRoundCubit.playing`).
  final bool running;

  /// O resultado da última rodada que acabou (`null` antes do fim).
  final RoundResult? result;

  /// O veredito do passe depois dessa rodada.
  final PassVerdict? verdict;

  /// As teclas erradas da rodada que acabou (`null` nas perguntas).
  final int? errors;

  /// O melhor percentual guardado antes da rodada, para o painel comparar.
  final int? previousBest;

  /// A rodada que se monta é a repetição da anterior (depois de ouvir).
  final bool repeating;

  /// A tela já pode montar rodadas (com o teclado, ou sem exigi-lo).
  final bool startedRound;

  /// As rodadas que contam para o passe deste exercício.
  final List<RoundResult> history;

  /// O texto "Use este exercício" da rodada na tela (issue 4); `null` se a origem
  /// não tem equivalente no curso.
  final CourseUse? courseUse;

  /// O que a rodada mostra além da partitura (a pergunta, a grade, no curso).
  final RoundExtra extra;

  /// Sobe a cada mudança que não mexe nos campos acima (pausa, aluno virtual):
  /// é o que faz a tela redesenhar.
  final int serial;

  /// Copia o estado. Os campos anuláveis aceitam `null` de propósito: quem não é
  /// passado fica como está.
  ExerciseRoundState copyWith({
    int? roundNumber,
    bool? loading,
    Object? error = _manter,
    bool? running,
    Object? result = _manter,
    Object? verdict = _manter,
    Object? errors = _manter,
    Object? previousBest = _manter,
    bool? repeating,
    bool? startedRound,
    List<RoundResult>? history,
    Object? courseUse = _manter,
    RoundExtra? extra,
    int? serial,
  }) => ExerciseRoundState(
    roundNumber: roundNumber ?? this.roundNumber,
    loading: loading ?? this.loading,
    error: identical(error, _manter) ? this.error : error as String?,
    running: running ?? this.running,
    result: identical(result, _manter) ? this.result : result as RoundResult?,
    verdict: identical(verdict, _manter)
        ? this.verdict
        : verdict as PassVerdict?,
    errors: identical(errors, _manter) ? this.errors : errors as int?,
    previousBest: identical(previousBest, _manter)
        ? this.previousBest
        : previousBest as int?,
    repeating: repeating ?? this.repeating,
    startedRound: startedRound ?? this.startedRound,
    history: history ?? this.history,
    courseUse: identical(courseUse, _manter)
        ? this.courseUse
        : courseUse as CourseUse?,
    extra: extra ?? this.extra,
    serial: serial ?? this.serial,
  );

  @override
  List<Object?> get props => [
    roundNumber,
    loading,
    error,
    running,
    result,
    verdict,
    errors,
    previousBest,
    repeating,
    startedRound,
    history,
    courseUse,
    extra,
    serial,
  ];
}
