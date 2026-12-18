// Motor de animação de destaque (A02a): N notas, cada uma na sua fase.
//
// Sem `Ticker`, sem widget, sem `DateTime.now()`: o tempo é sempre um
// argumento (`Duration` desde uma origem qualquer do chamador), o que torna o
// motor determinístico e testável com tempo simulado. Quem dirige o relógio
// é o `ScoreCubit`.
//
// Cada nota tem o próprio estado `{início, fases, cor, curva}` num mapa
// `id -> estado`. Não há agrupamento por instante: iniciar (ou reiniciar) uma
// nota não toca nas outras — o que o projeto anterior (Lottie) não permitia.
//
// Fases de uma nota (durações zero são válidas):
//   attack : base  -> cor        (com a curva)
//   hold   : cor constante
//   release: cor   -> base       (com a curva)
//
// INTERPOLAÇÃO: `Color.lerp`, em sRGB direto, por canal — o mesmo cálculo
// que os testes fazem à mão. A curva é aplicada ao **parâmetro** `t` da fase
// (`lerp(a, b, curve(t))`), nunca ao resultado.
library;

import 'dart:ui' as ui;

import 'package:flutter/animation.dart';

/// Parâmetros de um destaque.
class HighlightSpec {
  const HighlightSpec({
    required this.color,
    required this.baseColor,
    this.attack = Duration.zero,
    this.hold = Duration.zero,
    this.release = const Duration(milliseconds: 300),
    this.curve = Curves.easeOut,
    this.cue = false,
  });

  /// Marca do player ("a nota é agora"): não substitui um destaque do host
  /// em curso na mesma nota (ver [HighlightEngine.start]).
  final bool cue;

  /// A cor de destaque (a de `hold`).
  final ui.Color color;

  /// A cor de repouso do nó: a original resolvida da cena (com `@color` do
  /// MEI, se houver), ou a cor "fixa" que o host definiu. É a origem do
  /// `attack` e o destino do `release`.
  final ui.Color baseColor;

  final Duration attack;
  final Duration hold;
  final Duration release;
  final Curve curve;
}

/// A partir de quanto tempo até o `release` o `hold` conta como "para sempre"
/// (a marca do player usa 365 dias até o `off`): nada muda na tela até alguém
/// chamar `stop`, então o relógio pode parar de pedir quadros.
const _kSteadyHold = Duration(days: 100);

class _Entry {
  _Entry(this.start, HighlightSpec spec)
    : color = spec.color,
      base = spec.baseColor,
      attackUs = spec.attack.inMicroseconds,
      curve = spec.curve,
      cue = spec.cue {
    releaseStart = start + spec.attack + spec.hold;
    releaseUs = spec.release.inMicroseconds;
    releaseCurve = spec.curve;
  }

  final Duration start;
  final ui.Color color;
  ui.Color base;
  final int attackUs;
  final Curve curve;
  final bool cue;

  /// Início e duração do `release`; um `stop` antecipado os substitui.
  late Duration releaseStart;
  late int releaseUs;
  late Curve releaseCurve;

  /// Cor de partida do `release` — `null` é a cor de destaque (release
  /// natural); num `stop` antecipado é a cor do instante do `stop`.
  ui.Color? releaseFrom;

  /// A cor e o halo já não mudam: o `attack` acabou e o `release` está muito
  /// longe (só um `stop` o aproxima).
  bool isSteadyAt(Duration now) =>
      (now - start).inMicroseconds >= attackUs &&
      releaseStart - now > _kSteadyHold;

  /// Intensidade do halo em [now] (0–1: some fora da janela ativa), na mesma
  /// fase de [colorAt] mas sem se misturar com [base] — o halo é sempre na
  /// cor de destaque, só a força dele sobe no `attack` e desce no `release`.
  double _haloIntensity(Duration now) {
    final elapsed = (now - start).inMicroseconds;
    if (elapsed < 0) {
      return 0;
    }
    if (now < releaseStart) {
      return elapsed < attackUs ? curve.transform(elapsed / attackUs) : 1.0;
    }
    final into = (now - releaseStart).inMicroseconds;
    if (into >= releaseUs) {
      return 0;
    }
    return 1.0 - releaseCurve.transform(into / releaseUs);
  }

  /// Cor do halo em [now]: [color] com a intensidade acima como alfa; `null`
  /// fora da janela ativa.
  ui.Color? haloAt(Duration now) {
    final intensity = _haloIntensity(now);
    if (intensity <= 0) {
      return null;
    }
    return color.withValues(alpha: color.a * intensity);
  }

  /// Cor da nota em [now]; `null` quando a animação já terminou.
  ui.Color? colorAt(Duration now) {
    final elapsed = (now - start).inMicroseconds;
    if (elapsed < 0) {
      return base;
    }
    if (now < releaseStart) {
      if (elapsed < attackUs) {
        return ui.Color.lerp(base, color, curve.transform(elapsed / attackUs));
      }
      return color;
    }
    final into = (now - releaseStart).inMicroseconds;
    if (into >= releaseUs) {
      return null;
    }
    return ui.Color.lerp(
      releaseFrom ?? color,
      base,
      releaseCurve.transform(into / releaseUs),
    );
  }
}

/// Estado de todas as notas acesas e o cálculo da cor de cada uma.
class HighlightEngine {
  final Map<String, _Entry> _entries = {};

  // Resultado reaproveitado entre chamadas de `colorsAt`: nada é alocado por
  // frame além dos `Color` interpolados.
  final Map<String, ui.Color> _colors = {};
  final List<String> _finished = [];
  final List<String> _pendingRemoval = [];
  final Map<String, ui.Color> _halos = {};

  /// Nenhuma nota ativa: o dono do relógio pode parar o `Ticker`.
  bool get isIdle => _entries.isEmpty;

  /// Há notas acesas, mas nenhuma muda de cor sozinha em [now] (todas no
  /// `hold` "para sempre"): o dono do relógio pode parar o `Ticker` e religá-lo
  /// quando um `stop` ou um destaque novo mudar o motor. Parado, o app não
  /// redesenha a cena a cada quadro à toa (na Web, cada quadro repinta tudo).
  bool isSteadyAt(Duration now) =>
      _entries.isNotEmpty && _entries.values.every((e) => e.isSteadyAt(now));

  /// Quantas notas estão acesas (em qualquer fase).
  int get activeCount => _entries.length;

  bool isActive(String id) => _entries.containsKey(id);

  /// Os ids acesos (em qualquer fase). Visão viva: não modifique o motor
  /// enquanto itera.
  Iterable<String> get activeIds => _entries.keys;

  /// Acende [id] em [now]. Se já estava acesa, **reinicia** a própria
  /// animação (do início do `attack`) sem tocar em nenhuma outra.
  ///
  /// Exceção: uma marca do player ([HighlightSpec.cue]) não substitui um
  /// destaque do host ainda ativo (em qualquer fase) — a nota certa tocada um
  /// pouco antes do tempo fica na cor de certa, em vez de a marca acesa
  /// depois cobri-la até o fim da nota. Devolve se acendeu.
  bool start(String id, HighlightSpec spec, Duration now) {
    final current = _entries[id];
    if (spec.cue && current != null && !current.cue) {
      return false;
    }
    _entries[id] = _Entry(now, spec);
    return true;
  }

  /// Antecipa o `release` de [id] para [at], a partir da cor que ela tem
  /// nesse instante (sem salto). [release] e [curve] substituem os do
  /// destaque. Se a nota já está em `release` desde antes de [at], o
  /// `release` em andamento é mantido. Id que não está ativo é ignorado.
  ///
  /// Diferença do esboço do plano: [at] é posicional e obrigatório — o motor
  /// não tem relógio, então "agora" tem que vir de fora.
  ///
  /// Com [cue] (o `off` do player), um destaque do host fica como está: ele
  /// tem o próprio `release`.
  void stop(
    String id,
    Duration at, {
    Duration? release,
    Curve? curve,
    bool cue = false,
  }) {
    final entry = _entries[id];
    if (entry == null || at >= entry.releaseStart || (cue && !entry.cue)) {
      return;
    }
    final from = entry.colorAt(at) ?? entry.base;
    entry.releaseFrom = from;
    entry.releaseStart = at;
    if (release != null) {
      entry.releaseUs = release.inMicroseconds;
    }
    if (curve != null) {
      entry.releaseCurve = curve;
    }
  }

  /// [stop] em todas as notas ativas.
  void stopAll(Duration at, {Duration? release, Curve? curve}) {
    for (final id in _entries.keys.toList()) {
      stop(id, at, release: release, curve: curve);
    }
  }

  /// Muda a cor de repouso de [id] enquanto ela anima (o `setColor` do
  /// controller). Id que não está ativo é ignorado.
  void rebase(String id, ui.Color base) => _entries[id]?.base = base;

  /// Apaga tudo **agora**, sem fade.
  void clear() {
    _entries.clear();
    _colors.clear();
    _pendingRemoval.clear();
    _halos.clear();
  }

  /// Cor de cada nota ativa em [now], só das ativas.
  ///
  /// O mapa devolvido é **reaproveitado**: vale até a próxima chamada e não
  /// deve ser modificado nem guardado. Uma nota cujo `release` termina é
  /// devolvida uma última vez com **exatamente** a `baseColor`, e sai do
  /// motor (e do mapa) na chamada seguinte.
  Map<String, ui.Color> colorsAt(Duration now) {
    for (final id in _pendingRemoval) {
      _colors.remove(id);
    }
    _pendingRemoval.clear();
    for (final entry in _entries.entries) {
      final color = entry.value.colorAt(now);
      if (color == null) {
        _colors[entry.key] = entry.value.base;
        _finished.add(entry.key);
      } else {
        _colors[entry.key] = color;
      }
    }
    if (_finished.isNotEmpty) {
      for (final id in _finished) {
        _entries.remove(id);
        _pendingRemoval.add(id);
      }
      _finished.clear();
    }
    return _colors;
  }

  /// Cor do halo (a de destaque, com o alfa subindo no `attack` e caindo no
  /// `release` — nunca misturada com [_Entry.base]) de cada nota com halo
  /// visível em [now]. Ids fora da janela ativa não aparecem. Chame depois
  /// de [colorsAt] no mesmo [now], para refletir as notas já concluídas.
  Map<String, ui.Color> haloColorsAt(Duration now) {
    _halos.clear();
    for (final entry in _entries.entries) {
      final color = entry.value.haloAt(now);
      if (color != null) {
        _halos[entry.key] = color;
      }
    }
    return _halos;
  }
}
