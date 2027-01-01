// EC03 — o plano do eco na rodada (lib/leitura/course/exercise/echo_plan.dart): de que
// trecho é cada compasso, se é de ouça ou de toque, e o começo e o fim de cada
// trecho. Puro: não abre o Verovio.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/echo_plan.dart';

/// Dois trechos: o 0 com dois compassos (ouça 0 e 1, toque 2 e 3) e o 1 com um
/// (ouça 4, toque 5). Os compassos de ouça vêm antes dos de toque, seguidos.
EchoPlan _plan() => EchoPlan(
  chunks: const [
    EchoChunk(calls: [0, 1], answers: [2, 3]),
    EchoChunk(calls: [4], answers: [5]),
  ],
);

void main() {
  group('de que trecho é cada compasso', () {
    test('ouça e toque de um trecho apontam o mesmo trecho', () {
      final plan = _plan();
      expect(plan.chunkOf(0), 0);
      expect(plan.chunkOf(3), 0);
      expect(plan.chunkOf(4), 1);
      expect(plan.chunkOf(5), 1);
    });

    test('um compasso fora dos trechos não tem trecho', () {
      expect(_plan().chunkOf(6), isNull);
      expect(_plan().chunkOf(-1), isNull);
    });

    test('ouça ou toque, e nunca os dois', () {
      final plan = _plan();
      expect(plan.isCall(1), isTrue);
      expect(plan.isAnswer(1), isFalse);
      expect(plan.isCall(2), isFalse);
      expect(plan.isAnswer(2), isTrue);
      expect(plan.isCall(6), isFalse);
      expect(plan.isAnswer(6), isFalse);
    });
  });

  group('o começo e o fim de um trecho', () {
    test('do primeiro ouça ao último toque, para qualquer compasso dele', () {
      final plan = _plan();
      expect(plan.spanOf(0), (first: 0, last: 3));
      expect(plan.spanOf(2), (first: 0, last: 3));
      expect(plan.spanOf(5), (first: 4, last: 5));
    });

    test('fora de trecho, nenhum começo', () {
      expect(_plan().spanOf(9), isNull);
    });
  });

  group('igualdade', () {
    test('os mesmos trechos são iguais, com o mesmo hash', () {
      final a = _plan();
      final b = _plan();
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.chunks.first, const EchoChunk(calls: [0, 1], answers: [2, 3]));
    });

    test('um compasso a mais ou a menos faz outro plano', () {
      final other = EchoPlan(
        chunks: const [
          EchoChunk(calls: [0, 1], answers: [2, 3]),
          EchoChunk(calls: [4], answers: [6]),
        ],
      );
      expect(other == _plan(), isFalse);
    });
  });
}
