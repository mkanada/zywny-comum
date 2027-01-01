// LM12: o veredito do filtro 3 (T18, "Filtro 3 — Sobra música para o aluno?",
// parte B). Dart puro, sem Flutter. Dado um trecho da música e os trechos do
// aluno (LM11), diz se sobra música para ele e, se não sobra, por quê.
//
// Decisões deste passo:
// - a assinatura tem 4 parâmetros (o limite do linter): o trecho e os trechos do
//   aluno entram como estão; o filtro 2 e o tom não são refeitos aqui;
// - cada trecho é avaliado sozinho (T18: "cada trecho passa pelos filtros 2 e 3
//   sozinho"). Por isso `leftHand` e `ending` valem para todo trecho, como o
//   plano manda; se isso é o que o autor quer, está nas notas do LM12 (a decisão
//   a confirmar);
// - a fração (`share`) conta os ataques dos trechos da direita sobre os ataques
//   da melodia no trecho da música, a anacruse incluída;
// - a espera: do começo do trecho ao primeiro ataque do aluno, e do fim de cada
//   nota do aluno (a continuação de ligadura conta: segurar é tocar) ao próximo
//   ataque dele, nas duas mãos. O silêncio depois da última nota do aluno não
//   entra (o plano não o pede; o `ending` já cobre o fim do trecho);
// - a espera em compassos usa a fórmula do primeiro compasso do trecho (o filtro
//   1 recusa a troca de fórmula);
// - sem nenhum ataque do aluno, a espera é o trecho inteiro.
import 'dart:math';

import 'music_filter2.dart';
import 'music_limits.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_runs.dart';
import 'music_sections.dart';

/// A mão direita e a esquerda nos trechos do aluno (1 e 2, como em [MusicRun]).
const int _rightHand = 1;

/// A falta que impede o trecho de servir (T18, filtro 3).
enum MusicLack { runs, share, ending, wait }

/// Uma falta: a regra e o que a partitura tem, em português, para o resumo e
/// para dizer ao aluno ("só 12% da melodia", "5 compassos sem tocar (2–6)").
class MusicShortfall {
  const MusicShortfall(this.lack, this.detail);

  final MusicLack lack;
  final String detail;
}

/// O veredito do filtro 3 para um trecho num nível: os trechos do aluno, as
/// faltas e as medidas que as regras usaram.
class MusicFilter3 {
  const MusicFilter3(
    this.runs,
    this.shortfalls, {
    required this.share,
    required this.maxWait,
  });

  /// Os trechos do aluno neste trecho da música, em ordem de início.
  final List<MusicRun> runs;

  /// As faltas; vazio quando o trecho serve.
  final List<MusicShortfall> shortfalls;

  /// Ataques da melodia do aluno sobre os ataques da melodia no trecho (0 a 1).
  final double share;

  /// A maior espera do aluno, em compassos.
  final double maxWait;

  /// O trecho serve para o aluno (nenhuma falta).
  bool get passed => shortfalls.isEmpty;

  /// Os ids que o aluno toca (os outros o app toca: `ScoreRound.appNotes`).
  Set<String> get studentIds => {
    for (final run in runs)
      for (final note in run.notes) note.id,
  };
}

/// Uma espera do aluno: de [from] a [to], em semínimas.
class _Wait {
  const _Wait(this.from, this.to);

  final double from;
  final double to;

  double get quarters => to - from;
}

/// O veredito do filtro 3 para o trecho [section] da [piece], com os trechos do
/// aluno [runs] (já no nível que se quer medir; LM11).
// Cinco parâmetros de propósito: o nível decide a regra do fim (LM16) e não cabe
// nos trechos do aluno.
// ignore: number-of-parameters
MusicFilter3 musicFilter3(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
  List<MusicRun> runs, {
  int level = kMusicLevels,
}) {
  final share = _share(piece, parts, section, runs);
  final waits = _waits(piece, section, runs);
  final perMeasure = _quartersPerMeasure(piece, section);
  final maxWait = waits.isEmpty
      ? 0.0
      : waits.map((wait) => wait.quarters / perMeasure).reduce(max);
  // No nível livre toda música fica disponível: o trecho só não serve sem nenhuma
  // nota do aluno (a espera longa não o tira).
  final free = level == kMusicFreeLevel;
  final shortfalls = <MusicShortfall?>[
    if (!free || runs.isEmpty) _runsShortfall(runs, share),
    if (!free) _shareShortfall(share),
    if (!free && level >= kMusicEndingFromLevel)
      _endingShortfall(piece, parts, section, runs),
    if (!free) _waitShortfall(piece, section, waits),
  ].whereType<MusicShortfall>().toList();
  return MusicFilter3(runs, shortfalls, share: share, maxWait: maxWait);
}

/// A regra dos trechos: pelo menos [kMusicMinRuns] trechos que não são a tônica
/// final, a não ser que um trecho só cubra [kMusicMinShareSingleRun] da melodia.
MusicShortfall? _runsShortfall(List<MusicRun> runs, double share) {
  final count = runs
      .where((run) => run.hand == _rightHand && !run.finalTonic)
      .length;
  if (count >= kMusicMinRuns) return null;
  if (share >= kMusicMinShareSingleRun) return null;
  final shown = count == 0 ? 'nenhum' : '$count';
  return MusicShortfall(
    MusicLack.runs,
    '$shown ${_plural(count, 'trecho', 'trechos')} do aluno '
    '(o mínimo são $kMusicMinRuns)',
  );
}

/// A regra da fração: a melodia do aluno tem de cobrir [kMusicMinShare].
MusicShortfall? _shareShortfall(double share) {
  if (share >= kMusicMinShare) return null;
  return MusicShortfall(
    MusicLack.share,
    'só ${_percent(share)} da melodia (o mínimo é ${_percent(kMusicMinShare)})',
  );
}

/// A regra do fim: o último ataque da melodia no trecho tem de estar num trecho
/// da direita do aluno.
MusicShortfall? _endingShortfall(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
  List<MusicRun> runs,
) {
  final attacks = _melodyAttackEvents(piece, parts, section);
  if (attacks.isEmpty) {
    return const MusicShortfall(
      MusicLack.ending,
      'a melodia não tem ataque neste trecho',
    );
  }
  final last = attacks.last;
  final played = last.top;
  final isStudent =
      played != null &&
      runs.any(
        (run) =>
            run.hand == _rightHand &&
            run.notes.any((note) => note.id == played.id),
      );
  if (isStudent) return null;
  final label = piece.measures[last.measure].label;
  return MusicShortfall(
    MusicLack.ending,
    'o último ataque da melodia (compasso $label) não é do aluno',
  );
}

/// A regra da espera: nenhuma espera maior que [kMusicMaxWaitMeasures] compassos.
MusicShortfall? _waitShortfall(
  MusicPiece piece,
  MusicSection section,
  List<_Wait> waits,
) {
  final perMeasure = _quartersPerMeasure(piece, section);
  _Wait? longest;
  for (final wait in waits) {
    if (longest == null || wait.quarters > longest.quarters) longest = wait;
  }
  if (longest == null) return null;
  final measures = longest.quarters / perMeasure;
  if (measures - kMusicMaxWaitMeasures <= kMusicTimeTolerance) return null;
  final first = _labelStarting(piece, longest.from);
  final last = _labelEnding(piece, longest.to);
  final where = first == last ? 'compasso $first' : 'compassos $first–$last';
  return MusicShortfall(
    MusicLack.wait,
    '${_measureCount(measures)} ${_plural(measures.round(), 'compasso', 'compassos')} '
    'sem tocar ($where)',
  );
}

/// A fração da melodia do aluno: os ataques dos trechos da direita sobre os
/// ataques da melodia no trecho; zero sem ataque na melodia.
double _share(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
  List<MusicRun> runs,
) {
  final total = _melodyAttackEvents(piece, parts, section).length;
  if (total == 0) return 0;
  final mine = runs
      .where((run) => run.hand == _rightHand)
      .fold<int>(0, (sum, run) => sum + run.attacks);
  return mine / total;
}

/// Os eventos com ataque da melodia no trecho, em ordem de tempo.
List<MusicEvent> _melodyAttackEvents(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
) => [
  for (final event in parts.melody)
    if (event.attack && section.contains(piece, event.onset)) event,
];

/// As esperas do aluno no trecho: do começo do trecho ao primeiro ataque, e do
/// fim de cada nota (ou da cadeia de ligaduras que a segue) ao próximo ataque.
/// Sem nenhum ataque, a espera é o trecho inteiro.
List<_Wait> _waits(
  MusicPiece piece,
  MusicSection section,
  List<MusicRun> runs,
) {
  final from = piece.measures[section.first].start;
  final to = piece.measures[section.last].end;
  final notes = [for (final run in runs) ...run.notes]
    ..sort(_byOnsetAttackFirst);
  if (!notes.any((note) => note.attack)) return [_Wait(from, to)];
  final waits = <_Wait>[];
  var sounding = from;
  for (final note in notes) {
    if (note.attack && note.onset - sounding > kMusicTimeTolerance) {
      waits.add(_Wait(sounding, note.onset));
    }
    if (note.end > sounding) sounding = note.end;
  }
  return waits;
}

/// Ordem por onset; no mesmo onset, o ataque antes da continuação de ligadura.
int _byOnsetAttackFirst(MusicNote a, MusicNote b) {
  final byOnset = a.onset.compareTo(b.onset);
  if (byOnset != 0) return byOnset;
  return (b.attack ? 1 : 0).compareTo(a.attack ? 1 : 0);
}

/// Semínimas de um compasso da fórmula do primeiro compasso do trecho.
double _quartersPerMeasure(MusicPiece piece, MusicSection section) =>
    musicMeterQuarters(piece.measures[section.first].meter);

/// O rótulo (o n do MEI) do compasso em que um silêncio começa em [time]: o último
/// que começa em [time] ou antes. "?" sem compasso.
String _labelStarting(MusicPiece piece, double time) =>
    _labelWhere(piece, (start) => start <= time + kMusicTimeTolerance);

/// O rótulo do compasso em que um silêncio acaba em [time]: o último que começa
/// antes de [time] (o compasso que começa em [time] já não entra). "?" sem
/// compasso.
String _labelEnding(MusicPiece piece, double time) =>
    _labelWhere(piece, (start) => start < time - kMusicTimeTolerance);

/// O rótulo do último compasso cujo início passa em [test]; "?" sem compasso.
String _labelWhere(MusicPiece piece, bool Function(double start) test) {
  if (piece.measures.isEmpty) return '?';
  var index = 0;
  for (var m = 0; m < piece.measures.length; m++) {
    if (test(piece.measures[m].start)) index = m;
  }
  return piece.measures[index].label;
}

/// Um número de compassos para o texto: inteiro, ou com uma casa decimal (vírgula).
String _measureCount(double measures) {
  if ((measures - measures.roundToDouble()).abs() <= kMusicTimeTolerance) {
    return '${measures.round()}';
  }
  return measures.toStringAsFixed(1).replaceAll('.', ',');
}

/// Uma fração como porcentagem inteira ("12%").
String _percent(double fraction) => '${(fraction * 100).round()}%';

/// O singular ou o plural conforme a contagem.
String _plural(int count, String one, String many) => count == 1 ? one : many;
