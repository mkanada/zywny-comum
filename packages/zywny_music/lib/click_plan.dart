// JZ07 (A06) — o plano do clique: em que tempos o metrônomo soa durante a
// música, em que compassos, e onde vai o acento. Dart puro e imutável; quem
// gera o clique (o `TimedRoundRunner`, o executor de partitura, o `play-chord`
// com tempo) pergunta aqui. A contagem inicial não passa por aqui: soa sempre
// inteira.

import 'package:meta/meta.dart';

/// Como o metrônomo soa (`click:` do formato).
enum ClickMode {
  /// Todos os tempos, com acento no 1.
  all,

  /// Só no 2 e no 4, sem acento (só em 4/4).
  twoAndFour,

  /// Só no começo de cada grupo do compasso ([ClickPlan.groups]); o acento
  /// fica no 1.
  beacon,

  /// Nenhum clique.
  none,

  /// Soa por [ClickPlan.on] compassos e some por [ClickPlan.off], e de novo.
  onOff,
}

@immutable
class ClickPlan {
  const ClickPlan.all()
    : mode = ClickMode.all,
      groups = const [],
      on = 0,
      off = 0;

  const ClickPlan.twoAndFour()
    : mode = ClickMode.twoAndFour,
      groups = const [],
      on = 0,
      off = 0;

  /// [groups] são os tempos de cada grupo (`[3, 2]` no 5/4); sem eles, o
  /// compasso é um grupo só e o clique fica no 1.
  const ClickPlan.beacon([this.groups = const []])
    : mode = ClickMode.beacon,
      on = 0,
      off = 0;

  const ClickPlan.none()
    : mode = ClickMode.none,
      groups = const [],
      on = 0,
      off = 0;

  const ClickPlan.onOff(this.on, this.off)
    : mode = ClickMode.onOff,
      groups = const [];

  final ClickMode mode;

  /// Os grupos do [ClickMode.beacon].
  final List<int> groups;

  /// Os compassos com clique e sem ele, do [ClickMode.onOff].
  final int on;
  final int off;

  /// O tempo [beat] (base 0, dentro do compasso) do compasso [bar] (base 0, a
  /// contar do primeiro da música) tem clique?
  bool sounds(int bar, int beat) => switch (mode) {
    ClickMode.all => true,
    ClickMode.twoAndFour => beat == 1 || beat == 3,
    ClickMode.beacon => _startsGroup(beat),
    ClickMode.none => false,
    ClickMode.onOff => bar % (on + off) < on,
  };

  /// Esse clique é o forte? Só o do tempo 1, onde ele soa.
  bool accents(int bar, int beat) => beat == 0 && sounds(bar, beat);

  bool _startsGroup(int beat) {
    var start = 0;
    for (final size in groups) {
      if (beat == start) return true;
      start += size;
    }
    return beat == 0;
  }

  @override
  bool operator ==(Object other) =>
      other is ClickPlan &&
      other.mode == mode &&
      other.on == on &&
      other.off == off &&
      other.groups.length == groups.length &&
      Iterable<int>.generate(groups.length)
          .every((i) => other.groups[i] == groups[i]);

  @override
  int get hashCode => Object.hash(mode, on, off, Object.hashAll(groups));

  @override
  String toString() => switch (mode) {
    ClickMode.onOff => 'ClickPlan(on $on, off $off)',
    ClickMode.beacon => 'ClickPlan(farol $groups)',
    _ => 'ClickPlan(${mode.name})',
  };
}

/// A mensagem do `click: 2-4` fora do 4/4 ([time] é o compasso achado), do
/// `--render` e da rodada.
String twoAndFourError(String time) =>
    '`click: 2-4` só vale em 4/4, e a peça é em $time: use `all` ou `farol`.';
