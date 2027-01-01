part of 'course_model.dart';

/// `mode:` do `improvise` (JZ20, o EX19). Cada modo traz a sua regra; o `free`
/// não traz nenhuma, e o `rule:` troca a do `scale`.
enum ImproviseMode implements WireEnum {
  scale('scale'),
  fixedNotes('fixed-notes'),
  chordTones('chord-tones'),
  callResponse('call-response'),
  varyMelody('vary-melody'),
  inOut('in-out'),
  free('free');

  const ImproviseMode(this.wire);

  @override
  final String wire;
}

/// `source: {scale: …}` do `improvise`: a escala do `mode: scale` (e a das
/// perguntas do `call-response`). `by-chord` é a escala de cada acorde.
enum ImproviseSource implements WireEnum {
  blues('blues'),
  minorPentatonic('minor-pentatonic'),
  majorPentatonic('major-pentatonic'),
  keyScale('key-scale'),
  byChord('by-chord');

  const ImproviseSource(this.wire);

  @override
  final String wire;
}

/// A coleção de um trecho do `mode: in-out` (J36): a de dentro, a de `mais cor`
/// (a mesma uma quinta acima) ou a de fora (meio tom acima, ou `shift:`).
enum ImproviseZone implements WireEnum {
  inside('inside'),
  color('color'),
  outside('outside');

  const ImproviseZone(this.wire);

  @override
  final String wire;
}

/// Um item de `sections:`: tantos compassos numa coleção.
class ImproviseSection {
  const ImproviseSection(this.bars, this.zone);

  final int bars;
  final ImproviseZone zone;
}

/// `formula:` do `mode: in-out`: uma coleção por acorde. `fifth-of-ii` é o
/// "5º do ii, sobe, sobe" do método (pentatônicas menores: uma quinta acima do
/// ii, meio tom acima no V, mais meio tom no I).
enum ImproviseFormula implements WireEnum {
  fifthOfIi('fifth-of-ii');

  const ImproviseFormula(this.wire);

  @override
  final String wire;
}

/// `motif: {score: …, bars: 1-1}`: o motivo escrito pelo autor.
class ImproviseMotif {
  const ImproviseMotif({required this.file, this.bars});

  final String file;

  /// Os compassos da partitura que são o motivo; `null` é ela inteira.
  final MeasureRange? bars;
}

/// `rule:` do `improvise` (J35): a única regra que o app cobra. [wire] é o
/// nome que o autor escreve.
sealed class ImproviseRule {
  const ImproviseRule();

  String get wire;
}

/// `{notes: 3}`: só esse número de notas diferentes, em qualquer oitava.
class NoteCountRule extends ImproviseRule {
  const NoteCountRule(this.count);

  final int count;

  @override
  String get wire => 'notes';
}

/// `{span: 5}`: tudo dentro de cinco notas vizinhas.
class SpanRule extends ImproviseRule {
  const SpanRule(this.notes);

  final int notes;

  @override
  String get wire => 'span';
}

/// `{max-stepwise-run: 4}`: no máximo tantas notas seguidas em graus
/// conjuntos na mesma direção.
class StepwiseRunRule extends ImproviseRule {
  const StepwiseRunRule(this.max);

  final int max;

  @override
  String get wire => 'max-stepwise-run';
}

/// `leaps-only`: nenhum intervalo de 1 ou 2 semitons.
class LeapsOnlyRule extends ImproviseRule {
  const LeapsOnlyRule();

  @override
  String get wire => 'leaps-only';
}

/// `quarters-only`: um tempo entre os ataques.
class QuartersOnlyRule extends ImproviseRule {
  const QuartersOnlyRule();

  @override
  String get wire => 'quarters-only';
}

/// `not-on-one`: nenhuma frase começa no tempo 1.
class NotOnOneRule extends ImproviseRule {
  const NotOnOneRule();

  @override
  String get wire => 'not-on-one';
}

/// `{phrase-end: 3}`: toda frase termina nesse grau do acorde.
class PhraseEndRule extends ImproviseRule {
  const PhraseEndRule(this.degree);

  final int degree;

  @override
  String get wire => 'phrase-end';
}

/// `{phrase-bars: 3}`: uma frase começa a cada tantos compassos.
class PhraseBarsRule extends ImproviseRule {
  const PhraseBarsRule(this.bars);

  final int bars;

  @override
  String get wire => 'phrase-bars';
}

/// `{rest-bars: even}` (ou `odd`): os compassos pares (ímpares) em silêncio.
class RestBarsRule extends ImproviseRule {
  const RestBarsRule({required this.odd});

  final bool odd;

  @override
  String get wire => 'rest-bars';
}

/// `{play: 2, rest: 2}`: toca tantos compassos e cala tantos, em rodízio.
class PlayRestRule extends ImproviseRule {
  const PlayRestRule(this.play, this.rest);

  final int play;
  final int rest;

  @override
  String get wire => 'play';
}

/// `{below: C4}`: só abaixo dessa nota.
class BelowRule extends ImproviseRule {
  const BelowRule(this.limit);

  final Pitch limit;

  @override
  String get wire => 'below';
}

/// `{motif: 70}`: tantos por cento das frases ligadas ao motivo.
class MotifRule extends ImproviseRule {
  const MotifRule(this.percent);

  final int percent;

  @override
  String get wire => 'motif';
}

/// `right-hand-only`: a mão esquerda (abaixo do `split`) calada.
class RightHandOnlyRule extends ImproviseRule {
  const RightHandOnlyRule();

  @override
  String get wire => 'right-hand-only';
}

/// `same-melody` (JZ28): as alturas da melodia escrita, na mesma ordem, com
/// folga de dois tempos (o mesmo alinhador do `melody: ordered`).
class SameMelodyRule extends ImproviseRule {
  const SameMelodyRule();

  @override
  String get wire => 'same-melody';
}

/// `improvise` (JZ20): o aluno toca livre sobre a base, e passa quem cumpre a
/// regra (D-EXE-IMPROVISO); o resto é retorno.
class ImproviseSpec extends ExerciseSpec {
  const ImproviseSpec({
    super.click,
    required super.id,
    required super.title,
    required super.pass,
    required super.line,
    required this.mode,
    required this.source,
    required this.key,
    required this.time,
    required this.bpm,
    required this.split,
    this.rule,
    this.notes,
    this.characteristic = false,
    this.avoid = false,
    this.scales = const [],
    this.scaleBars = kImproviseScaleBars,
    this.showScale = true,
    this.melodyFile,
    this.chartText,
    this.progression,
    this.progressionBars,
    this.bars,
    this.swing,
    this.swingAuto = false,
    this.choruses = 1,
    this.left = 'none',
    this.minNotes,
    this.record = true,
    this.backing,
    this.sections = const [],
    this.formula,
    this.shift = kImproviseShift,
    this.motif,
    this.motifBars = 1,
    this.keys,
    this.cycle,
    this.keyStart = KeyStart.written,
    this.chartScore,
  });

  /// `sections:` do `in-out`, em rodízio.
  final List<ImproviseSection> sections;

  /// `formula:` do `in-out` (uma coleção por acorde), no lugar de [sections].
  final ImproviseFormula? formula;

  /// Os semitons de fora em relação a dentro.
  final int shift;

  /// O motivo escrito; `null` é a primeira frase que o aluno tocar.
  final ImproviseMotif? motif;

  /// `motif: {bars: N}` sem partitura: em quantos compassos do começo o aluno
  /// apresenta o motivo dele.
  final int motifBars;

  /// `keys:` e `cycle:` (EX05), só no `in-out`: um tom por rodada.
  final KeyChoice? keys;
  final KeyCycle? cycle;
  final KeyStart keyStart;

  /// `chart: {score}` (JZ23): a grade vem das cifras desta partitura, lida pelo
  /// Verovio na hora da rodada.
  final String? chartScore;

  /// A mesma coisa com a grade [text], no tom [gradeKey] (o da partitura).
  ImproviseSpec withGrade(String text, String gradeKey) => ImproviseSpec(
    click: click,
    id: id,
    title: title,
    pass: pass,
    line: line,
    mode: mode,
    source: source,
    key: gradeKey,
    time: time,
    bpm: bpm,
    split: split,
    rule: rule,
    notes: notes,
    characteristic: characteristic,
    avoid: avoid,
    scales: scales,
    scaleBars: scaleBars,
    showScale: showScale,
    melodyFile: melodyFile,
    chartText: text,
    bars: bars,
    swing: swing,
    swingAuto: swingAuto,
    choruses: choruses,
    left: left,
    minNotes: minNotes,
    record: record,
    backing: backing,
    sections: sections,
    formula: formula,
    shift: shift,
    motif: motif,
    motifBars: motifBars,
    keys: keys,
    cycle: cycle,
    keyStart: keyStart,
  );

  @override
  ExerciseType get type => ExerciseType.improvise;

  final ImproviseMode mode;

  /// `rule:`, ou `null`: vale a regra do [mode].
  final ImproviseRule? rule;

  /// As notas permitidas do `fixed-notes`.
  final List<Pitch>? notes;

  final ImproviseSource source;

  /// Com `mode: scale`, a regra também pede a nota característica da escala.
  final bool characteristic;

  /// Com `mode: scale`, a regra também limita a 4ª sobre maj7 e 7 a um tempo.
  final bool avoid;

  /// `scales:` (JZ21, o J37): as escalas, na ordem, sobre o acorde do momento;
  /// vazia, vale o [source].
  final List<ScaleKind> scales;

  /// Quantos compassos cada escala de [scales] dura.
  final int scaleBars;

  /// `show-scale`: a escala do momento desenhada no teclado (`mode: scale`).
  final bool showScale;

  /// A melodia do `vary-melody` (`.musicxml` da pasta).
  final String? melodyFile;

  /// A grade escrita, a progressão da biblioteca, ou nenhuma (o acorde da
  /// tônica de [key] por [bars] compassos).
  final String? chartText;
  final String? progression;
  final int? progressionBars;
  final String key;
  final String time;

  /// Quantos compassos de improviso; `null` é a forma [choruses] vezes.
  final int? bars;
  final int bpm;
  final int? swing;
  final bool swingAuto;

  SwingValue? get swingValue => SwingValue.of(swing, auto: swingAuto);

  final int choruses;
  final Pitch split;

  /// `none`, ou o molde da mão esquerda (EX11).
  final String left;

  /// O mínimo de notas; `null` é o padrão do app.
  final int? minNotes;

  /// Guardar o improviso para "tocar de novo".
  final bool record;
  final BackingSpec? backing;

  /// A % mínima da regra. `(c)` JZ41.
  int get ruleGoal =>
      pass.rule ??
      switch (rule) {
        MotifRule(:final percent) => percent,
        _ when mode == ImproviseMode.inOut => kImproviseZoneGoal,
        _ => kImproviseRuleGoal,
      };
}

/// (c) JZ41
const kImproviseRuleGoal = 90;

/// As notas na coleção, em cada trecho do `in-out`. (c) JZ41
const kImproviseZoneGoal = 85;

/// O "fora" sem `shift:`: meio tom acima.
const kImproviseShift = 1;

/// Os compassos de cada escala de `scales:` sem `scale-bars`. (c) JZ41
const kImproviseScaleBars = 4;
