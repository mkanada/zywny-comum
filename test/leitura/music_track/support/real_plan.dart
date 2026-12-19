// LP13: o plano de uma música lido pelo Verovio de verdade, como o catálogo (LP08)
// faz: a original sem transpor (para o tom), a transposta com a semente de ids
// (para medir) e o documento renderizado (para a numeração da rodada). Os três
// passam pelo mesmo caminho do app nativo (`readMusicBytes`, `renderBytes`).
import 'dart:io';
import 'dart:typed_data';

import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/leitura/course/score/lesson_score.dart';
import 'package:zywny_comum/leitura/music_reading/music_key.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_song_plan.dart';
import 'package:zywny_comum/leitura/music_reading/music_summary.dart';
import 'package:zywny_comum/leitura/music_reading/music_verovio.dart';
import 'package:zywny_comum/leitura/music_track/music_logical_measures.dart';

import '../../support/render_helper.dart';

/// O plano de [musicxml] lido pelo Verovio de verdade, mais a transposição (o
/// texto que a rodada leva, `ScoreRound.transpose`) e o modo (lá menor ou dó
/// maior, para o nome do tom). O arquivo pode ser `.musicxml` ou `.mxl`: quem o
/// abre é o Verovio. Com [transposed] falso (LP24.3, a camada `original`), o
/// plano é o da leitura e do desenho **sem** a transposição (os ids da rodada
/// sem `transpose`); a transposição devolvida continua a do medidor.
Future<({MusicSongPlan plan, String transpose, bool minor})> realPlan(
  File musicxml, {
  bool transposed = true,
}) async {
  final bytes = Uint8List.fromList(musicxml.readAsBytesSync());
  final name = musicxml.uri.pathSegments.last;

  final original = await _read(bytes, name, {'xmlIdSeed': 1});
  final read = readMusic(original);
  final parts = musicParts(read.piece);
  final minor = musicKeyOf(read.piece, parts).minor;
  final transpose = musicTranspositionOfMusic(original).verovio;

  final options = <String, Object>{
    'xmlIdSeed': 1,
    if (transposed) 'transpose': transpose,
  };
  final measured = transposed ? await _read(bytes, name, options) : original;

  // A numeração da rodada: o mesmo layout que o catálogo usa (`_logicalOf`),
  // para o número do compasso bater com o da rodada desenhada.
  final layout = lessonScoreLayout(kDefaultPaperWidthPx);
  final doc = await renderBytes(
    bytes,
    name,
    pageWidth: layout.pageWidth,
    pageHeight: layout.pageHeight,
    options: {...layout.options, ...options},
  );
  final plan = musicSongPlan(
    source: measured,
    logicalOf: logicalMeasureNumbers(ScoreTimeline(doc)),
  );
  if (plan == null) throw StateError('$name não tem plano');
  return (plan: plan, transpose: transpose, minor: minor);
}

/// O retrato do Verovio de [bytes] com [options], como `SnapshotMusicVerovio`.
Future<MusicVerovio> _read(
  Uint8List bytes,
  String name,
  Map<String, Object> options,
) async {
  final result = await readMusicBytes(bytes, name, options: options);
  return SnapshotMusicVerovio.fromJson(result.json);
}
