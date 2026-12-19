import 'dart:async';

import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_midi/midi_input_service.dart';

import 'exercise_time_log.dart';
import 'playing_time.dart';
import 'training_session.dart';

/// Uma entrada num exercício de treino. Conta o tempo na tela (sem o tempo
/// com o app em segundo plano) e o tempo tocando, e põe os dois no [log] (o
/// [ExerciseTimeCubit] do aprendizado, ou o progresso da rotina do aluno): ao
/// entrar, a cada [flushEvery] e ao sair. Cada gravação chama [onSaved], que
/// tenta enviar (sem esperar nada).
class ExerciseVisit {
  ExerciseVisit({
    required this.log,
    required this.sessao,
    required Stream<PlayedNote> notes,
    required this.clock,
    required this.onSaved,
    required this.onEnd,
    this.flushEvery = const Duration(seconds: 60),
  }) {
    _meter.start(notes);
    _runningSince = clock.seconds;
    _flush = clock.periodic(flushEvery, (_) => _save(terminou: false));
  }

  final ExerciseTimeLog log;
  final TrainingSession sessao;
  final Duration flushEvery;

  /// O relógio do app: os segundos da tela e o aviso que grava a cada [flushEvery].
  final AppClock clock;
  final void Function() onSaved;
  final void Function(ExerciseVisit) onEnd;

  final PlayingTimeMeter _meter = PlayingTimeMeter();
  late final AppTimer _flush;

  double _accumulated = 0;
  double? _runningSince;
  bool _ended = false;

  /// Segundos na tela, sem o tempo em segundo plano.
  double get screenSeconds {
    final since = _runningSince;
    return _accumulated + (since == null ? 0 : clock.seconds - since);
  }

  /// Segundos tocando (ver [PlayingTimeMeter]).
  double get playingSeconds => _meter.seconds;

  /// O app foi para o segundo plano: o tempo para de contar.
  void pause() {
    final since = _runningSince;
    if (since == null) return;
    _accumulated += clock.seconds - since;
    _runningSince = null;
    _meter.breakSegment();
  }

  /// O app voltou à frente.
  void resume() {
    if (_ended || _runningSince != null) return;
    _runningSince = clock.seconds;
  }

  /// A saída do exercício: grava os totais e para de escutar o teclado.
  void end() {
    if (_ended) return;
    _ended = true;
    pause();
    _flush.cancel();
    unawaited(_meter.stop());
    _save(terminou: true);
    onEnd(this);
  }

  void _save({required bool terminou}) {
    log.update(
      sessao,
      naTela: screenSeconds.round(),
      tocando: playingSeconds.round(),
      terminou: terminou,
    );
    onSaved();
  }
}
