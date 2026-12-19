// O motor de som dos cursos e dos treinos (e da prévia): o da saída escolhida
// nas configurações gerais. Com "teclado MIDI" e um teclado conectado, o som
// sai nele; senão, no sintetizador do app; com o "Som" desligado, no motor
// mudo (o mesmo relógio, sem som).

import 'dart:async';

import 'package:flutter_midi_command/flutter_midi_command.dart' show MidiDevice;
import 'package:zywny_audio/engine_opener.dart';
import 'package:zywny_audio/silent_sound_engine.dart';
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_diag/diag_log.dart';
import 'package:zywny_midi/midi_out_sound_engine.dart';

/// Os motores de som dos cursos, um por saída (como a partitura): o
/// sintetizador do app (memoizado; `.sf2` carregado uma vez), a saída para o
/// teclado MIDI (recriada se o teclado conectado mudar) e o motor mudo.
/// [ensure] entrega o da saída escolhida agora; [dispose] fecha todos.
class CourseSoundEngines {
  CourseSoundEngines({
    required this.settings,
    required this.settingsLoaded,
    required this.keyboard,
    required this.clock,
    Future<SoundEngine?> Function()? openSynth,
  }) : _openSynth = openSynth ?? openAppSoundEngine;

  /// As configurações gerais: o "Som" e a saída.
  final SettingsCubit settings;

  /// A leitura das configurações: o motor só é escolhido depois dela.
  final Future<void> settingsLoaded;

  /// O teclado MIDI conectado agora (`MidiDeviceManager.state.connected`), lido
  /// na hora em que o motor é escolhido.
  final MidiDevice? Function() keyboard;

  /// O relógio do app (CT05b): o motor mudo lê o tempo dele, e antes de haver
  /// motor a entrada MIDI também.
  final AppClock clock;

  /// Abre o sintetizador do app (os testes trocam por um falso).
  final Future<SoundEngine?> Function() _openSynth;

  SoundEngine? _current;
  SoundEngine? _synth;
  Future<SoundEngine?>? _synthOpening;
  MidiOutSoundEngine? _midiOut;
  String? _midiOutDeviceId;
  SilentSoundEngine? _silent;

  /// O último motor entregue por [ensure] (o que a lição ou o exercício
  /// aberto está usando); `null` antes do primeiro.
  SoundEngine? get current => _current;

  /// O relógio da entrada MIDI: o do motor em uso (como na partitura: o
  /// tempo real compara a tecla com esse relógio, e com um relógio diferente
  /// toda nota caía fora da janela). Sem motor ainda, o relógio do app.
  double get nowSeconds => _current?.nowSeconds ?? clock.seconds;

  /// O motor da saída escolhida nas configurações gerais.
  Future<SoundEngine?> ensure() async {
    final engine = await _open();
    if (!identical(engine, _current)) {
      DiagLog.log(
        'som',
        'motor do curso: ${engine?.runtimeType} '
            'saída=${settings.state.output.name} som=${settings.state.soundOn} '
            'teclado=${keyboard()?.name}',
      );
    }
    _current = engine;
    return engine;
  }

  Future<SoundEngine?> _open() async {
    await settingsLoaded;
    if (!settings.state.soundOn) {
      return _silent ??= SilentSoundEngine(clock: clock);
    }
    final device = keyboard();
    if (settings.state.output == SoundOutput.midiKeyboard && device != null) {
      final existing = _midiOut;
      if (existing != null && _midiOutDeviceId == device.id) {
        existing.useScoreInstruments = settings.state.useScoreInstruments;
        return existing;
      }
      unawaited(existing?.dispose());
      _midiOutDeviceId = device.id;
      return _midiOut = MidiOutSoundEngine(
        sender: FlutterMidiSender(),
        deviceId: device.id,
        useScoreInstruments: settings.state.useScoreInstruments,
      );
    }
    final existing = _synth;
    if (existing != null) return existing;
    return _synthOpening ??= _openSynth().then((engine) {
      _synthOpening = null;
      if (engine != null) _synth = engine;
      return engine;
    });
  }

  /// Fecha os motores abertos.
  void dispose() {
    unawaited(_synth?.dispose());
    unawaited(_midiOut?.dispose());
    unawaited(_silent?.dispose());
  }
}
