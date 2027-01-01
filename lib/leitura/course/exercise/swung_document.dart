// JZ04 — o swing do `play-score` (D-EXE-SWING): uma cópia da partitura desenhada
// com o `timemap` e o `midi` deslocados. O desenho fica reto; o cursor, o som, o
// clique e o juiz saem da cópia e vão juntos no tempo do swing.
import 'dart:math';

import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_music/swing.dart';

/// Folga da posição, em semínimas, e do instante, em ms, entre o `midi` e o
/// `timemap`.
const _eps = 1e-6;
const _sameMs = 1.0;

/// [document] com a colcheia do contratempo (x,5 de cada compasso) em x +
/// [percent]/100, só nos tempos que [swingableBeats] permite, olhando todas as
/// pautas (a entrada do `timemap` é uma só). A posição sai do `qstamp` do
/// Verovio, contada do `measureOn`; na anacruse, do fim do compasso. A cena, as
/// páginas e os carregadores preguiçosos são os mesmos.
VsbDocument swungDocument(VsbDocument document, {required int percent}) {
  final timemap = document.timemap;
  if (timemap == null || timemap.isEmpty) return document;
  final positions = _positionsOf(document, timemap);
  final moved = <int, ({double tstamp, double qstamp})>{};
  for (final measure in positions) {
    final beats = swingableBeats([for (final at in measure.values) (at, at)]);
    for (final MapEntry(key: i, value: at) in measure.entries) {
      final delta = swungWritten(at, percent: percent, beats: beats) - at;
      if (delta.abs() < _eps) continue;
      // A duração da semínima é a do trecho daquele ponto.
      moved[i] = (
        tstamp: timemap[i].tstamp + delta * _msPerQuarter(timemap, i),
        qstamp: timemap[i].qstamp! + delta,
      );
    }
  }
  if (moved.isEmpty) return document;
  return _copyOf(document, timemap, moved);
}

/// A posição (em semínimas, dentro do compasso) de cada entrada do [timemap],
/// uma lista por compasso tocado, pelo índice da entrada. Sem `measureOn`, a
/// peça é um compasso só.
List<Map<int, double>> _positionsOf(
  VsbDocument document,
  List<TimemapEntry> timemap,
) {
  final starts = [
    for (var i = 0; i < timemap.length; i++)
      if (timemap[i].measureOn != null && timemap[i].qstamp != null) i,
  ];
  if (starts.isEmpty || starts.first != 0) starts.insert(0, 0);
  final lastQ = timemap.lastWhere(
    (e) => e.qstamp != null,
    orElse: () => timemap.last,
  );
  final lengths = [
    for (var k = 0; k < starts.length; k++)
      (k + 1 < starts.length
              ? timemap[starts[k + 1]].qstamp!
              : lastQ.qstamp ?? 0) -
          (timemap[starts[k]].qstamp ?? 0),
  ];
  final full = _fullLength(lengths);

  final out = <Map<int, double>>[];
  final pickups = <String>{};
  var previousFromStart = 0.0; // o compasso curto contado do começo, antes
  for (var k = 0; k < starts.length; k++) {
    final opening = timemap[starts[k]].measureOn;
    final id = opening == null ? null : document.sceneIdOf(opening);
    final short = lengths[k] < full - _eps;
    // Anacruse: a primeira, a repetição dela, ou a metade que completa o
    // compasso partido (numa barra de repetição).
    final fromEnd =
        short &&
        (k == 0 ||
            pickups.contains(id) ||
            (previousFromStart + lengths[k] - full).abs() < _eps);
    if (fromEnd && id != null) pickups.add(id);
    previousFromStart = short && !fromEnd ? lengths[k] : 0;

    final startQ = timemap[starts[k]].qstamp ?? 0;
    final origin = fromEnd ? startQ + lengths[k] : startQ;
    final end = k + 1 < starts.length ? starts[k + 1] : timemap.length;
    out.add({
      for (var i = starts[k]; i < end; i++)
        if (timemap[i].qstamp case final q?) i: q - origin,
    });
  }
  return out;
}

/// O compasso cheio: o tamanho mais comum (no empate, o maior).
double _fullLength(List<double> lengths) {
  final votes = <int, int>{};
  for (final length in lengths) {
    final key = (length * 960).round();
    votes[key] = (votes[key] ?? 0) + 1;
  }
  final most = votes.values.reduce(max);
  return votes.entries
          .where((e) => e.value == most)
          .map((e) => e.key)
          .reduce(max) /
      960;
}

/// Quantos ms dura uma semínima no trecho que começa na entrada [i] (na última,
/// no que acaba nela).
double _msPerQuarter(List<TimemapEntry> timemap, int i) {
  double? between(int a, int b) {
    if (a < 0 || b >= timemap.length) return null;
    final qa = timemap[a].qstamp, qb = timemap[b].qstamp;
    if (qa == null || qb == null || qb - qa < _eps) return null;
    return (timemap[b].tstamp - timemap[a].tstamp) / (qb - qa);
  }

  final found = between(i, i + 1) ?? between(i - 1, i);
  if (found != null) return found;
  final tempo = timemap.take(i + 1).map((e) => e.tempo).nonNulls.lastOrNull;
  return 60000 / (tempo ?? 120);
}

VsbDocument _copyOf(
  VsbDocument document,
  List<TimemapEntry> timemap,
  Map<int, ({double tstamp, double qstamp})> moved,
) {
  final times = [
    for (final MapEntry(key: i, value: at) in moved.entries)
      (from: timemap[i].tstamp, to: at.tstamp),
  ];
  double swung(double ms) {
    for (final time in times) {
      if ((time.from - ms).abs() < _sameMs) return time.to + (ms - time.from);
    }
    return ms;
  }

  final midi = document.midi;
  return VsbDocument(
    manifest: document.manifest,
    glyphs: document.glyphs,
    pages: document.pages,
    timemap: _swungTimemap(timemap, moved),
    meta: document.meta,
    midi: midi == null ? null : _swungMidi(midi, swung),
    pitchPos: document.pitchPos,
    alternatesLoader: () => document.alternates,
    musicLoader: () => document.music,
  );
}

/// O [timemap] com as entradas de [moved] no tempo novo. O começo do compasso
/// não anda (nem o clique dele): a entrada que o abre fora do tempo fica onde
/// está, sem notas, e as notas vão noutra.
List<TimemapEntry> _swungTimemap(
  List<TimemapEntry> timemap,
  Map<int, ({double tstamp, double qstamp})> moved,
) => [
  for (final (i, entry) in timemap.indexed)
    if (moved[i] case final at?) ...[
      if (entry.measureOn != null)
        TimemapEntry(
          qstamp: entry.qstamp,
          qfrac: entry.qfrac,
          tstamp: entry.tstamp,
          on: const [],
          off: const [],
          restsOn: const [],
          restsOff: const [],
          tempo: entry.tempo,
          measureOn: entry.measureOn,
        ),
      TimemapEntry(
        qstamp: at.qstamp,
        tstamp: at.tstamp,
        on: entry.on,
        off: entry.off,
        restsOn: entry.restsOn,
        restsOff: entry.restsOff,
        tempo: entry.measureOn == null ? entry.tempo : null,
      ),
    ] else
      entry,
];

VsbMidi _swungMidi(VsbMidi midi, double Function(double) swung) => VsbMidi(
  notes: [for (final note in midi.notes) _swungNote(note, swung)],
  pedal: [
    for (final pedal in midi.pedal)
      MidiPedal(
        id: pedal.id,
        timeMs: swung(pedal.timeMs),
        dir: pedal.dir,
        staff: pedal.staff,
        channel: pedal.channel,
      ),
  ],
);

MidiNote _swungNote(MidiNote note, double Function(double) swung) {
  final on = swung(note.onMs);
  var off = swung(note.offMs);
  // A nota cortada (staccato) que acabaria antes de começar guarda a duração.
  if (off <= on) off = on + (note.offMs - note.onMs);
  return MidiNote(
    id: note.id,
    onMs: on,
    offMs: off,
    pitch: note.pitch,
    staff: note.staff,
    layer: note.layer,
    channel: note.channel,
    program: note.program,
    velocity: note.velocity,
    tied: note.tied,
    ornament: note.ornament,
  );
}
