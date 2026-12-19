// As dependências de um exercício aberto por um app: o som (o motor da saída escolhida
// nas configurações), a entrada MIDI no relógio desse motor, as sementes e o relógio.
// Quem abre um exercício monta isto e chama `dispose` ao sair. As configurações e o
// teclado são do app: o `dispose` não os fecha.

import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_midi/midi_device_manager.dart';
import 'package:zywny_midi/midi_input_service.dart';

import 'course_sound.dart';
import 'exercise/exercise_time/exercise_time_sink.dart';
import 'seed_source.dart';
import 'ui/course_flow.dart';

final class DepsDeExercicio {
  DepsDeExercicio({
    required this.clock,
    required this.settings,
    required this.midi,
    Future<void>? settingsLoaded,
    this.usoNoCurso = true,
  }) {
    sound = CourseSoundEngines(
      settings: settings,
      settingsLoaded: settingsLoaded ?? Future<void>.value(),
      keyboard: () => midi.state.connected,
      clock: clock,
    );
    midiInput = FlutterMidiInputService(
      resubscribeOn: midi.transportInstalled,
      nowSeconds: () => sound.nowSeconds,
    );
  }

  /// Mostra o "Use este exercício" (para quem monta curso).
  final bool usoNoCurso;

  /// O relógio do app (o motor mudo lê o tempo dele).
  final AppClock clock;

  /// As configurações do app (não se fecham aqui).
  final SettingsCubit settings;

  /// O teclado do app (não se fecha aqui).
  final MidiDeviceManager midi;
  late final CourseSoundEngines sound;
  late final MidiInputService midiInput;
  final SeedSource seeds = RandomSeedSource();

  /// O que a tela do exercício pede, sem contar tempo de treino.
  CourseScreenDeps get deps => CourseScreenDeps(
    settings: settings,
    deviceManager: midi,
    midiInput: midiInput,
    ensureEngine: sound.ensure,
    clock: clock,
    seeds: seeds,
    timeSink: const NoExerciseTimeSink(),
    usoNoCurso: usoNoCurso,
  );

  /// Fecha os motores e a entrada MIDI deste exercício.
  void dispose() {
    sound.dispose();
    midiInput.dispose();
  }
}
