// A tela fica acesa enquanto alguma tela de exercício a segura: a que sai não
// apaga o wakelock da que entrou (o `dispose` de uma corre depois do `initState`
// da outra).
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/ui/screen_awake.dart';

void main() {
  late List<bool> calls;

  setUp(() {
    calls = [];
    ScreenAwake.debugReset((on) async => calls.add(on));
  });
  tearDown(ScreenAwake.debugReset);

  test('a primeira tela liga, a última desliga', () {
    ScreenAwake.acquire();
    ScreenAwake.release();
    expect(calls, [true, false]);
  });

  test('uma tela que entra antes de a outra sair mantém a tela acesa', () {
    ScreenAwake.acquire(); // o "Ache a nota"
    ScreenAwake.acquire(); // a música abre
    ScreenAwake.release(); // o dispose do "Ache a nota", depois
    expect(calls, [true]);
    expect(ScreenAwake.holds, 1);
    ScreenAwake.release();
    expect(calls, [true, false]);
  });

  test('soltar sem ter segurado não desliga nem fica negativo', () {
    ScreenAwake.release();
    expect(calls, isEmpty);
    expect(ScreenAwake.holds, 0);
    ScreenAwake.acquire();
    expect(calls, [true]);
  });
}
