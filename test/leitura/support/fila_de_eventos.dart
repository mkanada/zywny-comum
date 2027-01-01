import 'package:flutter_test/flutter_test.dart';

/// Uma volta na fila de eventos: entrega ao app a tecla que o laço acabou de
/// mandar. É a espera dos laços de simulação (o pianista, o aluno virtual), que a
/// repetem milhares de vezes; o `pumpEventQueue()` puro dá 20 voltas a cada
/// chamada, e no aluno virtual isso era quase todo o tempo do teste.
///
/// Fora dos laços, e sempre que o teste afirma que algo **não** aconteceu, use o
/// `pumpEventQueue()`: com uma volta só, o que ainda está na fila passaria batido.
Future<void> umaVoltaDaFila() => pumpEventQueue(times: 1);
