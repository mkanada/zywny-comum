// Tela acesa enquanto há exercício aberto. O `WakelockPlus` é um liga/desliga
// global, não uma conta: com duas telas de exercício seguidas (o "Ache a nota" e,
// logo depois, a música; um treino curto que fecha e outro que abre) o `dispose`
// da tela que sai, que corre depois do `initState` da que entra, apagava o
// wakelock e o celular entrava em economia de energia no meio do treino. Aqui cada
// tela segura a tela acesa ([ScreenAwake.acquire]) e a solta ([release]); o
// wakelock só desliga quando ninguém mais a segura.
import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class ScreenAwake {
  ScreenAwake._();

  static int _holds = 0;

  static Future<void> Function(bool on) _apply = _wakelock;

  static Future<void> _wakelock(bool on) =>
      on ? WakelockPlus.enable() : WakelockPlus.disable();

  /// Quantas telas seguram a tela acesa agora.
  static int get holds => _holds;

  /// Uma tela passa a segurar a tela acesa; a primeira liga o wakelock.
  static void acquire() {
    _holds++;
    if (_holds == 1) _set(true);
  }

  /// Uma tela solta o que segurou; a última desliga o wakelock. Soltar sem ter
  /// segurado não faz nada.
  static void release() {
    if (_holds == 0) return;
    _holds--;
    if (_holds == 0) _set(false);
  }

  static void _set(bool on) {
    _apply(
      on,
    ).catchError((Object e) => debugPrint('exercício: tela acesa falhou ($e)'));
  }

  /// Troca o wakelock por [apply] e zera a conta (só nos testes).
  @visibleForTesting
  static void debugReset([Future<void> Function(bool on)? apply]) {
    _holds = 0;
    _apply = apply ?? _wakelock;
  }
}
