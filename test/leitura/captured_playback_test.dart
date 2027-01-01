// EX08 — `test/leitura/captured_playback_test.dart`: "Ouvir o que toquei" agenda a
// gravação no motor, com a hora de cada nota pelo andamento da rodada.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/captured_playback.dart';
import 'package:zywny_comum/practice/performance_capture.dart';

import 'support/practice_fakes.dart';

void main() {
  test('cada tecla vira ataque e fim, e o pedal entra com a hora dele', () {
    final capture = PerformanceCapture()
      ..noteOn(60, 90, 0)
      ..noteOff(60, 500)
      ..pedal(127, 100)
      ..noteOn(64, 70, 500);
    final engine = FakeSoundEngine();

    engine.schedule(capturedMidi(capture, speed: 1.0, startAt: 2.0));

    final events = engine.scheduled;
    expect(events.map((e) => (e.at, e.status, e.d1, e.d2)), [
      (2.0, 0x90, 60, 90),
      (2.1, 0xB0, 64, 127),
      (2.5, 0x80, 60, 0),
      (2.5, 0x90, 64, 70),
      (2.5, 0x80, 64, 0),
    ]);
  });

  test('o andamento estica a hora: meia velocidade dobra os segundos', () {
    final capture = PerformanceCapture()
      ..noteOn(60, 90, 0)
      ..noteOff(60, 500);

    final events = capturedMidi(capture, speed: 0.5, startAt: 0);

    expect(events.map((e) => e.at), [0.0, 1.0]);
  });

  test(
    'a nota ainda segura toca até o ataque, e o fim da gravação é o último',
    () {
      final capture = PerformanceCapture()
        ..noteOn(60, 90, 0)
        ..noteOff(60, 300)
        ..noteOn(62, 80, 400);

      expect(capturedEndMs(capture), 400);
      expect(
        capturedMidi(
          capture,
          speed: 1,
          startAt: 0,
        ).where((e) => e.d1 == 62).map((e) => e.at),
        [0.4, 0.4],
      );
    },
  );

  test('sem nada gravado, não agenda nada', () {
    expect(capturedMidi(PerformanceCapture(), speed: 1, startAt: 0), isEmpty);
    expect(capturedEndMs(PerformanceCapture()), 0);
  });
}
