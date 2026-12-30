// JZ07 — o plano do clique, compasso a compasso em 4/4, 3/4 e 6/8.
import 'package:test/test.dart';
import 'package:zywny_music/click_plan.dart';

/// O compasso [bar] de [beats] tempos, um caractere por tempo: `X` forte, `x`
/// fraco, `.` mudo.
String _bar(ClickPlan plan, int bar, int beats) => [
  for (var k = 0; k < beats; k++)
    !plan.sounds(bar, k)
        ? '.'
        : plan.accents(bar, k)
        ? 'X'
        : 'x',
].join();

List<String> _bars(ClickPlan plan, int bars, int beats) => [
  for (var bar = 0; bar < bars; bar++) _bar(plan, bar, beats),
];

void main() {
  test('all: todos os tempos, com o forte no 1', () {
    expect(_bars(const ClickPlan.all(), 2, 4), ['Xxxx', 'Xxxx']);
    expect(_bar(const ClickPlan.all(), 0, 3), 'Xxx');
    expect(_bar(const ClickPlan.all(), 0, 2), 'Xx', reason: '6/8 da grade');
    expect(_bar(const ClickPlan.all(), 0, 6), 'Xxxxxx', reason: '6/8 escrito');
  });

  test('2-4: só o 2 e o 4, sem acento', () {
    expect(_bars(const ClickPlan.twoAndFour(), 2, 4), ['.x.x', '.x.x']);
  });

  test('farol sem grupos: só o 1; com grupos, o começo de cada um', () {
    expect(_bar(const ClickPlan.beacon(), 0, 4), 'X...');
    expect(_bar(const ClickPlan.beacon(), 3, 3), 'X..');
    expect(_bar(const ClickPlan.beacon(), 0, 6), 'X.....');
    expect(_bar(const ClickPlan.beacon([3, 2]), 0, 5), 'X..x.');
    expect(_bar(const ClickPlan.beacon([2, 2, 3]), 0, 7), 'X.x.x..');
  });

  test('none: nada', () {
    expect(_bar(const ClickPlan.none(), 0, 4), '....');
  });

  test('on/off: N compassos com clique e M sem, e de novo', () {
    expect(_bars(const ClickPlan.onOff(2, 1), 6, 3), [
      'Xxx',
      'Xxx',
      '...',
      'Xxx',
      'Xxx',
      '...',
    ]);
    expect(_bars(const ClickPlan.onOff(1, 1), 3, 2), ['Xx', '..', 'Xx']);
  });

  test('compara pelo que soa', () {
    expect(const ClickPlan.onOff(4, 4), const ClickPlan.onOff(4, 4));
    expect(const ClickPlan.onOff(4, 4), isNot(const ClickPlan.onOff(4, 2)));
    expect(const ClickPlan.beacon([3, 2]), const ClickPlan.beacon([3, 2]));
    expect(const ClickPlan.all(), isNot(const ClickPlan.none()));
  });
}
