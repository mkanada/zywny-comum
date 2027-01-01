// BL23: a cortina do `play-score` em tempo real (`CurtainLayer`). O Cubit guarda os
// compassos que a cortina cobre agora e, a cada 50 ms, confere a posição da música
// (`ScorePlayer.position`); a partitura só se refaz quando o conjunto muda. O Timer
// é deste Cubit: para no `close()`.
import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/metronome.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'package:zywny_comum/leitura/course/exercise/repertorio.dart';

/// Os compassos cobertos pela cortina (os índices em `timeline.measures`).
class CurtainState extends Equatable {
  const CurtainState({this.covered = const {}});

  final Set<int> covered;

  @override
  List<Object?> get props => [covered];
}

/// A cortina sobre a partitura de [player] (o relógio dela) e a linha do tempo
/// [timeline]. O Cubit põe a conta de [curtainCovered] no estado.
class CurtainCubit extends Cubit<CurtainState> {
  CurtainCubit({
    required this.player,
    required this.timeline,
    required this.clock,
  }) : _lastBeat = _lastBeatsOf(timeline),
       super(const CurtainState());

  /// O relógio do app (CT05c): a conferência de 50 ms é dele.
  final AppClock clock;

  final ScorePlayer player;
  final ScoreTimeline timeline;

  /// O último tempo de cada compasso (ver [_lastBeatsOf]), calculado uma vez.
  final List<double> _lastBeat;

  AppTimer? _timer;

  /// Liga a conferência: a cada 50 ms, a posição da música decide o que a cortina
  /// cobre.
  void start() {
    _timer ??= clock.periodic(
      const Duration(milliseconds: 50),
      (_) => tick(player.position.inMicroseconds / 1000),
    );
  }

  /// A música está no instante [ms]: a cortina cobre o que a conta manda, e o
  /// estado só muda se o conjunto mudar.
  void tick(double ms) {
    if (isClosed) return;
    final covered = curtainCovered(
      current: timeline.measureIndexAt(ms),
      ms: ms,
      lastBeatMs: _lastBeat,
      count: timeline.measureCount,
    );
    if (setEquals(covered, state.covered)) return;
    emit(CurtainState(covered: covered));
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    _timer = null;
    return super.close();
  }
}

/// O último tempo de cada compasso da [timeline] (o instante do tempo forte
/// que o seguinte espera); sem tempo dentro dele, o fim do compasso.
List<double> _lastBeatsOf(ScoreTimeline timeline) {
  final beats = [for (final beat in metronomeBeats(timeline)) beat.ms];
  return [
    for (final m in timeline.measures)
      beats.lastWhere(
        (ms) => ms >= m.startMs && ms < m.endMs,
        orElse: () => m.endMs.toDouble(),
      ),
  ];
}
