// TC13, docs/plano/TC13-relatorio-detalhado-do-aluno.md: o detalhe de uma rodada que a tela do
// exercício entrega ao sink, além do relatório (`ExerciseRoundReport`). Leva o que o relatório
// do aluno e o do professor mostram: os vereditos de cada nota, as voltas da escada, os
// rótulos dos compassos, as notas do app, o eco e a partitura (os bytes, que a rotina
// compacta). Dado puro, como o relatório: `lib/rotina/` o lê sem trazer Flutter.
// `exercise_time_sink.dart` reexporta a classe.

import 'dart:typed_data';

import 'package:zywny_comum/leitura/rotina/rotina_rodada.dart';

import '../score_round.dart';

/// O detalhe de uma rodada que acabou ou foi interrompida. A tela o monta e o entrega ao sink
/// pelo `roundRecorded`, antes do `roundFinished` da mesma rodada.
class ExerciseRoundDetail {
  const ExerciseRoundDetail({
    required this.treino,
    required this.exercicio,
    required this.resultado,
    required this.parcial,
    required this.interrompida,
    required this.partitura,
    this.vereditos = const [],
    this.voltas = const [],
    this.rotulos = const {},
    this.notasDoApp = const [],
    this.eco = const [],
    this.aprovada,
  });

  /// O treino, como no relatório (`null` fora dele).
  final String? treino;

  /// O id da fonte do exercício, como no relatório.
  final String exercicio;

  /// O resultado da rodada; `null` quando ela foi interrompida.
  final RoundResult? resultado;

  /// Se a rodada acabou antes do fim previsto (parcial).
  final bool parcial;

  /// Se o aluno saiu no meio da rodada.
  final bool interrompida;

  /// A partitura da rodada: os bytes (que a rotina compacta), o nome do arquivo, a
  /// transposição e se a rodada saiu com ids estáveis. `null` quando não há partitura.
  final ({Uint8List bytes, String fileName, String? transpose, bool stableIds})?
  partitura;

  /// Os vereditos de cada nota da partitura, de todas as tentativas.
  final List<VereditoGravado> vereditos;

  /// As voltas da escada de repetição.
  final List<VoltaGravada> voltas;

  /// O número que a partitura mostra em cada ocorrência de compasso (ocorrência → rótulo).
  final Map<int, String> rotulos;

  /// Os ids das notas que o app tocou (a parte do app, em cinza na rodada).
  final List<String> notasDoApp;

  /// Os trechos do eco (issue 39). Vazio fora da rodada do Eco.
  final List<TrechoDoEco> eco;

  /// Se a rodada cumpriu o `pass` do exercício, como no relatório.
  final bool? aprovada;
}
