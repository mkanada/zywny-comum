// TC13 — o registro da rodada (puro, sem Flutter): os valores padrão do
// veredito e do degrau, e a troca dos ids da coluna.

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/practice/practice_verdict_kind.dart';
import 'package:zywny_comum/practice/round_log.dart';

void main() {
  group('LoggedVerdict', () {
    test('os valores padrão são a passada (0) e nenhum id de coluna', () {
      const verdict = LoggedVerdict(
        kind: PracticeVerdictKind.correct,
        pitch: 60,
        deltaMs: -3,
        ms: 1200,
        measureIndex: 2,
        eventId: 'n1',
      );

      expect(verdict.attempt, 0);
      expect(verdict.targetIds, isEmpty);
      expect(verdict.eventId, 'n1');
    });

    test('withTargets troca só os ids da coluna', () {
      const wrong = LoggedVerdict(
        kind: PracticeVerdictKind.wrong,
        pitch: 61,
        deltaMs: 0,
        ms: 980,
        measureIndex: 4,
        attempt: 2,
      );

      final placed = wrong.withTargets(const ['n7', 'n8']);

      expect(placed.targetIds, ['n7', 'n8']);
      expect(placed.kind, PracticeVerdictKind.wrong);
      expect(placed.pitch, 61);
      expect(placed.deltaMs, 0);
      expect(placed.ms, 980);
      expect(placed.measureIndex, 4);
      expect(placed.eventId, isNull);
      expect(placed.attempt, 2);
      expect(wrong.targetIds, isEmpty, reason: 'o original não muda');
    });

    test('são iguais quando todos os campos são iguais', () {
      const a = LoggedVerdict(
        kind: PracticeVerdictKind.late,
        pitch: 64,
        deltaMs: 12.5,
        ms: 2000,
        measureIndex: 1,
        eventId: 'n3',
      );
      final b = const LoggedVerdict(
        kind: PracticeVerdictKind.late,
        pitch: 64,
        deltaMs: 12.5,
        ms: 2000,
        measureIndex: 1,
        eventId: 'n3',
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.withTargets(const ['x']), isNot(a));
    });
  });

  group('LoggedRung', () {
    test('o andamento padrão é nulo (só notas)', () {
      const rung = LoggedRung(
        measure: 5,
        first: 3,
        last: 5,
        attempt: 1,
        rungIndex: 0,
        rungCount: 3,
      );

      expect(rung.speed, isNull);
      expect(rung.rungIndex, 0);
      expect(rung.rungCount, 3);
    });

    test('um degrau com andamento guarda a fração e é igual a outro igual', () {
      const a = LoggedRung(
        measure: 7,
        first: 6,
        last: 7,
        attempt: 2,
        rungIndex: 2,
        rungCount: 3,
        speed: 0.75,
      );
      const b = LoggedRung(
        measure: 7,
        first: 6,
        last: 7,
        attempt: 2,
        rungIndex: 2,
        rungCount: 3,
        speed: 0.75,
      );

      expect(a.speed, 0.75);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a ==
            const LoggedRung(
              measure: 7,
              first: 6,
              last: 7,
              attempt: 2,
              rungIndex: 2,
              rungCount: 3,
            ),
        isFalse,
      );
    });
  });
}
