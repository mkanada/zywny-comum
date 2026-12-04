import 'package:flutter/material.dart';
import 'package:flutter_midi_command/flutter_midi_command.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/app/general_settings_panel.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_comum/ui/theme.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_midi/midi_device_manager.dart';

class _NoDevicesMidi implements MidiCommand {
  @override
  Future<List<MidiDevice>?> get devices async => const [];

  @override
  Stream<MidiSetupChange>? get onMidiSetupChanged => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A "Tela" das configurações: um controle só para o tamanho de tudo na
/// interface, que grava no ato.
void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  /// Monta o painel alto o bastante para o `ListView` construir todas as
  /// linhas.
  Future<void> pumpPanel(
    WidgetTester tester, {
    required SettingsCubit settings,
  }) async {
    tester.view.physicalSize = const Size(360, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final manager = MidiDeviceManager(
      midi: _NoDevicesMidi(),
      prefs: SharedPreferencesAsync(),
    );
    addTearDown(manager.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 5900,
            child: GeneralSettingsPanel(
              settings: settings,
              midiDeviceManager: manager,
              clock: SystemClock(),
              customSoundFont: false,
              onChooseSoundFont: () {},
              onResetSoundFont: () {},
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  }

  testWidgets('o tamanho da interface começa em 100% e grava ao mudar', (
    tester,
  ) async {
    final settings = SettingsCubit();
    addTearDown(settings.close);
    await pumpPanel(tester, settings: settings);

    expect(find.text('Tela'), findsOneWidget);
    expect(find.text('Tamanho da interface'), findsOneWidget);

    final alvo = tester
        .widgetList<Slider>(find.byType(Slider))
        .singleWhere(
          (s) =>
              s.min == kMinInterfaceScale && s.max == kMaxInterfaceScale,
        );
    expect(alvo.value, 1.0);
    alvo.onChanged!(1.25);
    // O aviso do Cubit chega pelo stream (uma microtask depois); a etiqueta
    // da fileira anda um quadro atrás do estado, que já mudou na hora.
    await tester.pump();
    await tester.pump();

    expect(settings.state.interfaceScale, 1.25);
    expect(find.text('125%'), findsOneWidget);
    expect(find.textContaining('lição cresce junto'), findsOneWidget);
  });
}
