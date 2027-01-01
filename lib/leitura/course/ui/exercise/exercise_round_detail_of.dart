// TC13, docs/plano/TC13-relatorio-detalhado-do-aluno.md: a montagem do detalhe de uma rodada
// (`ExerciseRoundDetail`) a partir do executor da tela. Função pura: lê o executor e o
// registro da rodada (`PracticeCubit.verdictLog` e `rungLog`, que nunca são cortados) e não
// muda nada nele. A partitura sai como bytes guardados; nenhuma nota é lida do MusicXML, e as
// alturas e os ids vêm do que o executor já decidiu.

import 'package:zywny_comum/practice/practice_verdict_kind.dart';
import 'package:zywny_comum/practice/round_log.dart';

import 'package:zywny_comum/leitura/course/exercise/echo_plan.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_round_detail.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';

import 'package:zywny_comum/leitura/rotina/rotina_rodada.dart';

import '../exercise_source.dart';

/// O detalhe da rodada que o executor [runner] tocou. Sem executor carregado (perguntas, a
/// grade, uma tela que ainda não montou a partitura), leva só o treino, o exercício, o
/// resultado e os flags, e a partitura fica `null`.
///
/// Os flags saem do [resultado]: a rodada interrompida não tem resultado (`null`), e a
/// parcial é a que o próprio resultado diz (`RoundResult.partial`). O treino, o
/// exercício e se a rodada passou saem da [fonte].
ExerciseRoundDetail detalheDaRodada({
  required ScoreRoundRunner? runner,
  required ExerciseSource fonte,
  RoundResult? resultado,
}) {
  final treino = fonte.trainingId;
  final exercicio = fonte.id;
  final aprovada = resultado == null ? null : fonte.aprovada(resultado);
  final interrompida = resultado == null;
  final parcial = resultado?.partial ?? false;
  final executor = runner != null && runner.isLoaded ? runner : null;
  if (executor == null) {
    return ExerciseRoundDetail(
      treino: treino,
      exercicio: exercicio,
      resultado: resultado,
      parcial: parcial,
      interrompida: interrompida,
      partitura: null,
      aprovada: aprovada,
    );
  }
  final round = executor.round;
  final vereditos = _vereditosDe(executor.practice.verdictLog);
  final voltas = _voltasDe(executor.practice.rungLog);
  return ExerciseRoundDetail(
    treino: treino,
    exercicio: exercicio,
    resultado: resultado,
    parcial: parcial,
    interrompida: interrompida,
    partitura: (
      bytes: round.bytes,
      fileName: round.fileName,
      transpose: round.transpose,
      stableIds: round.stableIds,
    ),
    vereditos: vereditos,
    voltas: voltas,
    rotulos: _rotulosDe(executor, vereditos, voltas),
    notasDoApp: round.appNotes.toList(),
    eco: _trechosDoEco(round.echo),
    aprovada: aprovada,
  );
}

/// Os vereditos do registro, na ordem em que aconteceram, até o teto da gravação.
List<VereditoGravado> _vereditosDe(List<LoggedVerdict> registro) => [
  for (final veredito in registro.take(kLimiteDeVereditos))
    VereditoGravado(
      tipo: _tipoDe(veredito.kind),
      // Quem faltou não tem altura que soou (`VereditoGravado.altura`).
      altura: veredito.kind == PracticeVerdictKind.missed ? 0 : veredito.pitch,
      deltaMs: veredito.deltaMs.round(),
      ms: veredito.ms.round(),
      compasso: veredito.measureIndex,
      tentativa: veredito.attempt,
      id: veredito.eventId,
      alvos: veredito.targetIds,
    ),
];

/// As voltas da escada, na ordem em que começaram.
List<VoltaGravada> _voltasDe(List<LoggedRung> registro) => [
  for (final degrau in registro)
    VoltaGravada(
      compasso: degrau.measure,
      primeiro: degrau.first,
      ultimo: degrau.last,
      tentativa: degrau.attempt,
      degrau: degrau.rungIndex,
      degraus: degrau.rungCount,
      andamento: degrau.speed,
    ),
];

/// O número que a partitura mostra em cada compasso que o detalhe cita (os dos vereditos e
/// os do trecho de cada volta). Sem número, a posição do compasso a partir de 1.
Map<int, String> _rotulosDe(
  ScoreRoundRunner runner,
  List<VereditoGravado> vereditos,
  List<VoltaGravada> voltas,
) {
  final compassos = {
    for (final veredito in vereditos) veredito.compasso,
    for (final volta in voltas) ...[
      volta.compasso,
      volta.primeiro,
      volta.ultimo,
    ],
  };
  return {
    for (final compasso in compassos)
      compasso: runner.measureLabelOf(compasso) ?? '${compasso + 1}',
  };
}

/// Os trechos do eco da rodada (issue 39): os compassos de ouça e de toque, pela ocorrência.
List<TrechoDoEco> _trechosDoEco(EchoPlan? eco) => [
  for (final trecho in eco?.chunks ?? const <EchoChunk>[])
    TrechoDoEco(ouca: trecho.calls, toque: trecho.answers),
];

TipoDeVeredito _tipoDe(PracticeVerdictKind tipo) => switch (tipo) {
  PracticeVerdictKind.correct => TipoDeVeredito.certa,
  PracticeVerdictKind.wrong => TipoDeVeredito.errada,
  PracticeVerdictKind.missed => TipoDeVeredito.faltou,
  PracticeVerdictKind.early => TipoDeVeredito.adiantada,
  PracticeVerdictKind.late => TipoDeVeredito.atrasada,
};
