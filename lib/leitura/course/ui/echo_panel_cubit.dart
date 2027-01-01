// EC03 — o painel do Eco na rodada (a camada `echo_panel_layer.dart`). A cada
// 50 ms, a posição da música diz em que compasso ela está: se é de ouça ou de
// toque, em que trecho, em que tempo do compasso, e como cada trecho passou. A
// escada de repetição (`PracticeCubit.repeatView`) e as voltas
// (`PracticeCubit.rewinds`) são lidas na hora, como faz a escada da partitura.
// O Timer é deste Cubit: para no `close()`.
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/metronome.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/practice/repeat_ladder.dart';

import 'package:zywny_comum/leitura/course/exercise/echo_plan.dart';

import 'echo_panel_state.dart';

/// O painel do Eco sobre a rodada de [player] (o relógio da música), a linha do
/// tempo [timeline] e o [plan] dos trechos. [repeat] é a escada de repetição e
/// [rewinds] as voltas, como as lê o `PracticeCubit` (ver `EchoPanelLayer`).
class EchoPanelCubit extends Cubit<EchoPanelState> {
  EchoPanelCubit({
    required this.player,
    required this.timeline,
    required this.repeat,
    required this.rewinds,
    required this.clock,
    required this.plan,
  }) : _beatsOf = _beatsByMeasure(timeline),
       _endOf = [
         for (final chunk in plan.chunks)
           timeline.measures[chunk.answers.last].endMs.toDouble(),
       ],
       _firstStartMs = timeline.measures.first.startMs.toDouble(),
       super(
         EchoPanelState(
           chunkResults: List.unmodifiable(
             List.filled(plan.chunks.length, EchoChunkStatus.pending),
           ),
         ),
       );

  /// O relógio do app (CT05c): a conferência de 50 ms é dele.
  final AppClock clock;

  /// O player da rodada: a posição da música e se ela toca.
  final ScorePlayer player;

  /// A linha do tempo da partitura da rodada (compassos e tempos).
  final ScoreTimeline timeline;

  /// A escada de repetição (`PracticeCubit.repeatView`), lida no tique.
  final StateStreamable<RepeatStatus?> repeat;

  /// As voltas da rodada (`PracticeCubit.rewinds`), por compasso que errou.
  final Map<int, int> Function() rewinds;

  /// Os trechos do eco desta rodada.
  final EchoPlan plan;

  /// Os tempos de cada compasso (índice em `timeline.measures`), em ms.
  final List<List<double>> _beatsOf;

  /// O fim do último toque de cada trecho, em ms.
  final List<double> _endOf;

  /// O começo do primeiro compasso: a música andou quando passa dele.
  final double _firstStartMs;

  AppTimer? _timer;

  /// Liga a conferência: a cada 50 ms, a posição da música decide o painel.
  void start() {
    _timer ??= clock.periodic(
      const Duration(milliseconds: 50),
      (_) => tick(
        player.position.inMicroseconds / 1000,
        playing: player.isPlaying,
      ),
    );
  }

  /// A música está no instante [ms], e [playing] diz se ela toca. Emite só se o
  /// estado mudar.
  void tick(double ms, {required bool playing}) {
    if (isClosed) return;
    final repeating = repeat.state;
    final started =
        state.started || playing || repeating != null || ms > _firstStartMs;
    final next = _reading(ms, started: started, repeating: repeating);
    if (next == state) return;
    emit(next);
  }

  EchoPanelState _reading(
    double ms, {
    required bool started,
    required RepeatStatus? repeating,
  }) {
    final measure = timeline.measureIndexAt(ms);
    final chunk = plan.chunkOf(measure);
    final beats = measure < _beatsOf.length
        ? _beatsOf[measure]
        : const <double>[];
    return EchoPanelState(
      started: started,
      phase: _phaseOf(measure, started: started && chunk != null),
      chunk: chunk ?? 0,
      beat: started ? _litBeat(beats, ms) : -1,
      // Antes de começar não há tempo a mostrar (o estado de espera é o inicial).
      beats: started ? beats.length : 0,
      again: repeating != null,
      chunkResults: _resultsAt(
        ms,
        started: started,
        current: chunk,
        rewinds: rewinds(),
      ),
    );
  }

  EchoPhase _phaseOf(int measure, {required bool started}) {
    if (!started) return EchoPhase.idle;
    if (plan.isCall(measure)) return EchoPhase.listen;
    if (plan.isAnswer(measure)) return EchoPhase.play;
    return EchoPhase.idle;
  }

  /// Como cada trecho está: o atual; os que passaram (feito de primeira, ou com
  /// volta se algum toque dele foi repetido); os que faltam.
  List<EchoChunkStatus> _resultsAt(
    double ms, {
    required bool started,
    required int? current,
    required Map<int, int> rewinds,
  }) => [
    for (var c = 0; c < plan.chunks.length; c++)
      if (!started)
        EchoChunkStatus.pending
      else if (c == current)
        EchoChunkStatus.current
      else if (ms < _endOf[c])
        EchoChunkStatus.pending
      else if (_repeatedIn(c, rewinds))
        EchoChunkStatus.repeated
      else
        EchoChunkStatus.clean,
  ];

  bool _repeatedIn(int c, Map<int, int> rewinds) {
    final chunk = plan.chunks[c];
    return [...chunk.calls, ...chunk.answers].any((m) => (rewinds[m] ?? 0) > 0);
  }

  /// O último tempo de [beats] que já começou em [ms], ou -1 se nenhum.
  static int _litBeat(List<double> beats, double ms) {
    var lit = -1;
    for (var i = 0; i < beats.length && beats[i] <= ms; i++) {
      lit = i;
    }
    return lit;
  }

  static List<List<double>> _beatsByMeasure(ScoreTimeline timeline) {
    final beats = [for (var m = 0; m < timeline.measureCount; m++) <double>[]];
    for (final beat in metronomeBeats(timeline)) {
      if (beat.measure >= 0 && beat.measure < beats.length) {
        beats[beat.measure].add(beat.ms);
      }
    }
    return beats;
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    _timer = null;
    return super.close();
  }
}
