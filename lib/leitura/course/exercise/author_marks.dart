// EX24 — as marcas de expressão da partitura do autor (dinâmica, ligadura,
// staccato, acento, arpejo e dedo).
//
// O `midi.json` não as traz; o Verovio as põe no `music.json`
// (`VsbDocument.music`). Aqui viram as [ExpressionMarks] que os medidores leem,
// com os ids das notas da trilha: a marca vale em toda passagem da repetição.

import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_comum/practice/expression_marks.dart';
import 'package:zywny_comum/practice/meters.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

/// [round] com as marcas que [document] traz. A rodada que o app gerou já diz
/// as suas (`patternMarksOf`) e fica com elas; só o dedo e o arpejo, que ela
/// não diz, vêm do documento.
ScoreRound withAuthorMarks(ScoreRound round, VsbDocument document) {
  final written = authorMarksOf(
    document.music,
    PerformanceTrack.fromDocument(document).events,
    document.sceneIdOf,
  );
  final own = round.marks;
  final generated =
      own.dynamics.isNotEmpty ||
      own.wedges.isNotEmpty ||
      own.staccato.isNotEmpty ||
      own.accents.isNotEmpty ||
      own.slurs.isNotEmpty;
  return round.copyWith(
    marks: generated
        ? ExpressionMarks(
            dynamics: own.dynamics,
            wedges: own.wedges,
            staccato: own.staccato,
            accents: own.accents,
            slurs: own.slurs,
            arpeggios: written.arpeggios,
            fingers: written.fingers,
          )
        : written,
  );
}

/// As marcas de [music] nas notas de [events]. [sceneIdOf] leva o id de uma
/// passagem da repetição ao id da nota escrita.
ExpressionMarks authorMarksOf(
  VsbMusic music,
  List<SoundEvent> events,
  String? Function(String id) sceneIdOf,
) {
  // Cada nota escrita com as suas passagens, em ordem de tempo.
  final passes = <String, List<SoundEvent>>{};
  final written = <String, String>{};
  for (final event in events) {
    final sceneId = sceneIdOf(event.id);
    if (sceneId == null || event.ornament) continue;
    passes.putIfAbsent(sceneId, () => []).add(event);
    written[event.id] = sceneId;
  }
  Set<String> idsOf(Set<String> notes) => {
    for (final MapEntry(key: id, value: scene) in written.entries)
      if (notes.contains(scene)) id,
  };

  final (:dynamics, :sudden) = _dynamicsOf(music, passes);

  return ExpressionMarks(
    dynamics: dynamics,
    wedges: [
      for (final hairpin in music.hairpins)
        for (final (start, end) in _spans(
          passes,
          hairpin.startId,
          hairpin.endId,
        ))
          // A nota do fim ainda é da cunha.
          WedgeMark(
            startMs: start.onMs,
            endMs: end.onMs + kSameInstantMs,
            crescendo: hairpin.crescendo,
          ),
    ],
    staccato: idsOf(music.staccato),
    accents: {...idsOf(music.accents), ...idsOf(sudden)},
    slurs: [
      for (final (a, b) in music.slurs)
        for (final (start, end) in _spans(passes, a, b))
          ..._tied(events, start, end),
    ],
    arpeggios: idsOf(music.arpeggios),
    fingers: {
      for (final MapEntry(key: id, value: scene) in written.entries)
        id: ?music.fingerings[scene],
    },
  );
}

/// Os trechos de dinâmica, em ordem de tempo, e as notas de `sf`, `fp` e
/// parentes: eles marcam uma nota, não um trecho, e viram acento.
({List<DynamicMark> dynamics, Set<String> sudden}) _dynamicsOf(
  VsbMusic music,
  Map<String, List<SoundEvent>> passes,
) {
  final dynamics = <DynamicMark>[];
  final sudden = <String>{};
  for (final mark in music.dynamics) {
    final level = _levelOf(mark.level);
    if (level == null) {
      if (_isSudden(mark.level)) sudden.add(mark.startId);
      continue;
    }
    for (final event in passes[mark.startId] ?? const <SoundEvent>[]) {
      dynamics.add(DynamicMark(atMs: event.onMs, level: level));
    }
  }
  dynamics.sort((a, b) => a.atMs.compareTo(b.atMs));
  return (dynamics: dynamics, sudden: sudden);
}

/// O nível de um texto de dinâmica; `null` para o que não é um trecho.
DynamicLevel? _levelOf(String text) => switch (text.trim()) {
  'pppp' || 'ppp' || 'pp' => DynamicLevel.pp,
  'p' => DynamicLevel.p,
  'mp' => DynamicLevel.mp,
  'mf' => DynamicLevel.mf,
  'f' => DynamicLevel.f,
  'ff' || 'fff' || 'ffff' => DynamicLevel.ff,
  _ => null,
};

bool _isSudden(String text) => const {
  'sf',
  'sfz',
  'sffz',
  'fz',
  'rf',
  'rfz',
  'fp',
  'sfp',
}.contains(text.trim());

/// Cada passagem de [startId] com a primeira passagem de [endId] a partir dela.
Iterable<(SoundEvent, SoundEvent)> _spans(
  Map<String, List<SoundEvent>> passes,
  String startId,
  String endId,
) sync* {
  for (final start in passes[startId] ?? const <SoundEvent>[]) {
    for (final end in passes[endId] ?? const <SoundEvent>[]) {
      if (end.onMs < start.onMs) continue;
      yield (start, end);
      break;
    }
  }
}

/// Os pares de notas seguidas da pauta de [start], até [end]. Acordes não
/// entram: não há como dizer que dedo liga em qual.
List<(String, String)> _tied(
  List<SoundEvent> events,
  SoundEvent start,
  SoundEvent end,
) {
  final onsets = <double, List<SoundEvent>>{};
  for (final e in events) {
    if (e.ornament || e.staff != start.staff) continue;
    if (e.onMs < start.onMs || e.onMs > end.onMs) continue;
    onsets.putIfAbsent(e.onMs, () => []).add(e);
  }
  final times = onsets.keys.toList()..sort();
  return [
    for (var i = 0; i + 1 < times.length; i++)
      if (onsets[times[i]]!.length == 1 && onsets[times[i + 1]]!.length == 1)
        (onsets[times[i]]!.single.id, onsets[times[i + 1]]!.single.id),
  ];
}
