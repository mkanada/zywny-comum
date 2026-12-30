import 'dart:math' show min;

import 'package:meta/meta.dart';

import 'chord.dart';
import 'transposition.dart' show TranspositionRange;

/// Nota mais grave em que uma 3ª pode começar sem embolar: Dó3 (Rawlins,
/// cap. 7). Ver [hasMuddyLowThird].
const kLowestThirdMidi = 48;

/// Os moldes de voicing (EX00, seção Voicing).
enum VoicingShape {
  close,
  shell17,
  shell13,
  sevenThree,
  sevenThreeExt,
  rootlessA,
  rootlessB,
  block,
  quartal,
  soWhat,
  tenth,
  upperTriad,
  twoHand5,
  drop2,
  splitExt,

  /// Duas mãos, posição A (método, cap. 10): 1 · 3 7 9; na dominante,
  /// 1 · b7 3 13.
  twoHandA,

  /// Duas mãos, posição B (notas-guia trocadas): 1 · 7 3 5; na dominante,
  /// 1 · 3 b7 9.
  twoHandB,

  /// Três notas: 3, 7 e uma cor, ou 7, 3 e a cor.
  rootless3,

  /// O "So What" do método: 9 5 1 11 13.
  soWhat9,

  /// O acorde de 6ª, ou o diminuto da escala, fechado.
  sixthDim,

  /// O mesmo em drop 2.
  sixthDimDrop2,

  /// Cinco vozes (método, cap. 19): 3 7 · 9 5 1; na dominante, b7 3 · 13 9 5.
  fiveVoice,
}

/// Os moldes em que a **ordem** das notas, de baixo para cima, define o molde
/// (D-EXE-ACORDE, JZ05): o rootless A e o B têm as mesmas classes, e o drop 2
/// tem as do acorde fechado. Os outros são lidos como conjunto.
const kOrderedShapes = <VoicingShape>{
  VoicingShape.rootlessA,
  VoicingShape.rootlessB,
  VoicingShape.drop2,
  VoicingShape.soWhat,
  VoicingShape.twoHandA,
  VoicingShape.twoHandB,
  VoicingShape.rootless3,
  VoicingShape.soWhat9,
  VoicingShape.sixthDim,
  VoicingShape.sixthDimDrop2,
  VoicingShape.fiveVoice,
};

/// Qual nota do acorde está embaixo. `any` = qualquer inversão vale.
enum Inversion { any, root, first, second, third }

/// O que [readVoicing] tirou de um conjunto de notas tocadas.
@immutable
class VoicingReading {
  const VoicingReading({
    required this.shapes,
    required this.inversion,
    required this.centre,
  });

  /// Os moldes que batem: pelas classes de altura ou, nos de [kOrderedShapes]
  /// lidos com a ordem, pela sequência de baixo para cima. Vários, quando o
  /// mesmo conjunto serve a mais de um (o `close` e o `block` de quatro notas).
  final Set<VoicingShape> shapes;

  /// A nota mais grave pela fundamental, a 3ª, a 5ª ou a 7ª; `any` se não é
  /// nenhuma delas.
  final Inversion inversion;

  /// O centro da região, em MIDI (a média da mais grave e da mais aguda).
  final int centre;
}

/// A faixa em que um acorde cabe (a mais grave e a mais aguda, em MIDI), se
/// há, o acorde anterior, para escolher o voicing mais perto dele, e se a
/// ordem dos moldes de [kOrderedShapes] vale.
class VoicingBounds {
  const VoicingBounds({
    required this.lowest,
    required this.highest,
    this.near,
    this.ordered = true,
  });

  final int lowest;
  final int highest;
  final List<int>? near;

  /// Com falso, um molde de [kOrderedShapes] pode sair em outra rotação, como
  /// os outros (`voice-order: false`).
  final bool ordered;
}

/// Constrói alturas MIDI concretas para o acorde, de [lowest] a [highest].
///
/// O molde diz quais notas entram, e [inversion] qual fica embaixo. O
/// voicing que sobra é o de menor [voiceLeadingDistance] até [near] (o
/// voicing anterior); sem [near], o de centro mais perto do meio da faixa.
///
/// Num acorde com baixo (`F/G`), o baixo manda sobre a [inversion]. Nos
/// moldes que põem outra nota embaixo, `root` pede essa nota: no `upperTriad`,
/// a 7ª; no `drop2`, a 5ª, que desce uma oitava. Num molde sem a nota pedida,
/// fica a primeira nota do molde embaixo. O molde `tenth` cai para a
/// fundamental mais a 7ª se a 10ª não couber.
///
/// Nos moldes de [kOrderedShapes], o voicing sai na ordem do molde (no drop 2,
/// com [Inversion.any], numa das quatro posições dele; [Inversion.root] é a de
/// sempre, com a 5ª embaixo). Com [VoicingBounds.ordered] falso, a ordem não
/// vale.
List<int> buildVoicing(
  ChordSymbol chord, {
  VoicingShape shape = VoicingShape.close,
  Inversion inversion = Inversion.root,
  required VoicingBounds bounds,
}) {
  final lowest = bounds.lowest;
  final highest = bounds.highest;
  final near = bounds.near;
  final offsets = _shapeOffsets(chord, shape);
  if (offsets == null) {
    throw ArgumentError(
      '$shape não cabe em `${chord.label(ChordNotation.american)}`: o acorde '
      'não tem a nota que o molde pede.',
    );
  }
  final voicings = _voicingsOf(chord, offsets, (
    shape: shape,
    inversion: inversion,
    range: (lowest: lowest, highest: highest),
  ), ordered: bounds.ordered);
  if (voicings.isEmpty) {
    if (shape == VoicingShape.tenth) {
      return buildVoicing(
        chord,
        shape: chord.seventh == null
            ? VoicingShape.close
            : VoicingShape.shell17,
        inversion: inversion,
        bounds: bounds,
      );
    }
    throw ArgumentError(
      '$shape de `${chord.label(ChordNotation.american)}` não cabe entre '
      '$lowest e $highest.',
    );
  }
  return _closest(voicings, bounds, near);
}

/// O voicing de menor [voiceLeadingDistance] até [near]; sem ele, o de centro
/// mais perto do meio da faixa.
List<int> _closest(
  List<List<int>> voicings,
  VoicingBounds bounds,
  List<int>? near,
) {
  final middle = (bounds.lowest + bounds.highest) / 2;
  num score(List<int> voicing) => near == null
      ? ((voicing.first + voicing.last) / 2 - middle).abs()
      : voiceLeadingDistance(voicing, near);
  voicings.sort((a, b) => score(a).compareTo(score(b)));
  return voicings.first;
}

/// Os graus que um voicing escrito por lista (`voicing: [b7, b9, 3, b13]`) pode
/// ter, em semitons a partir da fundamental.
const kVoicingDegrees = <String, int>{
  '1': 0,
  'b9': 1,
  '2': 2,
  '9': 2,
  '#9': 3,
  'b3': 3,
  '3': 4,
  '4': 5,
  '11': 5,
  '#11': 6,
  'b5': 6,
  '5': 7,
  '#5': 8,
  'b13': 8,
  '6': 9,
  '13': 9,
  'bb7': 9,
  'b7': 10,
  '7': 11,
};

/// Como [buildVoicing], com o molde escrito pelos graus, de baixo para cima
/// (todos de [kVoicingDegrees]). O baixo da barra entra como nos outros.
List<int> buildDegreeVoicing(
  ChordSymbol chord,
  List<String> degrees, {
  required VoicingBounds bounds,
}) {
  final range = (lowest: bounds.lowest, highest: bounds.highest);
  final voicings = bounds.ordered
      ? _placeStacks(chord, [_bassOn(chord, _degreeStack(degrees))], range)
      : _placements(chord, _degreeStack(degrees), (
          shape: VoicingShape.close,
          inversion: Inversion.any,
          range: range,
        ));
  if (voicings.isEmpty) {
    throw ArgumentError(
      '${degrees.join(' ')} de `${chord.label(ChordNotation.american)}` não '
      'cabe entre ${bounds.lowest} e ${bounds.highest}.',
    );
  }
  return _closest(voicings, bounds, bounds.near);
}

/// A ordem de um molde escrito por graus, em classes de altura de baixo para
/// cima.
List<int> degreeOrder(ChordSymbol chord, List<String> degrees) => [
  for (final o in _bassOn(chord, _degreeStack(degrees))) _mod12(chord.root + o),
];

/// Se [pitches] são o voicing escrito por [degrees]: pela sequência de baixo
/// para cima, sem nota dobrada, ou, sem [ordered], só pelo conjunto.
bool matchesDegrees(
  List<int> pitches,
  ChordSymbol chord,
  List<String> degrees, {
  bool ordered = true,
}) {
  final sorted = [...pitches]..sort();
  final order = degreeOrder(chord, degrees);
  if (ordered) return _sameOrder(order, [for (final p in sorted) p % 12]);
  final played = {for (final p in sorted) p % 12};
  return played.length == order.length && played.containsAll(order);
}

/// Os semitons dos graus, cada um na primeira altura acima do anterior.
List<int> _degreeStack(List<String> degrees) => _stackUp([
  for (final degree in degrees)
    kVoicingDegrees[degree] ??
        (throw ArgumentError.value(degree, 'degrees', 'grau desconhecido')),
]);

/// [notes] de baixo para cima: cada uma sobe de oitava até passar a anterior.
List<int> _stackUp(List<int> notes) {
  final out = <int>[];
  for (var note in notes) {
    while (out.isNotEmpty && note <= out.last) {
      note += 12;
    }
    out.add(note);
  }
  return out;
}

List<int> _bassOn(ChordSymbol chord, List<int> stack) {
  final bass = chord.bass;
  return bass == null ? stack : _onBass(stack, _mod12(bass - chord.root));
}

/// Soma dos menores deslocamentos (em semitons) emparelhando as vozes de [a]
/// e [b] em ordem de altura. Voz a mais ou a menos custa a distância até a
/// nota mais próxima do outro lado. É o "mínimo de movimento" do PFA 3.
int voiceLeadingDistance(List<int> a, List<int> b) {
  final x = [...a]..sort();
  final y = [...b]..sort();
  final paired = min(x.length, y.length);
  var total = 0;
  for (var i = 0; i < paired; i++) {
    total += (x[i] - y[i]).abs();
  }
  for (var i = paired; i < x.length; i++) {
    total += _nearest(x[i], y);
  }
  for (var i = paired; i < y.length; i++) {
    total += _nearest(y[i], x);
  }
  return total;
}

/// As ordens que valem para um molde de [kOrderedShapes], em classes de altura
/// de baixo para cima; a primeira é a do molde como o [buildVoicing] a escreve.
/// O drop 2 e a 6ª/diminuta têm quatro (uma por posição do acorde fechado); o
/// de três notas, duas; os outros, uma.
/// Vazia se o molde não tem ordem ou o acorde não tem o que ele pede.
List<List<int>> voicingOrders(ChordSymbol chord, VoicingShape shape) => [
  for (final stack in _orderedStacks(chord, shape))
    [for (final o in stack) _mod12(chord.root + o)],
];

/// Lê um conjunto de notas tocadas: quais moldes batem, a inversão e o
/// centro da região. Não exige que o conjunto seja um voicing do app. Com
/// [ordered], os moldes de [kOrderedShapes] pedem a sequência de baixo para
/// cima, sem nota dobrada; sem ele, só o conjunto, como os outros.
VoicingReading readVoicing(
  List<int> pitches,
  ChordSymbol chord, {
  bool ordered = true,
}) {
  final sorted = [...pitches]..sort();
  final played = {for (final p in sorted) p % 12};
  final shapes = <VoicingShape>{};
  for (final shape in VoicingShape.values) {
    final offsets = _shapeOffsets(chord, shape);
    if (offsets == null) continue;
    if (ordered && kOrderedShapes.contains(shape)) {
      final sequence = [for (final p in sorted) p % 12];
      if (voicingOrders(chord, shape).any((o) => _sameOrder(o, sequence))) {
        shapes.add(shape);
      }
      continue;
    }
    final expected = {for (final o in offsets) _mod12(chord.root + o)};
    final bass = chord.bass;
    if (bass != null) expected.add(bass);
    if (expected.length == played.length && expected.containsAll(played)) {
      shapes.add(shape);
    }
  }
  final lowestRel = _mod12(sorted.first % 12 - chord.root);
  final inversion = switch (lowestRel) {
    0 => Inversion.root,
    final r when r == chord.third => Inversion.first,
    final r when r == chord.fifth => Inversion.second,
    final r when r == chord.seventh => Inversion.third,
    _ => Inversion.any,
  };
  return VoicingReading(
    shapes: shapes,
    inversion: inversion,
    centre: (sorted.first + sorted.last) ~/ 2,
  );
}

/// Há uma 3ª (3 ou 4 semitons) começando abaixo de [kLowestThirdMidi]? Em
/// grave, ela embola no piano (Rawlins, cap. 7).
bool hasMuddyLowThird(List<int> pitches) {
  for (var i = 0; i < pitches.length; i++) {
    for (var j = i + 1; j < pitches.length; j++) {
      final gap = (pitches[i] - pitches[j]).abs();
      final low = min(pitches[i], pitches[j]);
      if ((gap == 3 || gap == 4) && low < kLowestThirdMidi) return true;
    }
  }
  return false;
}

int _mod12(int x) => ((x % 12) + 12) % 12;

int _nearest(int value, List<int> others) =>
    others.fold(1 << 30, (best, o) => min(best, (o - value).abs()));

/// Os intervalos do molde, em semitons a partir da fundamental (podem passar
/// de 11: a 9ª é 14). `null` quando o acorde não tem a nota que o molde pede.
List<int>? _shapeOffsets(ChordSymbol chord, VoicingShape shape) {
  final third = chord.third;
  final seventh = chord.seventh;
  final fifth = chord.fifth;
  return switch (shape) {
    VoicingShape.close => [...chord.intervals]..sort(),
    VoicingShape.shell17 => seventh == null ? null : [0, seventh],
    VoicingShape.shell13 => third == null ? null : [0, third],
    VoicingShape.sevenThree =>
      third == null || seventh == null ? null : [third, seventh],
    VoicingShape.sevenThreeExt =>
      third == null || seventh == null ? null : [third, seventh, 14],
    VoicingShape.rootlessA ||
    VoicingShape.rootlessB => _rootless(chord, shape == VoicingShape.rootlessA),
    VoicingShape.block =>
      third == null || seventh == null ? null : [0, third, fifth, seventh],
    VoicingShape.quartal => _quartal(chord.quality),
    VoicingShape.soWhat => [0, 5, 10, 15, 19],
    VoicingShape.tenth => third == null ? null : [0, third + 12],
    VoicingShape.upperTriad =>
      seventh == null
          ? null
          : [seventh, 12, 12 + _triadThird(chord.quality), 19],
    VoicingShape.twoHand5 =>
      third == null || seventh == null
          ? null
          : [0, seventh, third + 12, fifth + 12, 26],
    VoicingShape.drop2 =>
      third == null || seventh == null ? null : [fifth - 12, 0, third, seventh],
    VoicingShape.splitExt => _splitExt(chord),
    VoicingShape.twoHandA => _twoHandA(chord),
    VoicingShape.twoHandB => _twoHandB(chord),
    VoicingShape.rootless3 => _rootless3(chord),
    VoicingShape.soWhat9 => const [14, 19, 24, 29, 33],
    VoicingShape.sixthDim => _sixthDim(chord),
    VoicingShape.sixthDimDrop2 =>
      _sixthDim(chord) == null ? null : [fifth - 12, 0, third!, seventh!],
    VoicingShape.fiveVoice => _fiveVoice(chord),
  };
}

/// 3-5-7-9 (A) ou 7-9-3-5 (B), de baixo para cima. A tensão da cifra entra no
/// lugar da nota natural ([_ninth], [_thirteenth]). Na m7b5 é a fundamental que
/// ocupa o lugar da 9ª (3-5-7-1 ou 7-1-3-5); na dominante, a 13ª entra no
/// lugar da 5ª; no acorde de 6ª, a 6ª é a sétima do molde.
List<int>? _rootless(ChordSymbol chord, bool a) {
  final third = chord.third;
  final seventh = chord.seventh;
  if (third == null || seventh == null) return null;
  final fifth = chord.fifth;
  final quality = chord.quality;
  final ninth = _ninth(chord);
  if (quality == ChordQuality.halfDiminished7) {
    return a
        ? [third, fifth, seventh, 12]
        : [seventh, 12, third + 12, fifth + 12];
  }
  if (quality == ChordQuality.dominant7 ||
      quality == ChordQuality.dominant7sus4) {
    final thirteenth = _thirteenth(chord);
    return a
        ? [third, thirteenth, seventh, ninth]
        : [seventh, ninth, third + 12, thirteenth + 12];
  }
  // No acorde de 6ª a sétima do molde é a própria 6ª: a mesma conta.
  return a
      ? [third, fifth, seventh, ninth]
      : [seventh, ninth, third + 12, fifth + 12];
}

/// A 9ª do voicing, em semitons: a b9 ou a #9 da cifra (com as duas, como no
/// `alt`, a b9), senão a natural. A alterada vence o `13(b9)`.
int _ninth(ChordSymbol chord) {
  if (chord.tensions.contains(ChordTension.flat9)) return 13;
  if (chord.tensions.contains(ChordTension.sharp9)) return 15;
  return 14;
}

/// A 13ª da dominante: b13 (ou #5, ou `alt`, que a tem), senão a natural.
int _thirteenth(ChordSymbol chord) =>
    chord.tensions.contains(ChordTension.flat13) ||
        chord.tensions.contains(ChordTension.sharp5)
    ? 8
    : 9;

/// Quatro notas empilhadas em 4ª, pegando as notas da escala do acorde:
/// dórico para a menor com sétima, mixolídio para a dominante, lídio para a
/// maior com sétima, e maior para o resto. A 4ª é de grau em grau (de
/// 3 em 3 na escala), como a pauta a escreve.
List<int> _quartal(ChordQuality quality) {
  final scale = switch (quality) {
    ChordQuality.minor ||
    ChordQuality.minor7 ||
    ChordQuality.minor6 ||
    ChordQuality.halfDiminished7 => const [0, 2, 3, 5, 7, 9, 10],
    ChordQuality.dominant7 ||
    ChordQuality.dominant7sus4 => const [0, 2, 4, 5, 7, 9, 10],
    ChordQuality.major7 => const [0, 2, 4, 6, 7, 9, 11],
    _ => const [0, 2, 4, 5, 7, 9, 11],
  };
  return [for (var i = 0; i < 4; i++) _scaleStep(scale, 2 + 3 * i)];
}

int _scaleStep(List<int> scale, int degree) =>
    scale[degree % 7] + 12 * (degree ~/ 7);

/// A tríade de cima do [VoicingShape.upperTriad]: menor para as qualidades
/// menores, maior para as outras.
int _triadThird(ChordQuality quality) => switch (quality) {
  ChordQuality.minor ||
  ChordQuality.diminished ||
  ChordQuality.halfDiminished7 ||
  ChordQuality.diminished7 ||
  ChordQuality.minor7 ||
  ChordQuality.minorMajor7 ||
  ChordQuality.minor6 => 3,
  _ => 4,
};

/// Fundamental, 3ª e 7ª embaixo; as outras notas do acorde em cima, cada
/// uma subindo uma oitava se estiver abaixo da 5ª.
List<int>? _splitExt(ChordSymbol chord) {
  final third = chord.third;
  final seventh = chord.seventh;
  if (third == null || seventh == null) return null;
  final extensions = [
    for (final interval in chord.intervals)
      if (interval != 0 &&
          interval != third &&
          interval != chord.fifth &&
          interval != seventh)
        interval,
  ];
  final upper = [
    chord.fifth,
    ...extensions,
  ].map((x) => x < 12 ? x + 12 : x).toList()..sort();
  return [0, third, seventh, ...upper];
}

bool _isDominant(ChordQuality quality) =>
    quality == ChordQuality.dominant7 || quality == ChordQuality.dominant7sus4;

/// Os moldes de duas mãos e o de cinco vozes são do ii-V-I: a meio-diminuta e a
/// diminuta não têm a 9ª deles.
bool _lacksNinth(ChordQuality quality) =>
    quality == ChordQuality.halfDiminished7 ||
    quality == ChordQuality.diminished7;

List<int>? _twoHandA(ChordSymbol chord) {
  final third = chord.third;
  final seventh = chord.seventh;
  if (third == null || seventh == null || _lacksNinth(chord.quality)) {
    return null;
  }
  return _isDominant(chord.quality)
      ? [0, seventh + 12, third + 24, _thirteenth(chord) + 24]
      : [0, third + 12, seventh + 12, _ninth(chord) + 12];
}

List<int>? _twoHandB(ChordSymbol chord) {
  final third = chord.third;
  final seventh = chord.seventh;
  if (third == null || seventh == null || _lacksNinth(chord.quality)) {
    return null;
  }
  return _isDominant(chord.quality)
      ? [0, third + 12, seventh + 12, _ninth(chord) + 12]
      : [0, seventh, third + 12, chord.fifth + 12];
}

/// A cor do [VoicingShape.rootless3]: na dominante, a 13ª (b13), ou a 9ª
/// alterada quando é ela que a cifra escreve; na meio-diminuta e na diminuta, a
/// 5ª; nos outros, a 9ª.
int _colour(ChordSymbol chord) {
  if (_lacksNinth(chord.quality)) return chord.fifth;
  if (!_isDominant(chord.quality)) return _ninth(chord);
  final thirteenth = _thirteenth(chord);
  if (thirteenth == 8) return thirteenth;
  final ninth = _ninth(chord);
  return ninth == 14 ? thirteenth : ninth;
}

/// As duas pilhas do [VoicingShape.rootless3]: a primeira é a do método
/// (3-7-cor; na dominante, 7-3-cor).
List<List<int>> _rootless3Stacks(ChordSymbol chord) {
  final third = chord.third!;
  final seventh = chord.seventh!;
  final colour = _colour(chord);
  final stacks = [
    _stackUp([third, seventh, colour]),
    _stackUp([seventh, third, colour]),
  ];
  return _isDominant(chord.quality) ? stacks.reversed.toList() : stacks;
}

List<int>? _rootless3(ChordSymbol chord) =>
    chord.third == null || chord.seventh == null
    ? null
    : _rootless3Stacks(chord).first;

/// 1 3 5 6 ou o diminuto: só no acorde de 6ª e no diminuto com sétima.
List<int>? _sixthDim(ChordSymbol chord) => switch (chord.quality) {
  ChordQuality.major6 ||
  ChordQuality.minor6 ||
  ChordQuality.diminished7 => [0, chord.third!, chord.fifth, chord.seventh!],
  _ => null,
};

List<int>? _fiveVoice(ChordSymbol chord) {
  final third = chord.third;
  final seventh = chord.seventh;
  if (third == null || seventh == null || _lacksNinth(chord.quality)) {
    return null;
  }
  final fifth = chord.fifth;
  return _isDominant(chord.quality)
      ? _stackUp([seventh, third, _thirteenth(chord), _ninth(chord), fifth])
      : _stackUp([third, seventh, _ninth(chord), fifth, 0]);
}

/// Os voicings do molde que cabem: na ordem dele, se ela vale; senão, em
/// qualquer rotação que o [_placements] aceite.
List<List<int>> _voicingsOf(
  ChordSymbol chord,
  List<int> offsets,
  ({VoicingShape shape, Inversion inversion, TranspositionRange range}) spec, {
  required bool ordered,
}) => ordered && kOrderedShapes.contains(spec.shape)
    ? _orderedPlacements(chord, spec.shape, spec.inversion, spec.range)
    : _placements(chord, offsets, spec);

/// Os voicings do molde com a fundamental (ou a nota pedida) no baixo, de
/// [lowest] a [highest]. Cada um é a lista de alturas MIDI, de baixo para
/// cima.
List<List<int>> _placements(
  ChordSymbol chord,
  List<int> offsets,
  ({VoicingShape shape, Inversion inversion, TranspositionRange range}) spec,
) {
  final shape = spec.shape;
  final inversion = spec.inversion;
  final lowest = spec.range.lowest;
  final highest = spec.range.highest;
  var voices = [...offsets]..sort();
  final bass = chord.bass;
  final bassRel = bass == null ? null : _mod12(bass - chord.root);
  if (bassRel != null && !voices.any((v) => _mod12(v) == bassRel)) {
    // O baixo do acorde não é uma das notas do molde: ele entra embaixo.
    final extra = bassRel > voices.first ? bassRel - 12 : bassRel;
    voices = [extra, ...voices];
  }
  final moldeBass = inversion == Inversion.root
      ? _moldeBass(shape, chord)
      : null;
  final wanted =
      bassRel ??
      moldeBass ??
      switch (inversion) {
        Inversion.root => 0,
        Inversion.first => chord.third,
        Inversion.second => chord.fifth,
        Inversion.third => chord.seventh,
        Inversion.any => null,
      };
  var indices = [
    for (var k = 0; k < voices.length; k++)
      if (wanted == null || _mod12(voices[k]) == _mod12(wanted)) k,
  ];
  if (indices.isEmpty) indices = [0];

  final result = <List<int>>[];
  for (final k in indices) {
    final relative = _rotate(voices, k);
    final bassPitchClass = _mod12(chord.root + voices[k]);
    for (var m = lowest; m + relative.last <= highest; m++) {
      if (_mod12(m) != bassPitchClass) continue;
      result.add([for (final r in relative) m + r]);
    }
  }
  return result;
}

/// As pilhas (semitons a partir da fundamental, de baixo para cima) de um molde
/// de [kOrderedShapes], já com o baixo da barra: se ele é nota do molde, a
/// pilha roda até ele ficar embaixo; senão, entra por baixo.
List<List<int>> _orderedStacks(ChordSymbol chord, VoicingShape shape) {
  if (!kOrderedShapes.contains(shape)) return const [];
  final offsets = _shapeOffsets(chord, shape);
  if (offsets == null) return const [];
  final stacks = switch (shape) {
    VoicingShape.drop2 || VoicingShape.sixthDimDrop2 => _drop2Stacks(chord),
    VoicingShape.sixthDim => _closeStacks(chord),
    VoicingShape.rootless3 => _rootless3Stacks(chord),
    _ => [
      [...offsets]..sort(),
    ],
  };
  final bass = chord.bass;
  if (bass == null) return stacks;
  final rel = _mod12(bass - chord.root);
  if (_anyPosition.contains(shape)) {
    final onBass = [
      for (final stack in stacks)
        if (_mod12(stack.first) == rel) stack,
    ];
    if (onBass.isNotEmpty) return onBass;
  }
  return [for (final stack in stacks) _onBass(stack, rel)];
}

/// Os moldes que valem em qualquer das quatro posições do acorde.
const _anyPosition = {
  VoicingShape.drop2,
  VoicingShape.sixthDim,
  VoicingShape.sixthDimDrop2,
};

/// As quatro posições do acorde fechado de quatro notas, a fundamental primeiro.
List<List<int>> _closeStacks(ChordSymbol chord) {
  final close = [0, chord.third!, chord.fifth, chord.seventh!]..sort();
  return [
    for (var k = 0; k < 4; k++)
      [...close.sublist(k), for (final n in close.sublist(0, k)) n + 12],
  ];
}

/// [stack] com o baixo [rel] (0 a 11) embaixo.
List<int> _onBass(List<int> stack, int rel) {
  final at = stack.indexWhere((o) => _mod12(o) == rel);
  if (at < 0) {
    final extra = stack.first - _mod12(stack.first - rel);
    return [extra, ...stack];
  }
  final rotated = [stack[at]];
  for (final note in [...stack.sublist(at + 1), ...stack.sublist(0, at)]) {
    var above = note;
    while (above <= rotated.last) {
      above += 12;
    }
    rotated.add(above);
  }
  return rotated;
}

/// O drop 2 de cada posição do acorde fechado de quatro notas: a segunda voz
/// de cima desce uma oitava. A primeira é a do acorde em posição fundamental
/// (a 5ª embaixo).
List<List<int>> _drop2Stacks(ChordSymbol chord) => [
  for (final turned in _closeStacks(chord))
    [turned[2] - 12, turned[0], turned[1], turned[3]],
];

/// Os voicings de um molde de [kOrderedShapes] de [range], na ordem do molde.
/// A [inversion] só escolhe entre as posições do drop 2 e da 6ª/diminuta.
List<List<int>> _orderedPlacements(
  ChordSymbol chord,
  VoicingShape shape,
  Inversion inversion,
  TranspositionRange range,
) {
  var stacks = _orderedStacks(chord, shape);
  if (_anyPosition.contains(shape) && chord.bass == null) {
    final wanted = switch (inversion) {
      Inversion.root => _moldeBass(shape, chord) ?? 0,
      Inversion.first => chord.third,
      Inversion.second => chord.fifth,
      Inversion.third => chord.seventh,
      Inversion.any => null,
    };
    if (wanted != null) {
      stacks = [
        for (final stack in stacks)
          if (_mod12(stack.first) == _mod12(wanted)) stack,
      ];
    }
  }
  return _placeStacks(chord, stacks, range);
}

/// Cada pilha, em cada oitava de [range] em que cabe.
List<List<int>> _placeStacks(
  ChordSymbol chord,
  List<List<int>> stacks,
  TranspositionRange range,
) {
  final result = <List<int>>[];
  for (final stack in stacks) {
    final span = stack.last - stack.first;
    final bassPitchClass = _mod12(chord.root + stack.first);
    for (var m = range.lowest; m + span <= range.highest; m++) {
      if (_mod12(m) != bassPitchClass) continue;
      result.add([for (final o in stack) m + o - stack.first]);
    }
  }
  return result;
}

bool _sameOrder(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A nota que um molde põe embaixo por conta própria (quando a inversão é a
/// `root`, a padrão): a 7ª no `upperTriad`, e a 5ª no `drop2`, que é a que
/// desce. `null` nos outros, que põem a fundamental embaixo.
int? _moldeBass(VoicingShape shape, ChordSymbol chord) => switch (shape) {
  VoicingShape.upperTriad => chord.seventh,
  VoicingShape.drop2 || VoicingShape.sixthDimDrop2 => chord.fifth,
  _ => null,
};

/// Os intervalos com [voices][k] como fundamental do voicing: de 0 para
/// cima, em ordem, sem repetir nota.
List<int> _rotate(List<int> voices, int k) {
  final base = voices[k];
  final relative = {for (final v in voices) _upward(v - base)};
  return relative.toList()..sort();
}

int _upward(int d) => d >= 0 ? d : d + 12 * ((-d + 11) ~/ 12);
