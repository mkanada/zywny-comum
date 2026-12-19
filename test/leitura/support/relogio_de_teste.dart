// O relógio do app nos testes (CT05c): um dia fixo, e o tempo só anda quando o
// teste manda (`advance`).
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_clock/zywny_clock.dart';

/// Um relógio para o teste, começando num dia fixo.
ManualClock relogioDeTeste() => ManualClock(DateTime(2026, 11, 25, 10));

/// Põe o [relogio] no instante [segundos], contados do começo dele (só anda para
/// a frente, como o relógio).
void irPara(ManualClock relogio, double segundos) => relogio.advance(
  Duration(microseconds: (segundos * 1e6).round()) - relogio.elapsed,
);

/// Anda o [relogio] e o quadro em [d] juntos: os timers do Cubit são do relógio,
/// e o quadro sozinho não os dispara. Um quadro a mais deixa o desenho refazer-se.
Future<void> passar(
  WidgetTester tester,
  ManualClock relogio,
  Duration d,
) async {
  relogio.advance(d);
  await tester.pump(d);
  await tester.pump();
}
