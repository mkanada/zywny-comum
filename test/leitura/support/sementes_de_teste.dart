import 'package:zywny_comum/leitura/course/seed_source.dart';

/// As sementes de um teste (CT09): uma sequência a partir de [primeira], sem sorteio.
/// A primeira tela de exercício que pede uma semente recebe [primeira], como o
/// `Random(primeira)` que os testes passavam antes; cada pedido seguinte, a próxima.
final class SementesDeTeste implements SeedSource {
  SementesDeTeste([this._proxima = 7]);

  int _proxima;

  @override
  int next() => _proxima++;
}
