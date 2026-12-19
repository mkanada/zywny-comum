import 'dart:math';

/// De onde vêm as sementes das rodadas (CT09). Quem abre uma rodada pede a semente
/// dela, como o relógio é pedido por quem abre a tela: o app sorteia de verdade
/// ([RandomSeedSource]); o roteiro de capturas passa um gerador fixo, para a mesma
/// versão do app dar as mesmas fotos.
abstract interface class SeedSource {
  /// A próxima semente: um inteiro não negativo (menor que 2^31).
  int next();
}

/// O sorteio do app: uma semente nova a cada rodada, como sempre foi.
final class RandomSeedSource implements SeedSource {
  RandomSeedSource() : _random = Random();

  final Random _random;

  @override
  int next() => _random.nextInt(1 << 31);
}
