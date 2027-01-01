// BL30b: a escuta da tela do exercício (`exercise_screen.dart`): o "ouvir antes"
// (o trecho tocado sem avaliar, I08) e o "ouvir o que toquei" (EX08, a gravação
// da rodada que acabou, tocada de volta pelo motor do app). A rodada (o
// `ExerciseRoundCubit`) decide quando começar e parar; aqui ficam o agendador
// da escuta, os tempos e a cabeça de leitura da faixa de velocity.

import 'dart:async';

import 'package:zywny_audio/score_audio_scheduler.dart';
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/practice/performance_capture.dart';
import 'package:zywny_diag/diag_log.dart';

import 'package:zywny_comum/leitura/course/exercise/captured_playback.dart';

import '../playhead_cubit.dart';

/// O que a escuta mostra: se o trecho está soando e se a gravação está tocando
/// de volta (com o fim dela, em ms, para a faixa de velocity).
class ExerciseListenState extends Equatable {
  const ExerciseListenState({
    this.listening = false,
    this.playingBack = false,
    this.playbackEndMs = 0,
  });

  /// O "ouvir antes" está soando.
  final bool listening;

  /// O "ouvir o que toquei" está soando.
  final bool playingBack;

  /// O fim da gravação que toca, em ms musicais.
  final double playbackEndMs;

  ExerciseListenState copyWith({
    bool? listening,
    bool? playingBack,
    double? playbackEndMs,
  }) => ExerciseListenState(
    listening: listening ?? this.listening,
    playingBack: playingBack ?? this.playingBack,
    playbackEndMs: playbackEndMs ?? this.playbackEndMs,
  );

  @override
  List<Object?> get props => [listening, playingBack, playbackEndMs];
}

/// A escuta de uma tela de exercício. Não conhece a rodada: quem chama passa o
/// agendador, o motor e a gravação.
class ExerciseListenCubit extends Cubit<ExerciseListenState> {
  ExerciseListenCubit({required this.clock})
    : playhead = PlayheadCubit(0),
      super(const ExerciseListenState());

  /// O relógio do app (CT05c): o fim da escuta e a cabeça da gravação são dele.
  final AppClock clock;

  /// A cabeça de leitura da gravação (a faixa de velocity a pinta).
  final PlayheadCubit playhead;

  ScoreAudioScheduler? _scheduler;
  AppTimer? _fimDaEscuta;
  AppTimer? _tempoDaGravacao;
  SoundEngine? _motor;
  double _inicioNoMotor = 0;
  double _velocidade = 1;
  bool _fechando = false;

  /// O agendador da escuta (`null` fora dela).
  ScoreAudioScheduler? get scheduler => _scheduler;

  /// Começa a escuta com [escuta] (já com o andamento, o metrônomo e o início).
  /// Depois de [ms], [aoAcabar] é chamado; quem chama decide o que vem depois.
  void comecar(
    ScoreAudioScheduler escuta, {
    required int ms,
    required void Function() aoAcabar,
  }) {
    _fimDaEscuta?.cancel();
    _scheduler = escuta;
    _emitir(state.copyWith(listening: true));
    _fimDaEscuta = clock.timer(Duration(milliseconds: ms), aoAcabar);
  }

  /// Para a escuta (se há): o agendador sai e o tempo dela acaba.
  void parar() {
    _fimDaEscuta?.cancel();
    _fimDaEscuta = null;
    unawaited(_scheduler?.close());
    _scheduler = null;
    if (state.listening) _emitir(state.copyWith(listening: false));
  }

  /// "Ouvir o que toquei" (EX08): toca de volta [capture] pelo [motor], no
  /// andamento [speed] em que a rodada foi tocada. Para a escuta, se soa.
  void tocarGravacao(
    SoundEngine motor,
    PerformanceCapture capture,
    double speed,
  ) {
    parar();
    _motor = motor;
    _velocidade = speed;
    _inicioNoMotor = motor.earliestScheduleSeconds;
    final fim = capturedEndMs(capture);
    motor.clearScheduled();
    motor.schedule(
      capturedMidi(capture, speed: speed, startAt: _inicioNoMotor),
    );
    playhead.mover(0);
    _tempoDaGravacao?.cancel();
    _tempoDaGravacao = clock.periodic(
      const Duration(milliseconds: 33),
      (_) => _tick(),
    );
    _emitir(state.copyWith(playingBack: true, playbackEndMs: fim));
    DiagLog.log(
      'exercicio',
      'ouvir o que toquei: ${capture.notes.length} notas, '
          '${fim.toStringAsFixed(0)} ms, velocidade $speed',
    );
  }

  /// Para a gravação que toca (se toca): as notas agendadas saem do motor.
  void pararGravacao() {
    _tempoDaGravacao?.cancel();
    _tempoDaGravacao = null;
    if (!state.playingBack) return;
    _motor?.allNotesOff();
    _motor?.clearScheduled();
    _emitir(state.copyWith(playingBack: false));
  }

  /// A cabeça de leitura da gravação anda com o som; no fim, para sozinha.
  void _tick() {
    final motor = _motor;
    if (motor == null || !state.playingBack) return;
    final ms = (motor.nowSeconds - _inicioNoMotor) * 1000 * _velocidade;
    if (ms >= state.playbackEndMs + 500) {
      pararGravacao();
      return;
    }
    playhead.mover(ms.clamp(0.0, state.playbackEndMs));
  }

  void _emitir(ExerciseListenState novo) {
    if (isClosed || _fechando) return;
    emit(novo);
  }

  @override
  Future<void> close() {
    _fechando = true;
    pararGravacao();
    parar();
    unawaited(playhead.close());
    return super.close();
  }
}
