import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/exercise_texts.dart';

void main() {
  legendaDaRodadaTests();
  linhaDoPasseTests();
}

void legendaDaRodadaTests() {
  group('legendaDaRodada', () {
    test('sem tom e sem escada, só o número da rodada', () {
      expect(
        legendaDaRodada(rodada: 2, ladder: null, tom: null, planejadas: null),
        'rodada 2',
      );
    });

    test('sem tom, a escada vem depois do número', () {
      expect(
        legendaDaRodada(rodada: 2, ladder: '×2', tom: null, planejadas: 4),
        'rodada 2 · ×2',
      );
    });

    test('com tom e rodadas planejadas', () {
      expect(
        legendaDaRodada(
          rodada: 2,
          ladder: null,
          tom: 'Sol maior',
          planejadas: 4,
        ),
        'Em Sol maior · rodada 2 de 4',
      );
    });

    test('com tom e sem rodadas planejadas', () {
      expect(
        legendaDaRodada(
          rodada: 3,
          ladder: null,
          tom: 'Dó maior',
          planejadas: null,
        ),
        'Em Dó maior · rodada 3',
      );
    });
  });
}

void linhaDoPasseTests() {
  group('linhaDoPasse', () {
    test('sem veredito, não há linha', () {
      expect(linhaDoPasse(null), isNull);
    });

    test('exercício passado vem com o prefixo', () {
      const verdict = PassVerdict(
        roundPassed: true,
        streak: 3,
        exercisePassed: true,
        reason: '3 de 3 rodadas seguidas',
      );
      expect(
        linhaDoPasse(verdict),
        'Exercício passado · 3 de 3 rodadas seguidas',
      );
    });

    test('exercício não passado sai só com o motivo', () {
      const verdict = PassVerdict(
        roundPassed: false,
        streak: 1,
        exercisePassed: false,
        reason: '1 de 3 rodadas seguidas',
      );
      expect(linhaDoPasse(verdict), '1 de 3 rodadas seguidas');
    });
  });
}
