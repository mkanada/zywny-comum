// A medida numera os compassos pelo JSON da leitura transposta
// (`logicalMeasureNumbersOfBridge`), sem desenhar a música de novo. O número tem
// de ser o do documento desenhado (`logicalMeasureNumbers`), o que a rodada usa:
// casas, anacruse e repetições incluídas (as partituras do medidor).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/leitura/course/score/lesson_score.dart';
import 'package:zywny_comum/leitura/music_reading/music_verovio.dart';
import 'package:zywny_comum/leitura/music_track/music_logical_measures.dart';

import '../music_reading/music_support.dart';
import '../support/render_helper.dart';

void main() {
  test('a numeração pelo JSON da leitura é a do documento desenhado', () async {
    final layout = lessonScoreLayout(kDefaultPaperWidthPx);
    final files = Directory('$musicFixtures/src')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.musicxml'))
        .toList();
    expect(files, isNotEmpty);
    for (final file in files) {
      final name = file.uri.pathSegments.last;
      final bytes = Uint8List.fromList(file.readAsBytesSync());
      for (final transpose in ['0', '-2']) {
        final options = <String, Object>{
          'xmlIdSeed': 1,
          'transpose': transpose,
        };
        final read = await readMusicBytes(bytes, name, options: options);
        final snapshot = SnapshotMusicVerovio.fromJson(read.json);
        final doc = await renderBytes(
          bytes,
          name,
          pageWidth: layout.pageWidth,
          pageHeight: layout.pageHeight,
          options: {...layout.options, ...options},
        );
        final drawn = logicalMeasureNumbers(ScoreTimeline(doc));
        final fromBridge = logicalMeasureNumbersOfBridge(snapshot.bridge());
        expect(fromBridge, drawn, reason: '$name transpose $transpose');
        expect(drawn, isNotEmpty, reason: name);
      }
    }
  }, skip: musicVerovioSkip);
}
