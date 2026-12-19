// EC03 — o estado do painel do Eco (a camada `echo_panel_layer.dart`): de quem é
// a vez, em que trecho a música está, o tempo aceso do compasso e o que cada
// trecho já deu. Imutável, com `Equatable` e `copyWith`.
import 'package:zywny_bloc/zywny_bloc.dart';

/// De quem é a vez no eco.
enum EchoPhase {
  /// Antes de começar (a contagem, ou a música ainda não andou).
  idle,

  /// O compasso de ouça: o app toca e o aluno escuta.
  listen,

  /// O compasso de toque: o aluno repete o que ouviu.
  play,
}

/// Como um trecho está, na fileira de trechos.
enum EchoChunkStatus {
  /// Ainda não chegou (ou a rodada não começou).
  pending,

  /// É o trecho da música agora.
  current,

  /// Passou sem volta: feito de primeira.
  clean,

  /// Passou, mas teve volta (erro num toque dele).
  repeated,
}

/// O que o painel mostra num instante da rodada.
class EchoPanelState extends Equatable {
  const EchoPanelState({
    this.started = false,
    this.phase = EchoPhase.idle,
    this.chunk = 0,
    this.beat = -1,
    this.beats = 0,
    this.again = false,
    this.chunkResults = const [],
  });

  /// A música já começou (tocou, andou ou está repetindo). Antes disso o painel
  /// fica em [EchoPhase.idle].
  final bool started;

  /// De quem é a vez.
  final EchoPhase phase;

  /// O índice do trecho atual (de 0).
  final int chunk;

  /// O tempo aceso no compasso atual (de 0), ou -1 se nenhum.
  final int beat;

  /// Quantos tempos o compasso atual tem.
  final int beats;

  /// Um erro fez o trecho voltar ao ouça: a escada de repetição está rodando.
  final bool again;

  /// Como cada trecho está, na ordem da frase.
  final List<EchoChunkStatus> chunkResults;

  /// Quantos trechos a rodada tem.
  int get chunkCount => chunkResults.length;

  EchoPanelState copyWith({
    bool? started,
    EchoPhase? phase,
    int? chunk,
    int? beat,
    int? beats,
    bool? again,
    List<EchoChunkStatus>? chunkResults,
  }) => EchoPanelState(
    started: started ?? this.started,
    phase: phase ?? this.phase,
    chunk: chunk ?? this.chunk,
    beat: beat ?? this.beat,
    beats: beats ?? this.beats,
    again: again ?? this.again,
    chunkResults: chunkResults ?? this.chunkResults,
  );

  @override
  List<Object?> get props => [
    started,
    phase,
    chunk,
    beat,
    beats,
    again,
    chunkResults,
  ];
}
