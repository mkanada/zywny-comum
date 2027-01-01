// Os tipos dos leitores que pedem ao Verovio o que a rodada precisa de uma
// partitura escrita (a contagem de compassos, EX22; a armadura e a extensão,
// EX05; a melodia do autor, JZ02), sem Flutter. O validador de linha de comando
// (`tool/verovio_render.dart`, do zywny-aprendizado) importa este arquivo, e
// `score_measures.dart` também os usa. Quem lê é o Verovio: ver
// `writtenMeasureCounterOf` e `writtenKeyReaderOf`, em `score_measures.dart`.
import 'dart:typed_data';

import 'package:zywny_music/melody.dart';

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

/// Lê a melodia de uma partitura do autor (as notas, os compassos, a armadura,
/// as cifras e as marcas `chg`), pelo Verovio. Lança [StateError] se não é uma
/// melodia. Ver `melodyFromVerovio`.
typedef MelodyReader = Future<MelodyScore> Function(
  Uint8List bytes,
  String fileName,
);

/// O leitor de melodia que também recebe as opções do Verovio (`xmlIdSeed`,
/// `transpose`, as mesmas do desenho). Um leitor só de dois argumentos continua
/// valendo para ler no tom escrito; a transposição pede este.
typedef MelodyOptionsReader = Future<MelodyScore> Function(
  Uint8List bytes,
  String fileName, [
  Map<String, Object> options,
]);
