import 'dart:async';

import 'package:zywny_midi/midi_input_service.dart';

/// Quanto tempo o aluno ficou tocando: a soma dos intervalos entre notas
/// tocadas (note-on) que não passam de [idleGap] segundos. Uma pausa maior
/// (o aluno parou para ler, por exemplo) não entra no total.
class PlayingTimeMeter {
  PlayingTimeMeter({this.idleGap = 30});

  /// Segundos de silêncio que encerram um trecho de toque.
  final double idleGap;

  double _seconds = 0;
  double? _lastAt;
  StreamSubscription<PlayedNote>? _subscription;

  /// Segundos tocados até agora.
  double get seconds => _seconds;

  /// Escuta [notes] até [stop].
  void start(Stream<PlayedNote> notes) {
    _subscription ??= notes.listen(_onNote);
  }

  /// Fecha o trecho atual: o próximo toque começa outro, sem contar a pausa.
  void breakSegment() => _lastAt = null;

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  void _onNote(PlayedNote note) {
    if (!note.on) return;
    final last = _lastAt;
    if (last != null) {
      final gap = note.atSeconds - last;
      if (gap > 0 && gap <= idleGap) _seconds += gap;
    }
    _lastAt = note.atSeconds;
  }
}
