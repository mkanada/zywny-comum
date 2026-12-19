// EC03 — o plano do eco na rodada: os trechos do treino Eco, pelos compassos da
// partitura. Os índices são os de `ScoreTimeline.measures` (o eco não tem
// repetição nem introdução). O painel da tela (`EchoPanelCubit`) lê daqui em que
// trecho a música está, se o compasso é de ouça ou de toque, e onde cada trecho
// começa e acaba. Dart puro, sem Flutter: a linha de comando também o usa.
//
// Igualdade escrita à mão (sem o `equatable`, que não é dependência direta do
// app, e sem puxar o `zywny_bloc` para um arquivo que não é de Flutter).

import 'package:meta/meta.dart';

/// Um trecho do eco: os compassos de ouça (o app toca) e, logo depois, os de
/// toque (o aluno repete). `calls[i]` e `answers[i]` são o mesmo compasso da
/// frase; as duas listas vêm em ordem, cada uma seguida.
@immutable
class EchoChunk {
  const EchoChunk({required this.calls, required this.answers});

  /// Os compassos de ouça do trecho, em ordem.
  final List<int> calls;

  /// Os compassos de toque do trecho, em ordem.
  final List<int> answers;

  @override
  bool operator ==(Object other) =>
      other is EchoChunk &&
      _sameInts(calls, other.calls) &&
      _sameInts(answers, other.answers);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(calls), Object.hashAll(answers));

  @override
  String toString() => 'EchoChunk(calls: $calls, answers: $answers)';
}

/// Os trechos do eco de uma rodada, na ordem da frase.
@immutable
class EchoPlan {
  EchoPlan({required List<EchoChunk> chunks})
    : chunks = List.unmodifiable(chunks),
      _chunkOf = _chunkIndex(chunks),
      _calls = {for (final chunk in chunks) ...chunk.calls},
      _answers = {for (final chunk in chunks) ...chunk.answers} {
    for (final chunk in chunks) {
      assert(
        chunk.calls.isNotEmpty && chunk.calls.length == chunk.answers.length,
        'um trecho tem o mesmo número de compassos de ouça e de toque: $chunk',
      );
    }
  }

  /// Os trechos, na ordem da partitura.
  final List<EchoChunk> chunks;

  /// O índice do trecho de cada compasso (de ouça ou de toque).
  final Map<int, int> _chunkOf;

  final Set<int> _calls;
  final Set<int> _answers;

  /// O índice do trecho que tem o compasso [measure], ou `null` se ele não é de
  /// nenhum trecho.
  int? chunkOf(int measure) => _chunkOf[measure];

  /// Se o compasso [measure] é de ouça (o app toca).
  bool isCall(int measure) => _calls.contains(measure);

  /// Se o compasso [measure] é de toque (o aluno repete).
  bool isAnswer(int measure) => _answers.contains(measure);

  /// Do primeiro ouça ao último toque do trecho que tem o compasso [measure];
  /// `null` fora de trecho.
  ({int first, int last})? spanOf(int measure) {
    final index = _chunkOf[measure];
    if (index == null) return null;
    final chunk = chunks[index];
    return (first: chunk.calls.first, last: chunk.answers.last);
  }

  static Map<int, int> _chunkIndex(List<EchoChunk> chunks) {
    final index = <int, int>{};
    for (var c = 0; c < chunks.length; c++) {
      for (final m in [...chunks[c].calls, ...chunks[c].answers]) {
        index[m] = c;
      }
    }
    return index;
  }

  @override
  bool operator ==(Object other) {
    if (other is! EchoPlan || other.chunks.length != chunks.length) {
      return false;
    }
    for (var c = 0; c < chunks.length; c++) {
      if (chunks[c] != other.chunks[c]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(chunks);

  @override
  String toString() => 'EchoPlan(chunks: $chunks)';
}

bool _sameInts(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
