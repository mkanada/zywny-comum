// O registro da rodada: tudo o que aconteceu, só de acréscimo, para a volta
// dos dados depois (o relatório detalhado, TC13). Dart puro: só `meta` e o
// tipo do veredito, sem Flutter.
import 'package:meta/meta.dart';

import 'practice_verdict_kind.dart';

/// Um veredito como aconteceu, sem nunca sair do registro (ao contrário do
/// resumo, que a volta da escada corta).
@immutable
class LoggedVerdict {
  const LoggedVerdict({
    required this.kind,
    required this.pitch,
    required this.deltaMs,
    required this.ms,
    required this.measureIndex,
    this.eventId,
    this.targetIds = const [],
    this.attempt = 0,
  });

  /// O veredito ([PracticeVerdictKind]).
  final PracticeVerdictKind kind;

  /// A tecla tocada, na altura escrita.
  final int pitch;

  /// Tocada − esperada, em ms (ver `NoteVerdict.deltaMs`).
  final double deltaMs;

  /// O instante musical usado para achar o compasso.
  final double ms;

  /// A ocorrência do compasso (`ScoreTimeline.measures`).
  final int measureIndex;

  /// A nota da partitura; `null` em `wrong`.
  final String? eventId;

  /// Em `wrong`: a coluna da partitura onde a tecla é desenhada
  /// (`WrongMark.targetIds`). Vazio nos demais.
  final List<String> targetIds;

  /// 0 é a passada; k é a k-ésima repetição da escada.
  final int attempt;

  /// A cópia com os ids da coluna trocados; o resto fica igual.
  LoggedVerdict withTargets(List<String> ids) => LoggedVerdict(
    kind: kind,
    pitch: pitch,
    deltaMs: deltaMs,
    ms: ms,
    measureIndex: measureIndex,
    eventId: eventId,
    targetIds: ids,
    attempt: attempt,
  );

  @override
  bool operator ==(Object other) =>
      other is LoggedVerdict &&
      other.kind == kind &&
      other.pitch == pitch &&
      other.deltaMs == deltaMs &&
      other.ms == ms &&
      other.measureIndex == measureIndex &&
      other.eventId == eventId &&
      _sameStrings(other.targetIds, targetIds) &&
      other.attempt == attempt;

  @override
  int get hashCode => Object.hash(
    kind,
    pitch,
    deltaMs,
    ms,
    measureIndex,
    eventId,
    Object.hashAll(targetIds),
    attempt,
  );

  @override
  String toString() =>
      'LoggedVerdict(kind: $kind, pitch: $pitch, deltaMs: $deltaMs, '
      'ms: $ms, measureIndex: $measureIndex, eventId: $eventId, '
      'targetIds: $targetIds, attempt: $attempt)';
}

/// Um degrau da escada que começou: o compasso que errou, o trecho repetido
/// (first..last), a tentativa (1, 2, …), o degrau (índice em `count` da escada)
/// e o andamento (`null` = "só notas").
@immutable
class LoggedRung {
  const LoggedRung({
    required this.measure,
    required this.first,
    required this.last,
    required this.attempt,
    required this.rungIndex,
    required this.rungCount,
    this.speed,
  });

  /// O compasso que errou (o que deu início à escada).
  final int measure;

  /// O primeiro compasso do trecho repetido.
  final int first;

  /// O último compasso do trecho repetido.
  final int last;

  /// A tentativa: 1 é a primeira repetição.
  final int attempt;

  /// O índice do degrau na escada (0 é o de baixo).
  final int rungIndex;

  /// Quantos degraus a escada tem.
  final int rungCount;

  /// O andamento do degrau, fração do escrito; `null` é "só notas".
  final double? speed;

  @override
  bool operator ==(Object other) =>
      other is LoggedRung &&
      other.measure == measure &&
      other.first == first &&
      other.last == last &&
      other.attempt == attempt &&
      other.rungIndex == rungIndex &&
      other.rungCount == rungCount &&
      other.speed == speed;

  @override
  int get hashCode =>
      Object.hash(measure, first, last, attempt, rungIndex, rungCount, speed);

  @override
  String toString() =>
      'LoggedRung(measure: $measure, first: $first, last: $last, '
      'attempt: $attempt, rungIndex: $rungIndex, rungCount: $rungCount, '
      'speed: $speed)';
}

bool _sameStrings(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
