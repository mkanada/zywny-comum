// R06 — o motor de som dos cursos fora da tela inicial: o sintetizador abre
// uma vez, o "Som" desligado dá o motor mudo e o relógio da entrada MIDI é o
// do motor em uso.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/course/course_sound.dart';
import 'package:zywny_audio/silent_sound_engine.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'support/practice_fakes.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  /// O motor dos cursos com um sintetizador falso; [opened] conta as aberturas.
  ({CourseSoundEngines sound, List<FakeSoundEngine> opened}) make({
    bool soundOn = true,
  }) {
    final settings = SettingsCubit()..setSoundOn(soundOn);
    addTearDown(settings.close);
    final opened = <FakeSoundEngine>[];
    final sound = CourseSoundEngines(
      clock: SystemClock(),
      settings: settings,
      settingsLoaded: Future.value(),
      keyboard: () => null,
      openSynth: () async {
        final engine = FakeSoundEngine();
        opened.add(engine);
        return engine;
      },
    );
    addTearDown(sound.dispose);
    return (sound: sound, opened: opened);
  }

  test('o sintetizador abre uma vez, mesmo com dois pedidos juntos', () async {
    final (:sound, :opened) = make();
    expect(sound.current, isNull);
    final engines = await Future.wait([sound.ensure(), sound.ensure()]);
    expect(opened, hasLength(1));
    expect(engines[0], same(opened.single));
    expect(engines[1], same(opened.single));
    expect(sound.current, same(opened.single));
  });

  test('com o "Som" desligado, o motor mudo, sempre o mesmo', () async {
    final (:sound, :opened) = make(soundOn: false);
    final engine = await sound.ensure();
    expect(engine, isA<SilentSoundEngine>());
    expect(await sound.ensure(), same(engine));
    expect(opened, isEmpty);
  });

  test('o relógio da entrada MIDI é o do motor em uso', () async {
    final (:sound, :opened) = make();
    expect(sound.nowSeconds, greaterThanOrEqualTo(0));
    await sound.ensure();
    opened.single.now = 42;
    expect(sound.nowSeconds, 42);
  });
}
