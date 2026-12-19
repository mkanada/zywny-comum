import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_time/playing_time.dart';
import 'package:zywny_midi/midi_input_service.dart';

PlayedNote nota(double at, {bool on = true}) =>
    PlayedNote(pitch: 60, velocity: 80, channel: 0, on: on, atSeconds: at);

/// Entrega as notas ao medidor (o stream é assíncrono).
Future<void> tocar(
  StreamController<PlayedNote> teclado,
  List<PlayedNote> notas,
) async {
  for (final n in notas) {
    teclado.add(n);
  }
  await Future<void>.delayed(Duration.zero);
}

void main() {
  test('soma os intervalos entre notas tocadas', () async {
    final teclado = StreamController<PlayedNote>.broadcast();
    final medidor = PlayingTimeMeter()..start(teclado.stream);

    await tocar(teclado, [nota(0), nota(2), nota(4.5)]);

    expect(medidor.seconds, closeTo(4.5, 1e-9));
    await medidor.stop();
    await teclado.close();
  });

  test('uma pausa maior que o limite não entra no total', () async {
    final teclado = StreamController<PlayedNote>.broadcast();
    final medidor = PlayingTimeMeter()..start(teclado.stream);

    await tocar(teclado, [nota(0), nota(2), nota(100), nota(101)]);

    expect(medidor.seconds, closeTo(3, 1e-9));
    await medidor.stop();
    await teclado.close();
  });

  test('a soltura da tecla (note-off) não conta como toque', () async {
    final teclado = StreamController<PlayedNote>.broadcast();
    final medidor = PlayingTimeMeter()..start(teclado.stream);

    await tocar(teclado, [nota(0, on: false), nota(1, on: false)]);

    expect(medidor.seconds, 0);
    await medidor.stop();
    await teclado.close();
  });

  test('breakSegment faz o próximo toque começar do zero', () async {
    final teclado = StreamController<PlayedNote>.broadcast();
    final medidor = PlayingTimeMeter()..start(teclado.stream);

    await tocar(teclado, [nota(0), nota(2)]);
    medidor.breakSegment();
    await tocar(teclado, [nota(10)]);

    expect(medidor.seconds, closeTo(2, 1e-9));
    await medidor.stop();
    await teclado.close();
  });

  test('o limite de pausa pode ser outro', () async {
    final teclado = StreamController<PlayedNote>.broadcast();
    final medidor = PlayingTimeMeter(idleGap: 5)..start(teclado.stream);

    await tocar(teclado, [nota(0), nota(6), nota(8)]);

    expect(medidor.seconds, closeTo(2, 1e-9));
    await medidor.stop();
    await teclado.close();
  });
}
