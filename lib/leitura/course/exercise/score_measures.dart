// O que a rodada precisa de uma partitura escrita, **dado pelo Verovio** (regra
// do projeto: a informação musical de MusicXML ou MEI vem dele, não da leitura
// do texto):
// - quantos compassos ela tem (EX22). A conta é a do próprio executor da rodada
//   (`TrailPath.measureCount`, sobre o `ScoreTimeline` do documento renderizado),
//   então a prática acumulativa e a validação de `measures:` concordam;
// - a armadura e as alturas mais grave e mais aguda (EX05), do contexto de
//   notação do documento (`pitchpos`): a letra, a oitava e a alteração de cada
//   nota, e a armadura vigente;
// - a melodia do autor (JZ02), pelo retrato do `ScoreMusicReader`.

import 'dart:math' show max, min;
import 'dart:typed_data';

import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/render/score_music_reader.dart';
import 'package:zywny_comum/render/score_renderer.dart';
import 'package:zywny_comum/trail/trail_path.dart';

import 'package:zywny_comum/leitura/music_reading/music_verovio_port.dart';

import 'package:zywny_comum/leitura/course/score/lesson_score.dart';
import 'package:zywny_comum/leitura/course/score/score_key.dart';
import 'measure_counter.dart';
import 'melody_verovio.dart';
export 'measure_counter.dart';

Future<VsbDocument> _render(
  ScoreRenderer renderer,
  Uint8List bytes,
  String fileName,
) async {
  final layout = lessonScoreLayout(kDefaultPaperWidthPx);
  final rendered = await renderer.render(
    ScoreRenderRequest(
      source: bytes,
      fileName: fileName,
      pageWidth: layout.pageWidth,
      pageHeight: layout.pageHeight,
      options: layout.options,
    ),
  );
  return rendered.document;
}

/// O contador que renderiza com [renderer] (um por chamada: só a prática
/// acumulativa sem `measures:` o pede).
WrittenMeasureCounter writtenMeasureCounterOf(ScoreRenderer renderer) =>
    (bytes, fileName) async {
      final timeline = ScoreTimeline(await _render(renderer, bytes, fileName));
      if (timeline.measures.isEmpty) return 0;
      return TrailPath.fromTimeline(timeline).measureCount;
    };

/// O leitor de armadura e extensão que renderiza com [renderer] (só o
/// `keys:` e o `cycle:` do `play-score` o pedem).
WrittenKeyReader writtenKeyReaderOf(ScoreRenderer renderer) =>
    (bytes, fileName) async =>
        writtenKeyOfDocument(await _render(renderer, bytes, fileName));

/// O leitor da melodia do autor com [reader] (o `harmonize` com `file` e o
/// `play-lead-sheet`). A semente dos ids é a do desenho (`xmlIdSeed: 1`), para
/// o destaque achar a nota na partitura da tela. As [options] extras vão ao
/// Verovio, como o `transpose:` do desenho (JZ28).
MelodyOptionsReader melodyReaderOf(ScoreMusicReader reader) =>
    (bytes, fileName, [Map<String, Object> options = const {}]) async {
      final snapshot = await reader.read(
        bytes,
        fileName: fileName,
        options: {'xmlIdSeed': 1, ...options},
      );
      return melodyFromVerovio(SnapshotMusicVerovio.fromJson(snapshot.json));
    };

/// A armadura e a extensão do [document] que o Verovio deu: a armadura vigente
/// da primeira nota (soma das alterações da armadura, `PitchEvent.key`) e, de
/// cada nota, a altura MIDI escrita (oitava, letra e alteração). Sem nota, a
/// armadura é a de dó maior e a extensão, o dó central.
WrittenKey writtenKeyOfDocument(VsbDocument document) {
  var fifths = 0;
  var found = false;
  final midis = <int>[];
  final events = document.pitchPos?.events ?? const <String, PitchEvent>{};
  for (final event in events.values) {
    final letter = event.pname;
    final octave = event.octave;
    if (!event.isNote || letter == null || octave == null) continue;
    if (!found) {
      fifths = event.key.values.fold(0, (sum, alter) => sum + alter);
      found = true;
    }
    midis.add(
      (octave + 1) * 12 + _letterSemitones[letter]! + (event.alter ?? 0),
    );
  }
  if (midis.isEmpty) {
    return const WrittenKey(fifths: 0, lowest: 60, highest: 60);
  }
  return WrittenKey(
    fifths: fifths,
    lowest: midis.reduce(min),
    highest: midis.reduce(max),
  );
}

/// Semitons de cada letra (a oitava 4 começa em dó = 0), como o Verovio as dá
/// (minúsculas).
const _letterSemitones = {
  'c': 0,
  'd': 2,
  'e': 4,
  'f': 5,
  'g': 7,
  'a': 9,
  'b': 11,
};
