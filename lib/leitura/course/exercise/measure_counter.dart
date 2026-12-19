// Os tipos dos leitores que pedem ao Verovio o que a rodada precisa de uma
// partitura escrita (a contagem de compassos, EX22; a armadura e a extensão,
// EX05), sem Flutter: o validador de linha de comando importa o
// `exercise_round.dart`, que os usa. Quem lê é o Verovio: ver
// `writtenMeasureCounterOf` e `writtenKeyReaderOf`, em `score_measures.dart`.
import 'dart:typed_data';

import '../score/score_key.dart';

/// Conta os compassos escritos de uma partitura (os bytes e o nome do arquivo,
/// que informa o formato).
typedef WrittenMeasureCounter = Future<int> Function(
  Uint8List bytes,
  String fileName,
);

/// Lê a armadura e as alturas extremas de uma partitura (os bytes e o nome do
/// arquivo), pelo Verovio. Sem nota, a extensão é o dó central.
typedef WrittenKeyReader = Future<WrittenKey> Function(
  Uint8List bytes,
  String fileName,
);
