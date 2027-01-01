import 'package:meta/meta.dart';
import 'package:zywny_music/backing_styles.dart';
import 'package:zywny_music/chord_voicing.dart';
import 'package:zywny_music/comping_patterns.dart';
import 'package:zywny_music/rhythm_cells.dart';
import 'package:zywny_music/rhythm_grooves.dart';
import 'package:zywny_music/scale.dart';

import 'course_model.dart';

/// O vocabulário do formato v1 como **dados**: as tabelas do I00 e de
/// `docs/licoes/formato-v1.md`. O leitor (`course_reader.dart`) valida contra
/// elas e o teste de cobertura do curso inicial (I11) lê delas — uma fonte
/// só. Chave nova entra aqui, na especificação e no curso inicial.

/// Como um valor é lido e conferido.
enum ValueType {
  /// Texto não vazio (só `String`).
  text,

  /// Texto, número ou booleano escrito sem aspas; guardado como texto.
  scalarText,

  /// Identificador `^[a-z0-9-]{1,40}$`.
  id,
  integer,
  boolean,

  /// Uma das palavras de [KeyDef.values].
  option,
  note,
  noteList,

  /// Lista fixa de notas ou sorteio `{random: C4-G5, count: 12}`.
  notes,

  /// Letras de `C` a `B` (os botões do `name-note`).
  letterList,
  figureList,

  /// Lista de textos (aceita números sem aspas, guardados como texto).
  stringList,

  /// Arquivo da pasta do curso, com extensão de [KeyDef.extensions].
  path,

  /// `https://…`
  link,
  keyName,

  /// `keys:` do `play-score` (EX05): `all`, `random` ou uma lista de tons.
  keyChoice,
  timeSignature,

  /// `5-12` ou `5`.
  measureRange,

  /// `swing:` de um exercício: um inteiro entre `min` e `max`, ou `auto`.
  swing,

  /// `pass.swing:`: uma faixa crescente como `60-70`, entre `min` e `max`, ou
  /// `auto`.
  swingRange,

  /// Uma faixa crescente `"4-20"`, sem `auto` (`offbeat-accent`, JZ13).
  range,

  /// O número do `steadiness` ou o mapa `{hand, max}` (JZ13).
  steadiness,

  /// ABC em linha (texto, em geral um bloco `|`).
  abc,

  /// O mapa `pass:`.
  passMap,

  /// `chords:` do `play-chord`: uma lista de cifras ou o mapa do sorteio.
  chordsSpec,

  /// Uma palavra de [KeyDef.values], ou uma lista delas (`inversion:`).
  optionOrList,

  /// `voicing:`: o nome de um molde ([KeyDef.values]) ou a lista de graus, de
  /// baixo para cima (`[b7, b9, 3, b13]`).
  voicingSpec,

  /// `shift:` do `play-chart` (JZ25): 0 a 7, `cycle` ou `random`.
  chartShift,

  /// `top-voice:` do `play-chart` (JZ25): `step` ou a lista de graus.
  chartTopVoice,

  /// Uma lista de inteiros (`beats:` do `play-chart`, JZ25).
  intList,

  /// `chart:` do `play-chart` (EX11): a grade escrita (texto) ou o mapa
  /// `{progression, key, bars}`.
  chartSpec,

  /// `pattern:` do `play-chart` (EX11): um nome da biblioteca (texto) ou o
  /// mapa `{grid, left, right}`.
  patternSpec,

  /// `backing:` do `play-chart` (EX12): o texto `drums` ou o mapa
  /// `{style, drums, bass, volume, intro}`.
  backingSpec,

  /// `source:` do `echo` (EX14): o mapa `{scale, key}`, `{chord-tones: true}`
  /// ou `{licks: <biblioteca>}`, com `range` onde couber.
  echoSource,

  /// `melody:` do `harmonize` (EX16): o mapa `{step, key}` ou `{file}`.
  melodySpec,

  /// `enter:` do `follow-form` (EX20): o mapa `{bars, pattern}` ou `{section,
  /// pattern}`.
  enterSpec,

  /// `rule:` do `improvise` (JZ20): uma palavra, ou um mapa de uma regra só.
  improviseRule,

  /// `sections:` do `improvise` no `mode: in-out` (JZ22).
  improviseSections,

  /// `motif:` do `improvise` (JZ22): o mapa `{score, bars}`.
  motifSpec,

  /// `source:` do `improvise` (JZ20): o mapa `{scale}`.
  improviseSource,

  /// `questions:` do `quiz` (EX23): uma lista de mapas ([kQuizQuestionKeys]).
  quizQuestions,

  /// `tempo-ladder:` do `pass` (EX22): o mapa `{from, to, step, back}`.
  tempoLadder,

  /// `click:` dos exercícios com tempo (JZ07): `all`, `2-4`, `farol`, `none`
  /// ou o mapa `{on, off}`.
  click,

  /// `criterion:` (JZ14): o texto `capítulo.número`, como `"10.2"`, sempre
  /// entre aspas.
  criterion,

  /// `criteria:` do `course.md` (JZ15): o mapa `"capítulo.número": texto`.
  criteriaMap,
}

/// As palavras de `click:` (JZ07).
const kClickWords = ['all', '2-4', 'farol', 'none'];

/// O mapa `{on, off}` do `click:`, em compassos.
const kClickMapKeys = <String, KeyDef>{
  'on': KeyDef(ValueType.integer, required: true, min: 1, max: 32),
  'off': KeyDef(ValueType.integer, required: true, min: 1, max: 32),
};

const _click = KeyDef(ValueType.click);

@immutable
class KeyDef {
  const KeyDef(
    this.type, {
    this.required = false,
    this.values = const [],
    this.min,
    this.max,
    this.extensions = const [],
    this.minItems = 0,
    this.fallback,
  });

  final ValueType type;
  final bool required;

  /// Palavras aceitas (`ValueType.option`).
  final List<String> values;

  /// Limites de um `integer`.
  final int? min;
  final int? max;

  /// Extensões aceitas de um `path`, com ponto e minúsculas.
  final List<String> extensions;

  /// Tamanho mínimo de uma lista.
  final int minItems;

  /// O padrão, escrito como na especificação (só documentação e testes).
  final String? fallback;
}

List<String> _wires(List<WireEnum> values) => [
  for (final value in values) value.wire,
];

const kIdPattern = r'^[a-z0-9-]{1,40}$';

/// O maior `format` que este app lê.
const kCourseFormat = 1;

/// Tons que o formato aceita em `key`: maiores e menores com `m`.
const kKeyNames = [
  'C', 'G', 'D', 'A', 'E', 'B', 'F#', 'C#', //
  'F', 'Bb', 'Eb', 'Ab', 'Db', 'Gb', 'Cb',
  'Am', 'Em', 'Bm', 'F#m', 'C#m', 'G#m', 'D#m', 'A#m', //
  'Dm', 'Gm', 'Cm', 'Fm', 'Bbm', 'Ebm', 'Abm',
];

const kTimeSignatures = ['4/4', '3/4', '2/4', '6/8', 'C'];

/// Os compassos do `rhythm` sorteado, do `count-beats` e da marca `zywny-score`:
/// os de [kTimeSignatures] e mais o alla breve (`C|` é o 2/2 com o sinal), os
/// ternários e os compostos.
const kRhythmTimeSignatures = [
  ...kTimeSignatures,
  '2/2', '3/2', 'C|', '3/8', '9/8', '12/8', '6/4', //
];

/// Os números da fórmula [time]: quantas unidades e qual (`C` é 4/4, `C|` é
/// 2/2).
({int beats, int beatType}) timeParts(String time) {
  if (time == 'C') return (beats: 4, beatType: 4);
  if (time == 'C|') return (beats: 2, beatType: 2);
  final parts = time.split('/');
  return (beats: int.parse(parts[0]), beatType: int.parse(parts[1]));
}

/// Duração de um compasso, em 1/12 de semínima (ver [Figure.units]).
int measureUnits(String time) {
  final parts = timeParts(time);
  return parts.beats * 48 ~/ parts.beatType;
}

/// Quanto dura o **tempo** que o `bpm` conta, em 1/12 de semínima: a unidade da
/// fórmula (a mínima em 2/2 e 3/2, a colcheia em 3/8), e nos compostos (6/8, 9/8,
/// 12/8, 6/4) três dela.
int tempoBeatUnits(String time) {
  final parts = timeParts(time);
  final unit = 48 ~/ parts.beatType;
  final compound = parts.beats > 3 && parts.beats % 3 == 0;
  return compound ? unit * 3 : unit;
}

const kImageExtensions = ['.png', '.jpg', '.webp'];
const kAudioExtensions = ['.ogg', '.mp3'];
const kScoreExtensions = ['.musicxml'];

/// O `file` do `play-score` aceita também o MusicXML compactado (T18) e o MEI
/// (LM16: o baixo gerado pelas cifras vai num MEI): quem os abre é o Verovio, e o
/// arquivo vai a `media/` sem mudar um byte.
const kPlayScoreExtensions = [...kScoreExtensions, '.mxl', '.mei'];

KeyDef _clef() =>
    KeyDef(ValueType.option, values: _wires(Clef.values), fallback: 'treble');

/// Na marca `zywny-score` não existem `grand` (o ABC não desenha duas pautas, e com
/// `file:` a pauta vem do `.musicxml`) nem `soprano` (o leitor de ABC do Verovio
/// não a conhece).
const _scoreClef = KeyDef(
  ValueType.option,
  values: ['treble', 'bass', 'tenor', 'alto'],
  fallback: 'treble',
);

const _caption = KeyDef(ValueType.text);
const _key = KeyDef(ValueType.keyName);
const _time = KeyDef(ValueType.timeSignature);
const _figureTime = KeyDef(
  ValueType.timeSignature,
  values: kRhythmTimeSignatures,
);
const _abc = KeyDef(ValueType.abc);

/// Chaves do front matter de `course.md`.
const kCourseKeys = <String, KeyDef>{
  'format': KeyDef(ValueType.integer, required: true, min: 1),
  'id': KeyDef(ValueType.id, required: true),
  'title': KeyDef(ValueType.text, required: true),
  'author': KeyDef(ValueType.text, required: true),
  'version': KeyDef(ValueType.scalarText, required: true),
  'lessons': KeyDef(ValueType.stringList, required: true, minItems: 1),
  // EX03 (D-EXE-CIFRA): a grafia da cifra que o curso fixa; sem a chave, vale
  // a configuração do app.
  'chord-notation': KeyDef(ValueType.option, values: ['american', 'brazilian']),
  // JZ15: o texto de cada critério do método, para a ficha.
  'criteria': KeyDef(ValueType.criteriaMap),
};

/// Chaves do front matter de uma lição.
const kLessonKeys = <String, KeyDef>{
  'id': KeyDef(ValueType.id, required: true),
  'title': KeyDef(ValueType.text, required: true),
  'requires': KeyDef(ValueType.stringList),
};

/// Marcas de conteúdo (as que abrem com `zywny-` e o nome), por nome sem o
/// prefixo.
/// `exercise` tem o vocabulário próprio em [exerciseKeys].
final kContentMarkKeys = <String, Map<String, KeyDef>>{
  'score': {
    'abc': _abc,
    'file': const KeyDef(ValueType.path, extensions: kScoreExtensions),
    'clef': _scoreClef,
    'key': _key,
    'time': _figureTime,
    'highlight': const KeyDef(ValueType.noteList),
    'caption': _caption,
  },
  'keyboard': {
    'from': const KeyDef(ValueType.note, fallback: 'C3'),
    'to': const KeyDef(ValueType.note, fallback: 'C5'),
    'mark': const KeyDef(ValueType.noteList),
    'names': const KeyDef(ValueType.boolean, fallback: 'false'),
    'caption': _caption,
  },
  'audio': {
    'file': const KeyDef(
      ValueType.path,
      required: true,
      extensions: kAudioExtensions,
    ),
    'caption': _caption,
  },
  'video': {
    'link': const KeyDef(ValueType.link, required: true),
    'caption': _caption,
  },
  // EX09: a grade de acordes. Ou `chart` (o texto da grade) ou `progression`
  // (um nome da biblioteca do EX01), nunca os dois.
  'chart': {
    'key': const KeyDef(ValueType.keyName, fallback: 'C'),
    'time': const KeyDef(ValueType.timeSignature, fallback: '4/4'),
    'chart': const KeyDef(ValueType.text),
    'progression': const KeyDef(ValueType.text),
    'bars': const KeyDef(ValueType.integer, min: 1, max: 400),
    'degrees': const KeyDef(ValueType.boolean, fallback: 'false'),
    'caption': _caption,
  },
  // JZ15: a autoavaliação de um critério.
  'check': {
    'id': const KeyDef(ValueType.id, required: true),
    'question': const KeyDef(ValueType.text, required: true),
    'criterion': const KeyDef(ValueType.criterion, required: true),
    'recording': const KeyDef(ValueType.id),
  },
};

/// Nome da marca de exercício (sem o prefixo `zywny-`).
const kExerciseMark = 'exercise';

/// Todas as marcas, sem o prefixo `zywny-`.
final kMarkNames = [...kContentMarkKeys.keys, kExerciseMark];

/// Chaves do mapa `random:` de `notes`.
/// Chaves de uma pergunta do `quiz` (EX23). A resposta é uma só: `answer`,
/// `order` ou `key`.
const kQuizQuestionKeys = <String, KeyDef>{
  'ask': KeyDef(ValueType.text),
  'answer': KeyDef(ValueType.scalarText),
  'wrong': KeyDef(ValueType.stringList, minItems: 1),
  'group': KeyDef(ValueType.scalarText),
  'order': KeyDef(ValueType.stringList, minItems: 3),
  'key': _key,
  'why': KeyDef(ValueType.text),
  'image': KeyDef(ValueType.path, extensions: kImageExtensions),
  'abc': _abc,
  'file': KeyDef(ValueType.path, extensions: kScoreExtensions),
};

const kRandomNotesKeys = <String, KeyDef>{
  'random': KeyDef(ValueType.text, required: true),
  'count': KeyDef(ValueType.integer, min: 1, max: 60, fallback: '12'),
  'only': KeyDef(ValueType.option, values: ['lines', 'spaces']),
};

const _notes = KeyDef(ValueType.notes, required: true);

/// Fundamentais que `roots:` aceita, além de `random` e `white` (EX02).
const kRootNames = [
  'C',
  'C#',
  'Db',
  'D',
  'Eb',
  'E',
  'F',
  'F#',
  'Gb',
  'G',
  'Ab',
  'A',
  'Bb',
  'B',
];

/// Qualidades de `qualities:` (EX00, "Cifra"), com o sufixo que o
/// `ChordSymbol.parse` lê depois da raiz.
const kChordQualities = <String, String>{
  'M': '',
  'm': 'm',
  'dim': 'dim',
  'aug': 'aug',
  '7': '7',
  'maj7': 'maj7',
  'm7': 'm7',
  'm7b5': 'm7b5',
  'dim7': 'dim7',
  '6': '6',
  'm6': 'm6',
  '9': '9',
  'sus2': 'sus2',
  'sus4': 'sus4',
  '7sus4': '7sus4',
};

/// Os moldes de `voicing:` (EX00, "Voicing") e o [VoicingShape] de cada um.
/// Os moldes com formas A e B (JZ09, `forms: alternate`): o nome no `voicing:`
/// para as formas (A, B). Nos shells, A é o 1-3 e B o 1-7; no `rootless-3`, o
/// molde é um só e a forma é a nota de baixo (A a 3ª, B a 7ª).
const kFormShapes = <String, (VoicingShape, VoicingShape)>{
  'rootless-a': (VoicingShape.rootlessA, VoicingShape.rootlessB),
  'rootless-b': (VoicingShape.rootlessA, VoicingShape.rootlessB),
  'rootless-3': (VoicingShape.rootless3, VoicingShape.rootless3),
  'two-hand-a': (VoicingShape.twoHandA, VoicingShape.twoHandB),
  'two-hand-b': (VoicingShape.twoHandA, VoicingShape.twoHandB),
  'shell-13': (VoicingShape.shell13, VoicingShape.shell17),
  'shell-17': (VoicingShape.shell13, VoicingShape.shell17),
};

const kVoicingShapes = <String, VoicingShape>{
  'close': VoicingShape.close,
  'shell-17': VoicingShape.shell17,
  'shell-13': VoicingShape.shell13,
  '7-3': VoicingShape.sevenThree,
  '7-3-ext': VoicingShape.sevenThreeExt,
  'rootless-a': VoicingShape.rootlessA,
  'rootless-b': VoicingShape.rootlessB,
  'block': VoicingShape.block,
  'quartal': VoicingShape.quartal,
  'so-what': VoicingShape.soWhat,
  'tenth': VoicingShape.tenth,
  'upper-triad': VoicingShape.upperTriad,
  'two-hand-5': VoicingShape.twoHand5,
  'drop-2': VoicingShape.drop2,
  'split-ext': VoicingShape.splitExt,
  'two-hand-a': VoicingShape.twoHandA,
  'two-hand-b': VoicingShape.twoHandB,
  'rootless-3': VoicingShape.rootless3,
  'so-what-9': VoicingShape.soWhat9,
  'sixth-dim': VoicingShape.sixthDim,
  'sixth-dim-drop-2': VoicingShape.sixthDimDrop2,
  'five-voice': VoicingShape.fiveVoice,
};

/// As qualidades de `chord:` do `play-pattern` (EX06): as do `play-chord` mais
/// o `3-5-7-9` (o arpejo de jazz, Pike 26 e 27; Rawlins 8).
const kPatternChordQualities = [
  'M',
  'm',
  '7',
  'maj7',
  'm7',
  'm7b5',
  'dim7',
  '3-5-7-9',
];

/// As sequências de `sequence:` (EX00, "Ciclos e sequência de tons").
const kChordSequences = [
  'random',
  'cycle-5',
  'cycle-4',
  'chromatic',
  'whole-tone',
  'diatonic',
];

/// Chaves do mapa `chords:` com um sorteio: `qualities` ou `degrees`, mais
/// as que valem nos dois.
/// O mapa `chart:` do `play-chart` (EX11), quando a grade vem da biblioteca.
const kChartMapKeys = <String, KeyDef>{
  // Um dos dois: a progressão da biblioteca, ou as cifras de uma partitura
  // (JZ23, `{score: media/peca.musicxml}`).
  'progression': KeyDef(ValueType.text),
  'score': KeyDef(ValueType.path, extensions: kScoreExtensions),
  'key': _key,
  'bars': KeyDef(ValueType.integer, min: 1, max: 40),
};

/// O mapa `pattern:` do `play-chart` (EX11): o molde escrito no exercício.
/// `grid` é o número de partes do compasso; `left` e `right` são as linhas.
const kPatternMapKeys = <String, KeyDef>{
  'grid': KeyDef(ValueType.integer, required: true, min: 2, max: 16),
  'left': KeyDef(ValueType.text),
  'right': KeyDef(ValueType.text),
};

/// O mapa `backing:` do `play-chart` (EX12). `style` é o nome de um estilo da
/// tabela (`backing_styles.dart`); sem ele, o do molde de comping.
const kBackingMapKeys = <String, KeyDef>{
  'style': KeyDef(ValueType.text),
  'drums': KeyDef(ValueType.boolean, fallback: 'true'),
  'bass': KeyDef(
    ValueType.option,
    values: ['none', 'root', 'root-fifth', 'walking', 'pattern'],
    fallback: 'root-fifth',
  ),
  'volume': KeyDef(ValueType.integer, min: 0, max: 100, fallback: '70'),
  'intro': KeyDef(ValueType.integer, min: 0, max: 4, fallback: '1'),
};

/// As técnicas de rearmonização do `harmonize` (EX16, o modo `reharmonize`,
/// que ainda não roda). Ficam no vocabulário para o leitor dizer o que falta.
const kHarmonizeTechniques = [
  'diatonic-sub',
  'add-ii-v',
  'passing-dim',
  'tritone-sub',
  'line-cliche',
];

/// O mapa `enter:` do `follow-form` (EX20). `bars` (`11-12`) ou `section` (`B`)
/// dizem onde o aluno entra; `pattern` é o molde do que ele toca ali. O leitor
/// confere que haja um dos dois e que o padrão exista.
const kFollowEnterKeys = <String, KeyDef>{
  'bars': KeyDef(ValueType.measureRange),
  'section': KeyDef(ValueType.text),
  'pattern': KeyDef(ValueType.text, required: true),
};

/// As regras do `improvise` que são só uma palavra (JZ20).
const kImproviseRuleWords = [
  'leaps-only',
  'quarters-only',
  'not-on-one',
  'right-hand-only',
  'same-melody',
];

/// O mapa `rule:` do `improvise` (JZ20). Uma regra por exercício: uma chave só,
/// menos o par `play` e `rest`, que é uma regra.
const kImproviseRuleKeys = <String, KeyDef>{
  'notes': KeyDef(ValueType.integer, min: 1, max: 11),
  'span': KeyDef(ValueType.integer, min: 2, max: 8),
  'max-stepwise-run': KeyDef(ValueType.integer, min: 2, max: 16),
  'phrase-end': KeyDef(ValueType.integer, min: 1, max: 9),
  'phrase-bars': KeyDef(ValueType.integer, min: 1, max: 16),
  'rest-bars': KeyDef(ValueType.option, values: ['even', 'odd']),
  'play': KeyDef(ValueType.integer, min: 1, max: 8),
  'rest': KeyDef(ValueType.integer, min: 1, max: 8),
  'below': KeyDef(ValueType.note),
  'motif': KeyDef(ValueType.integer, min: 1, max: 100),
};

/// Um item de `sections:` do `improvise` (JZ22).
const kImproviseSectionKeys = <String, KeyDef>{
  'bars': KeyDef(ValueType.integer, required: true, min: 1, max: 32),
  'notes': KeyDef(
    ValueType.option,
    required: true,
    values: ['inside', 'color', 'outside'],
  ),
};

/// O mapa `motif:` do `improvise` (JZ22). Com `score`, `bars` são os
/// compassos da partitura; sem, é quantos compassos o aluno tem (1 ou 2).
const kImproviseMotifKeys = <String, KeyDef>{
  'score': KeyDef(ValueType.path, extensions: kScoreExtensions),
  'bars': KeyDef(ValueType.measureRange),
};

/// O mapa `source: {scale: …}` do `improvise` (JZ20).
const kImproviseSourceKeys = <String, KeyDef>{
  'scale': KeyDef(
    ValueType.option,
    required: true,
    values: [
      'blues',
      'minor-pentatonic',
      'major-pentatonic',
      'key-scale',
      'by-chord',
    ],
  ),
};

/// O mapa `tempo-ladder:` do `pass` (EX22): andamento inicial, meta, passo para
/// cima e para baixo, todos em bpm. Os quatro são obrigatórios.
const kTempoLadderKeys = <String, KeyDef>{
  'from': KeyDef(ValueType.integer, required: true, min: 25, max: 240),
  'to': KeyDef(ValueType.integer, required: true, min: 25, max: 240),
  'step': KeyDef(ValueType.integer, required: true, min: 1, max: 30),
  'back': KeyDef(ValueType.integer, required: true, min: 1, max: 60),
};

/// O mapa `steadiness: {hand: left, max: 30}` (JZ13); o número sozinho vale para
/// as duas mãos.
const kSteadinessMapKeys = <String, KeyDef>{
  'hand': KeyDef(ValueType.option, required: true, values: ['left', 'right']),
  'max': KeyDef(ValueType.integer, required: true, min: 10, max: 200),
};

/// O mapa `melody:` do `harmonize` (EX16). `step` e `key` geram a melodia; `file`
/// é o `.musicxml` da pasta. O leitor confere que haja uma das duas formas.
const kMelodyMapKeys = <String, KeyDef>{
  'step': KeyDef(ValueType.text),
  'key': _key,
  'file': KeyDef(ValueType.path, extensions: kScoreExtensions),
};

/// As bibliotecas de licks do `echo` (EX14). O conteúdo de cada uma está no app
/// (`lib/course/exercise/lick_library.dart`), que confere que os nomes batem.
const kLickLibraryNames = [
  'blues-basic',
  'blues-crossover',
  'rock-pentatonic',
  'country-major-pent',
  'ii-v-major',
  'ii-v-minor',
  'bebop-enclosure',
  'gospel-fills',
  'montuno-figures',
];

/// O mapa `source:` do `echo` (EX14). Sem `scale`, `chord-tones` nem `licks`, o
/// leitor do exercício diz o que falta.
final kEchoSourceKeys = <String, KeyDef>{
  'scale': KeyDef(
    ValueType.option,
    values: [for (final scale in ScaleKind.values) scale.wire],
  ),
  'key': _key,
  'chord-tones': KeyDef(ValueType.boolean),
  'licks': KeyDef(ValueType.option, values: kLickLibraryNames),
  'range': KeyDef(ValueType.text),
  // JZ23: frases de uma partitura (`bars`, um trecho, ou `every`, uma frase a
  // cada tantos compassos).
  'score': KeyDef(ValueType.path, extensions: kScoreExtensions),
  'bars': KeyDef(ValueType.measureRange),
  'every': KeyDef(ValueType.integer, min: 1, max: 4),
  // JZ24: a frase gravada pelo aluno ("minhas frases"), no tom `key`.
  'mine': KeyDef(ValueType.boolean),
};

final kChordRandomKeys = <String, KeyDef>{
  'qualities': const KeyDef(ValueType.stringList, minItems: 1),
  'degrees': const KeyDef(ValueType.stringList, minItems: 1),
  'roots': KeyDef(
    ValueType.optionOrList,
    values: [...kRootNames, 'random', 'white'],
    fallback: 'random',
  ),
  'key': _key,
  'sequence': KeyDef(
    ValueType.option,
    values: kChordSequences,
    fallback: 'random',
  ),
  'count': const KeyDef(ValueType.integer, min: 1, max: 40),
};

/// Chaves de `pass` e em que tipos cada uma vale (I00, "Critérios de aceite").
@immutable
class PassKey {
  const PassKey(this.def, this.types, {this.note, this.realtimeOnly = false});

  final KeyDef def;
  final Set<ExerciseType> types;

  /// Explicação extra para a mensagem de "não vale aqui".
  final String? note;

  /// Só vale com tempo real: o andamento (`speed`) e os medidores que leem o
  /// tempo que o aluno tocou (EX08). No modo espera, o relógio não para no
  /// freio, então esses tempos não batem com a partitura. O `speed` é a
  /// exceção que também vale no `hold` (ND03), e `_checkPass` a trata.
  final bool realtimeOnly;
}

/// Os tipos com tempo: a conferência do `pass` sabe o que é tocar no tempo.
const _timedTypes = {
  ExerciseType.rhythm,
  ExerciseType.playScore,
  ExerciseType.playPattern,
};

/// As qualidades de `qualities:` do `theory-quiz` (EX21): as de
/// `kChordQualities`, sem a 9ª (que pede a tensão a mais).
const kTheoryQualities = [
  'M',
  'm',
  'dim',
  'aug',
  '7',
  'maj7',
  'm7',
  'm7b5',
  'dim7',
  '6',
  'm6',
  'sus2',
  'sus4',
  '7sus4',
];

/// Os 12 tons de `keys: all` no `theory-quiz` (EX21), com a grafia que cada um
/// leva: `F#` (e não `Gb`), `Db` (e não `C#`).
const kTheoryAllKeys = [
  'C',
  'G',
  'D',
  'A',
  'E',
  'B',
  'F#',
  'F',
  'Bb',
  'Eb',
  'Ab',
  'Db',
];

/// A regularidade, o swing e as voltas (EX08) valem também no `play-chart`
/// (EX11), que é sempre com tempo. O `speed` não: o andamento da grade é o do
/// autor, e o legato, o pedal e os acentos não têm o que medir numa grade.
final _meterTypes = {
  ..._timedTypes,
  ExerciseType.playChart,
  ExerciseType.playLeadSheet,
  ExerciseType.followForm,
};

const _realtimeNote =
    'só vale com tempo real (`rhythm`, `play-score` e `play-pattern` com '
    '`mode: realtime`)';

// O `speed` também vale no `hold` (ND03): a duração da nota depende dele.
const _tempoNote =
    'só vale com andamento (`rhythm`, `play-score` e `play-pattern` com '
    '`mode: realtime` ou `mode: hold`)';

/// O `balance`, a igualdade e os acentos também valem na grade (JZ13).
final _gridVoiceTypes = {
  ..._timedTypes,
  ExerciseType.playChart,
  ExerciseType.playLeadSheet,
};

/// As vozes de `balance-voice` (EX24).
const kBalanceVoices = ['top', 'middle', 'bottom', 'right', 'left'];

const _clickMeterTypes = {
  ExerciseType.playScore,
  ExerciseType.playPattern,
  ExerciseType.playChart,
};

const _clickMeterNote =
    'só vale em `play-score` e `play-pattern` com `mode: realtime`, e em '
    '`play-chart`';

final kPassKeys = <String, PassKey>{
  'accuracy': PassKey(
    const KeyDef(ValueType.integer, min: 1, max: 100, fallback: '90'),
    {...ExerciseType.values},
  ),
  'rounds': PassKey(
    const KeyDef(ValueType.integer, min: 1, max: 10, fallback: '1'),
    {...ExerciseType.values},
  ),
  'speed': PassKey(
    const KeyDef(ValueType.integer, min: 25, max: 200, fallback: '100'),
    _timedTypes,
    note: _tempoNote,
    realtimeOnly: true,
  ),
  'time-limit': PassKey(const KeyDef(ValueType.integer, min: 1, max: 120), {
    ExerciseType.findKey,
    ExerciseType.nameNote,
    ExerciseType.countBeats,
    ExerciseType.choice,
    ExerciseType.listenNote,
    ExerciseType.listenInterval,
    ExerciseType.listenScore,
    ExerciseType.playChord,
    ExerciseType.listenChord,
    ExerciseType.listenGroove,
    ExerciseType.listenProgression,
    ExerciseType.theoryQuiz,
    ExerciseType.quiz,
  }, note: 'só vale nos exercícios de pergunta'),
  // Medidores (EX08, meters.dart): medem a execução que o teclado mandou.
  // Dinâmica, equilíbrio e acentos leem só a força da tecla, e valem no modo
  // espera; o resto lê o tempo e fica para o tempo real.
  'legato': PassKey(
    const KeyDef(ValueType.integer, min: 1, max: 100),
    _timedTypes,
    note: _realtimeNote,
    realtimeOnly: true,
  ),
  'staccato': PassKey(
    const KeyDef(ValueType.integer, min: 1, max: 100),
    _timedTypes,
    note: _realtimeNote,
    realtimeOnly: true,
  ),
  'dynamics': PassKey(
    const KeyDef(ValueType.boolean, fallback: 'false'),
    _timedTypes,
  ),
  'balance': PassKey(
    const KeyDef(ValueType.integer, min: 1, max: 60),
    _gridVoiceTypes,
  ),
  'pedal': PassKey(
    const KeyDef(ValueType.integer, min: 1, max: 100),
    _timedTypes,
    note: _realtimeNote,
    realtimeOnly: true,
  ),
  'steadiness': PassKey(
    const KeyDef(ValueType.steadiness, min: 10, max: 200),
    _meterTypes,
    note: _realtimeNote,
    realtimeOnly: true,
  ),
  'swing': PassKey(
    const KeyDef(ValueType.swingRange, min: 1, max: 100),
    _meterTypes,
    note: _realtimeNote,
    realtimeOnly: true,
  ),
  'accents': PassKey(
    const KeyDef(ValueType.integer, min: 1, max: 60),
    _gridVoiceTypes,
  ),
  // JZ13: a força das colcheias do contratempo menos a das do tempo, numa faixa,
  // e a do preenchimento abaixo da melodia (o leitor pede o `balance-voice`).
  'offbeat-accent': PassKey(
    const KeyDef(ValueType.range, min: 1, max: 60),
    _timedTypes,
  ),
  'fill': PassKey(const KeyDef(ValueType.integer, min: 1, max: 60), {
    ExerciseType.playScore,
  }, note: 'só vale no `play-score`, com `balance-voice: right` ou `left`'),
  // JZ13b: o aluno toca no tempo dele, e cada compasso dura entre `a` e `b`
  // por cento da média dos outros compassos.
  'rubato': PassKey(
    const KeyDef(ValueType.range, min: 50, max: 200),
    {ExerciseType.playScore},
    note: 'só vale no `play-score` com `mode: realtime`',
    realtimeOnly: true,
  ),
  // JZ19: os compassos tocados sem sair da forma, em % (o leitor confere o
  // modo do `follow-form`).
  'form': PassKey(const KeyDef(ValueType.integer, min: 1, max: 100), {
    ExerciseType.playChart,
    ExerciseType.followForm,
  }, note: 'só vale no `play-chart` e no `follow-form`'),
  'choruses': PassKey(
    const KeyDef(ValueType.integer, min: 1, max: 20),
    _meterTypes,
    note: _realtimeNote,
    realtimeOnly: true,
  ),
  // EX24: a força igual de nota a nota (vale também no modo espera), as notas
  // do acorde juntas e a voz que o `balance` destaca (o leitor confere).
  'evenness': PassKey(
    const KeyDef(ValueType.integer, min: 1, max: 40),
    _gridVoiceTypes,
  ),
  'together': PassKey(
    const KeyDef(ValueType.integer, min: 10, max: 150),
    {..._timedTypes, ExerciseType.playLeadSheet},
    note: '$_realtimeNote; no `play-lead-sheet`, nos blocos',
    realtimeOnly: true,
  ),
  'balance-voice': PassKey(
    const KeyDef(ValueType.option, values: kBalanceVoices),
    {..._timedTypes, ExerciseType.playChart},
  ),
  // JZ08: o clique que vira (quantas viradas passam) e o que volta (ms entre o
  // 1 do aluno e o real). O leitor confere o `click` de cada um.
  'click-turn': PassKey(
    const KeyDef(ValueType.integer, min: 0, max: 20),
    _clickMeterTypes,
    note: _clickMeterNote,
    realtimeOnly: true,
  ),
  'click-return': PassKey(
    const KeyDef(ValueType.integer, min: 10, max: 500),
    _clickMeterTypes,
    note: _clickMeterNote,
    realtimeOnly: true,
  ),
  // JZ09: tons limpos na rodada contínua (o leitor confere o `continuous`).
  'keys': PassKey(const KeyDef(ValueType.integer, min: 1, max: 24), {
    ExerciseType.playChart,
  }, note: 'só vale no `play-chart` com `continuous: true`'),
  // EX18: a % de notas entre os alvos que saíram da fonte. Só vale com
  // `between: source` ou `free` (o leitor confere).
  'source': PassKey(const KeyDef(ValueType.integer, min: 1, max: 100), {
    ExerciseType.targetNotes,
  }, note: '`between: source` ou `free`'),
  // JZ20: a % na regra do `improvise` (a do modo, ou a do `rule:`).
  'rule': PassKey(const KeyDef(ValueType.integer, min: 1, max: 100), {
    ExerciseType.improvise,
  }, note: 'só vale no `improvise`'),
  // JZ24: quantas vezes a frase gravada pelo aluno é reconhecida no tema.
  'uses': PassKey(const KeyDef(ValueType.integer, min: 1, max: 20), {
    ExerciseType.improvise,
    ExerciseType.playChart,
  }, note: 'só vale no `improvise` e no `play-chart`'),
  // JZ28: antecipações contadas da melodia em ordem (o leitor pede
  // `melody: ordered`).
  'anticipations': PassKey(const KeyDef(ValueType.integer, min: 1, max: 64), {
    ExerciseType.playLeadSheet,
  }, note: 'só vale no `play-lead-sheet` com `melody: ordered`'),
  // EX22: o andamento sobe e desce por rodada, até a meta. Substitui o `speed`
  // (o leitor recusa os dois juntos). Vale onde há tempo real e a grade.
  'tempo-ladder': PassKey(
    const KeyDef(ValueType.tempoLadder),
    {ExerciseType.playScore, ExerciseType.playPattern, ExerciseType.playChart},
    note:
        'só vale com tempo real (`play-score` e `play-pattern` com '
        '`mode: realtime`, e `play-chart`)',
    realtimeOnly: true,
  ),
};

final _commonExerciseKeys = <String, KeyDef>{
  'id': const KeyDef(ValueType.id, required: true),
  'type': KeyDef(
    ValueType.option,
    required: true,
    values: _wires(ExerciseType.values),
  ),
  'title': const KeyDef(ValueType.text, required: true),
  'pass': const KeyDef(ValueType.passMap),
  // JZ14: o critério do método que o exercício prova ("10.2"). Vários
  // exercícios podem citar o mesmo.
  'criterion': const KeyDef(ValueType.criterion),
};

final _typeKeys = <ExerciseType, Map<String, KeyDef>>{
  ExerciseType.findKey: {
    'notes': _notes,
    'octave': KeyDef(
      ValueType.option,
      values: _wires(OctaveRule.values),
      fallback: 'any',
    ),
  },
  ExerciseType.playNotes: {
    'clef': _clef(),
    'key': _key,
    'notes': _notes,
    'accidentals': KeyDef(
      ValueType.option,
      values: _wires(Accidentals.values),
      fallback: 'none',
    ),
  },
  ExerciseType.nameNote: {
    'clef': _clef(),
    'key': _key,
    'notes': _notes,
    'choices': const KeyDef(
      ValueType.letterList,
      minItems: 2,
      fallback: '[C, D, E, F, G, A, B]',
    ),
  },
  ExerciseType.rhythm: {
    'click': _click,
    'time': _figureTime,
    'figures': const KeyDef(ValueType.figureList, minItems: 1),
    'measures': const KeyDef(ValueType.integer, min: 1, max: 8, fallback: '4'),
    'abc': _abc,
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 240, fallback: '80'),
    'note': const KeyDef(ValueType.note, fallback: 'C4'),
    // EX13: duas mãos e grooves. `groove` é um nome da biblioteca (no lugar de
    // `figures` e `abc`); `right` e `left` são moldes escritos (`X . | A .`);
    // `split` é a nota que separa as mãos, como no EX10.
    'hands': KeyDef(ValueType.option, values: ['one', 'two'], fallback: 'one'),
    'groove': KeyDef(ValueType.option, values: rhythmGrooveNames),
    'right': const KeyDef(ValueType.text),
    'left': const KeyDef(ValueType.text),
    'split': const KeyDef(ValueType.note, fallback: 'C4'),
    // JZ26 (J15): as células com nome, o sorteio de uma sequência, o modo de
    // cor e o swing.
    'cells': KeyDef(ValueType.option, values: rhythmCellChoices),
    'count': const KeyDef(ValueType.integer, min: 1, max: 40, fallback: '1'),
    'show': KeyDef(ValueType.option, values: const ['name']),
    'swing': const KeyDef(ValueType.swing, min: 50, max: 75),
  },
  ExerciseType.countBeats: {
    'time': _figureTime,
    'figures': const KeyDef(ValueType.figureList, required: true, minItems: 1),
    'count': const KeyDef(ValueType.integer, min: 1, max: 40, fallback: '8'),
  },
  ExerciseType.playScore: {
    'click': _click,
    'abc': _abc,
    'file': const KeyDef(ValueType.path, extensions: kPlayScoreExtensions),
    'hand': KeyDef(
      ValueType.option,
      values: _wires(HandChoice.values),
      fallback: 'both',
    ),
    'mode': KeyDef(
      ValueType.option,
      values: _wires(PlayMode.values),
      fallback: 'wait',
    ),
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 240),
    // JZ04: a melodia no tempo do swing, só com andamento (o leitor avisa no
    // modo espera e recusa o compasso composto do ABC).
    'swing': const KeyDef(ValueType.swing, min: 50, max: 75),
    'measures': const KeyDef(ValueType.measureRange),
    // EX05: transpor por rodada. `keys` e `cycle` não valem juntos (o leitor
    // confere); `key-start` só com um dos dois.
    'keys': const KeyDef(ValueType.keyChoice, minItems: 1),
    'cycle': KeyDef(ValueType.option, values: _wires(KeyCycle.values)),
    'key-start': KeyDef(
      ValueType.option,
      values: _wires(KeyStart.values),
      fallback: 'written',
    ),
    // EX22: a prática acumulativa (Pike 27) e a cortina (Pike 34). `hand:
    // sequence` é um valor de `hand` (o HandChoice).
    'practice': KeyDef(ValueType.option, values: _wires(PracticeChoice.values)),
    'curtain': const KeyDef(ValueType.boolean, fallback: 'false'),
    // T18: a leitura pela música. `transpose` não vale com `keys`/`cycle`;
    // `student` pede `file` (os ids vêm do arquivo).
    'transpose': const KeyDef(ValueType.integer, min: -12, max: 12),
    'student': const KeyDef(ValueType.stringList, minItems: 1),
    // EX23: o trinado, o mordente e o grupeto da partitura.
    'ornaments': KeyDef(
      ValueType.option,
      values: _wires(OrnamentChoice.values),
    ),
    'trill-start': KeyDef(
      ValueType.option,
      values: _wires(TrillStart.values),
      fallback: 'upper',
    ),
    // EX23: as notas do arpejo que seguem presas.
    'sustain': KeyDef(ValueType.option, values: _wires(SustainSpan.values)),
  },
  ExerciseType.choice: {
    'question': const KeyDef(ValueType.text, required: true),
    'options': const KeyDef(ValueType.stringList, required: true, minItems: 2),
    'answer': const KeyDef(ValueType.scalarText, required: true),
    'image': const KeyDef(ValueType.path, extensions: kImageExtensions),
    'abc': _abc,
  },
  ExerciseType.listenNote: {
    'notes': _notes,
    'reference': const KeyDef(ValueType.note),
    'input': KeyDef(
      ValueType.option,
      values: _wires(AnswerInput.values),
      fallback: 'keyboard',
    ),
    'octave': KeyDef(
      ValueType.option,
      values: _wires(OctaveRule.values),
      fallback: 'any',
    ),
    'key': _key,
    'choices': const KeyDef(
      ValueType.letterList,
      minItems: 2,
      fallback: '[C, D, E, F, G, A, B]',
    ),
  },
  ExerciseType.listenInterval: {
    'notes': _notes,
    'intervals': const KeyDef(
      ValueType.stringList,
      required: true,
      minItems: 2,
    ),
    'direction': KeyDef(
      ValueType.option,
      values: _wires(IntervalDirection.values),
      fallback: 'up',
    ),
    'play': KeyDef(
      ValueType.option,
      values: _wires(IntervalPlay.values),
      fallback: 'melodic',
    ),
  },
  ExerciseType.listenScore: {
    'step': const KeyDef(ValueType.scalarText, required: true),
    'change': KeyDef(
      ValueType.option,
      values: _wires(ScoreChange.values),
      fallback: 'pitch',
    ),
    'answer': KeyDef(
      ValueType.option,
      values: _wires(ScoreAnswer.values),
      fallback: 'measure',
    ),
    'count': const KeyDef(ValueType.integer, min: 1, max: 10, fallback: '5'),
    'bpm': const KeyDef(ValueType.integer, min: 40, max: 200),
  },
  ExerciseType.playChord: {
    'click': _click,
    'chords': const KeyDef(ValueType.chordsSpec, required: true, minItems: 1),
    'inversion': KeyDef(
      ValueType.optionOrList,
      values: _wires(ChordInversionChoice.values),
      fallback: 'any',
    ),
    'voicing': KeyDef(
      ValueType.voicingSpec,
      values: kVoicingShapes.keys.toList(),
    ),
    'voice-order': const KeyDef(ValueType.boolean, fallback: 'true'),
    'hand': KeyDef(
      ValueType.option,
      values: _wires(ChordHand.values),
      fallback: 'any',
    ),
    'split': const KeyDef(ValueType.note, fallback: 'C4'),
    'range': const KeyDef(ValueType.text),
    'strict': const KeyDef(ValueType.boolean, fallback: 'true'),
    'omit5': const KeyDef(ValueType.boolean, fallback: 'true'),
    'show': KeyDef(
      ValueType.option,
      values: _wires(ChordPrompt.values),
      fallback: 'symbol',
    ),
    'voice-leading': const KeyDef(ValueType.integer, min: 1, max: 12),
    // EX03: o modo com tempo. `bpm` põe o metrônomo; `beats` são os tempos
    // de cada acorde. Com `time-limit`, o validador recusa os dois.
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 200),
    'beats': const KeyDef(ValueType.integer, min: 1, max: 8, fallback: '4'),
  },
  // EX11: a grade, o molde e o juiz. O `chart` e o `pattern` são texto ou
  // mapa (`chartSpec` e `patternSpec`); o resto é como no `play-chord`.
  ExerciseType.playChart: {
    'click': _click,
    'chart': const KeyDef(ValueType.chartSpec, required: true),
    'key': _key,
    'time': _time,
    'pattern': const KeyDef(ValueType.patternSpec, required: true),
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 240, fallback: '80'),
    'swing': const KeyDef(ValueType.swing, min: 50, max: 75),
    'choruses': const KeyDef(ValueType.integer, min: 1, max: 20, fallback: '1'),
    'keys': const KeyDef(ValueType.keyChoice, minItems: 1),
    'cycle': KeyDef(ValueType.option, values: _wires(KeyCycle.values)),
    'key-start': KeyDef(
      ValueType.option,
      values: _wires(KeyStart.values),
      fallback: 'written',
    ),
    'split': const KeyDef(ValueType.note, fallback: 'C4'),
    'voicing': KeyDef(
      ValueType.voicingSpec,
      values: kVoicingShapes.keys.toList(),
    ),
    'voice-order': const KeyDef(ValueType.boolean, fallback: 'true'),
    'strict': const KeyDef(ValueType.boolean, fallback: 'true'),
    'omit5': const KeyDef(ValueType.boolean, fallback: 'true'),
    'strict-rhythm': const KeyDef(ValueType.boolean, fallback: 'false'),
    // Sem `metronome:`, liga-se com o metrônomo, e com a base ele fica
    // desligado (EX12): o padrão é lido no `mark_parser`, não aqui.
    'metronome': const KeyDef(ValueType.boolean),
    'backing': const KeyDef(ValueType.backingSpec),
    'show': KeyDef(
      ValueType.option,
      values: _wires(ChartShow.values),
      fallback: 'chords',
    ),
    // JZ09: os tons emendados e as formas alternadas (o leitor confere).
    'continuous': const KeyDef(ValueType.boolean, fallback: 'false'),
    'forms': const KeyDef(ValueType.option, values: ['alternate']),
    // JZ25: o molde deslocado, a voz de cima, a linha de baixo e os tempos
    // que o aluno completa.
    'shift': const KeyDef(ValueType.chartShift),
    'shift-every': const KeyDef(
      ValueType.integer,
      min: 1,
      max: 32,
      fallback: '4',
    ),
    'top-voice': const KeyDef(ValueType.chartTopVoice, minItems: 1),
    'approach': const KeyDef(ValueType.option, values: ['step']),
    'walking-report': const KeyDef(ValueType.boolean, fallback: 'false'),
    'beats': const KeyDef(ValueType.intList, min: 1, max: 8, minItems: 1),
    // JZ26: a mão que aprova, as tarefas da direita e o salto silencioso do
    // stride (J20 e J22).
    'judge-hand': KeyDef(
      ValueType.option,
      values: _wires(ChartJudgeHand.values),
    ),
    'right-tasks': const KeyDef(ValueType.stringList, minItems: 1),
    'task-every': const KeyDef(
      ValueType.integer,
      min: 1,
      max: 32,
      fallback: '4',
    ),
    'leap': KeyDef(ValueType.option, values: _wires(ChartLeap.values)),
  },
  ExerciseType.playPattern: {
    'click': _click,
    'pattern': KeyDef(
      ValueType.option,
      required: true,
      values: _wires(PatternKind.values),
    ),
    'scale': KeyDef(
      ValueType.option,
      values: [for (final scale in ScaleKind.values) scale.wire],
      fallback: 'major',
    ),
    'chord': KeyDef(
      ValueType.option,
      values: kPatternChordQualities,
      fallback: 'M',
    ),
    'chords': KeyDef(
      ValueType.option,
      values: _wires(PatternChords.values),
      fallback: 'triads',
    ),
    'style': KeyDef(
      ValueType.option,
      values: _wires(PatternStyle.values),
      fallback: 'block',
    ),
    'figure': KeyDef(
      ValueType.option,
      values: _wires(PatternFigure.values),
      fallback: '1353',
    ),
    'order': KeyDef(
      ValueType.option,
      values: _wires(PatternOrder.values),
      fallback: '123',
    ),
    'source': KeyDef(
      ValueType.option,
      values: _wires(PatternSource.values),
      fallback: 'scale',
    ),
    // JZ11: a nota em que a escala começa, a conferência dos tempos e o bloco
    // da sexta diminuta.
    'start': const KeyDef(
      ValueType.option,
      values: ['root', 'chord-tone'],
      fallback: 'root',
    ),
    'chord-on-beats': const KeyDef(ValueType.boolean, fallback: 'false'),
    'voicing': const KeyDef(
      ValueType.option,
      values: ['sixth-dim', 'sixth-dim-drop-2'],
      fallback: 'sixth-dim',
    ),
    // Os graus do motivo (1 a 7); a faixa é conferida pelo leitor.
    'motif': const KeyDef(ValueType.stringList, minItems: 2),
    // EX05: o tom de um padrão só, ou a lista e o ciclo (não valem juntos).
    'key': const KeyDef(ValueType.keyName, fallback: 'C'),
    'keys': const KeyDef(ValueType.keyChoice, minItems: 1),
    'cycle': KeyDef(ValueType.option, values: _wires(KeyCycle.values)),
    'key-start': KeyDef(
      ValueType.option,
      values: _wires(KeyStart.values),
      fallback: 'written',
    ),
    'octaves': const KeyDef(ValueType.integer, min: 1, max: 4, fallback: '1'),
    'direction': KeyDef(
      ValueType.option,
      values: _wires(PatternDirection.values),
      fallback: 'up-down',
    ),
    'hand': KeyDef(
      ValueType.option,
      // `sequence` (EX22) não é um PatternHand: o leitor o traduz para `both`
      // com `handSequence`.
      values: [..._wires(PatternHand.values), 'sequence'],
      fallback: 'right',
    ),
    'fingering': const KeyDef(ValueType.boolean, fallback: 'true'),
    'articulation': KeyDef(
      ValueType.option,
      values: _wires(PatternArticulation.values),
      fallback: 'legato',
    ),
    'grouping': KeyDef(
      ValueType.option,
      values: _wires(PatternGrouping.values),
      fallback: '2',
    ),
    'mode': KeyDef(
      ValueType.option,
      values: _wires(PlayMode.values),
      fallback: 'wait',
    ),
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 240),
  },
  ExerciseType.listenChord: {
    'answer': KeyDef(
      ValueType.option,
      values: _wires(ChordAnswerKind.values),
      fallback: 'quality',
    ),
    'count': const KeyDef(ValueType.integer, min: 1, max: 40, fallback: '10'),
    // `quality`: as qualidades dos botões, a fundamental (sorteio ou lista) e
    // a inversão e a maneira de tocar.
    'qualities': const KeyDef(ValueType.stringList, minItems: 2),
    'roots': const KeyDef(ValueType.notes),
    'inversion': KeyDef(
      ValueType.option,
      values: [
        ChordInversionChoice.root.wire,
        ChordInversionChoice.random.wire,
      ],
      fallback: 'root',
    ),
    'play': KeyDef(
      ValueType.option,
      values: _wires(ChordPlay.values),
      fallback: 'block',
    ),
    // `function`: o tom (ou `random`) e os graus que podem soar.
    'key': KeyDef(
      ValueType.option,
      values: [...kKeyNames, 'random'],
      fallback: 'C',
    ),
    'degrees': const KeyDef(
      ValueType.stringList,
      minItems: 1,
      fallback: '[I, IV, V, vi]',
    ),
  },
  // EX13: os grooves que os botões mostram (dois ou mais; o leitor confere os
  // nomes com sugestão) e as perguntas.
  ExerciseType.listenGroove: {
    'grooves': const KeyDef(ValueType.stringList, required: true, minItems: 2),
    'count': const KeyDef(ValueType.integer, min: 1, max: 40, fallback: '8'),
  },
  // EX14: a frase que o app toca e o aluno repete. `source` diz de onde vêm as
  // notas; `notes`, `figures`, `leaps` e `start` não valem com `licks` (o leitor
  // confere).
  ExerciseType.echo: {
    'click': _click,
    'source': const KeyDef(ValueType.echoSource, required: true),
    'notes': const KeyDef(ValueType.integer, min: 1, max: 12, fallback: '4'),
    'figures': const KeyDef(
      ValueType.figureList,
      minItems: 1,
      fallback: '[quarter]',
    ),
    'measures': const KeyDef(ValueType.integer, min: 1, max: 4, fallback: '1'),
    'leaps': const KeyDef(ValueType.integer, min: 1, max: 7, fallback: '3'),
    'start': KeyDef(
      ValueType.option,
      values: _wires(EchoStart.values),
      fallback: 'tonic',
    ),
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 240, fallback: '80'),
    'swing': const KeyDef(ValueType.swing, min: 50, max: 75),
    'backing': const KeyDef(ValueType.backingSpec),
    'chart': const KeyDef(ValueType.chartSpec),
    'count': const KeyDef(ValueType.integer, min: 1, max: 40, fallback: '8'),
    'octave': KeyDef(
      ValueType.option,
      values: _wires(EchoOctave.values),
      fallback: 'any',
    ),
    'transpose': KeyDef(
      ValueType.option,
      values: _wires(EchoTranspose.values),
      fallback: 'none',
    ),
    'rhythm': KeyDef(
      ValueType.option,
      values: _wires(EchoRhythm.values),
      fallback: 'loose',
    ),
    'split': const KeyDef(ValueType.note, fallback: 'C4'),
    'hand': const KeyDef(
      ValueType.option,
      values: ['right', 'left'],
      fallback: 'right',
    ),
    // JZ24: a harmonia sobre a qual a frase do aluno é gravada.
    'record-over': const KeyDef(ValueType.text),
  },
  // EX15: as progressões (nomes da biblioteca ou grades escritas), a resposta
  // (botões com os graus, ou o baixo no teclado), o tom (ou `random`), a base
  // (`block` ou um estilo de 4/4), o andamento e as perguntas.
  // EX16: a melodia (gerada por `step` ou do autor por `file`), os graus que o
  // acorde pode ser e onde ele troca. `mode` e `technique` são conferidos no
  // leitor (o `reharmonize` ainda não roda); o molde (`pattern`) também.
  ExerciseType.harmonize: {
    'click': _click,
    'mode': KeyDef(
      ValueType.option,
      values: _wires(HarmonizeMode.values),
      fallback: 'play',
    ),
    'technique': KeyDef(ValueType.option, values: kHarmonizeTechniques),
    'melody': const KeyDef(ValueType.melodySpec, required: true),
    'chords': const KeyDef(ValueType.stringList, minItems: 1),
    'change': KeyDef(
      ValueType.option,
      values: _wires(HarmonizeChange.values),
      fallback: 'bar',
    ),
    'pattern': const KeyDef(ValueType.text, fallback: 'block'),
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 200, fallback: '70'),
    'split': const KeyDef(ValueType.note, fallback: 'C4'),
    'count': const KeyDef(ValueType.integer, min: 1, max: 10, fallback: '1'),
  },
  // EX18: a grade e o andamento como no `play-chart`; o alvo (`target`), onde
  // ele cai (`when`), o que se toca entre os alvos (`between`, com a fonte
  // `source`), a mão esquerda (`left`) e a faixa da direita (`register`). Sem
  // `fallback` nas que o leitor decide sozinho, para saber o que o autor pôs.
  ExerciseType.targetNotes: {
    'click': _click,
    'chart': const KeyDef(ValueType.chartSpec, required: true),
    'key': _key,
    'time': _time,
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 240, fallback: '80'),
    'swing': const KeyDef(ValueType.swing, min: 50, max: 75),
    'keys': const KeyDef(ValueType.keyChoice, minItems: 1),
    'cycle': KeyDef(ValueType.option, values: _wires(KeyCycle.values)),
    'key-start': KeyDef(
      ValueType.option,
      values: _wires(KeyStart.values),
      fallback: 'written',
    ),
    'split': const KeyDef(ValueType.note, fallback: 'C4'),
    'target': KeyDef(ValueType.option, values: _wires(TargetNote.values)),
    'when': KeyDef(ValueType.option, values: _wires(TargetWhen.values)),
    'between': KeyDef(ValueType.option, values: _wires(TargetBetween.values)),
    'source': KeyDef(ValueType.option, values: _wires(TargetSource.values)),
    'left': KeyDef(
      ValueType.option,
      values: ['none', 'root', ...kVoicingShapes.keys],
    ),
    'voice-order': const KeyDef(ValueType.boolean, fallback: 'true'),
    'register': const KeyDef(ValueType.text),
    'backing': const KeyDef(ValueType.backingSpec),
  },
  // JZ20: o improviso com regra (EX19). A grade é opcional (sem ela, o acorde
  // da tônica por `bars` compassos).
  ExerciseType.improvise: {
    'mode': KeyDef(
      ValueType.option,
      values: _wires(ImproviseMode.values),
      fallback: 'scale',
    ),
    'rule': const KeyDef(ValueType.improviseRule),
    'notes': const KeyDef(ValueType.noteList, minItems: 1),
    'source': const KeyDef(ValueType.improviseSource),
    'characteristic': const KeyDef(ValueType.boolean, fallback: 'false'),
    'avoid': const KeyDef(ValueType.boolean, fallback: 'false'),
    'scales': KeyDef(
      ValueType.optionOrList,
      values: [for (final scale in ScaleKind.values) scale.wire],
    ),
    'scale-bars': const KeyDef(
      ValueType.integer,
      min: 1,
      max: 32,
      fallback: '4',
    ),
    'show-scale': const KeyDef(ValueType.boolean, fallback: 'true'),
    'click': _click,
    'melody': const KeyDef(ValueType.melodySpec),
    'chart': const KeyDef(ValueType.chartSpec),
    'key': _key,
    'time': _time,
    'bars': const KeyDef(ValueType.integer, min: 1, max: 192),
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 240, fallback: '80'),
    'swing': const KeyDef(ValueType.swing, min: 50, max: 75),
    'choruses': const KeyDef(ValueType.integer, min: 1, max: 48, fallback: '1'),
    'split': const KeyDef(ValueType.note, fallback: 'C4'),
    'left': KeyDef(
      ValueType.option,
      values: ['none', ...compingPatternNames],
      fallback: 'none',
    ),
    'min-notes': const KeyDef(ValueType.integer, min: 1, max: 1000),
    'record': const KeyDef(ValueType.boolean, fallback: 'true'),
    'keys': const KeyDef(ValueType.keyChoice, minItems: 1),
    'cycle': KeyDef(ValueType.option, values: _wires(KeyCycle.values)),
    'key-start': KeyDef(
      ValueType.option,
      values: _wires(KeyStart.values),
      fallback: 'written',
    ),
    'sections': const KeyDef(ValueType.improviseSections),
    'formula': KeyDef(
      ValueType.option,
      values: _wires(ImproviseFormula.values),
    ),
    'shift': const KeyDef(ValueType.integer, min: 1, max: 11, fallback: '1'),
    'motif': const KeyDef(ValueType.motifSpec),
    'backing': const KeyDef(ValueType.backingSpec),
  },
  // EX20: a grade e o andamento como no `play-chart`, e o que o aluno faz no
  // modo (`mode`): perguntas (`where`), a entrada (`enter`), os sinais
  // (`cues`, com o molde `pattern`), a pausa da base (`break`) e as trocas com
  // a bateria (`trading`), do JZ17, e a apresentação (`intro-outro`, JZ18, com
  // `pattern`, `intro`, `ending` e `count-in-by`). As chaves de um modo só são
  // conferidas no leitor, que sabe o modo.
  // EX21: perguntas de teoria geradas. `topics` é a lista dos tópicos (o
  // leitor recusa o da forma, que ainda não roda); `keys` são as tônicas (sem
  // `m`; o leitor confere); `answer` vale só com tópico de nota ou acorde.
  ExerciseType.theoryQuiz: {
    'topics': KeyDef(
      ValueType.optionOrList,
      required: true,
      values: _wires(TheoryTopic.values),
    ),
    'keys': const KeyDef(ValueType.keyChoice, fallback: '[C, G, F]'),
    'count': const KeyDef(ValueType.integer, min: 1, max: 40, fallback: '10'),
    'answer': KeyDef(
      ValueType.option,
      values: _wires(TheoryAnswer.values),
      fallback: 'buttons',
    ),
    // Texto, como em `listen-chord`: o `7` sem aspas é número, e vale como 7.
    'qualities': const KeyDef(ValueType.stringList, fallback: '[M, m]'),
  },
  // EX23: o questionário do autor. Cada pergunta é um mapa ([kQuizQuestionKeys]).
  ExerciseType.quiz: {
    'questions': const KeyDef(
      ValueType.quizQuestions,
      required: true,
      minItems: 1,
    ),
    'count': const KeyDef(ValueType.integer, min: 1, max: 40),
    'choices': const KeyDef(ValueType.integer, min: 2, max: 6, fallback: '4'),
  },
  ExerciseType.followForm: {
    'click': _click,
    'mode': KeyDef(
      ValueType.option,
      required: true,
      values: _wires(FollowMode.values),
    ),
    'chart': const KeyDef(ValueType.chartSpec, required: true),
    'key': _key,
    'time': _time,
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 240, fallback: '80'),
    'swing': const KeyDef(ValueType.swing, min: 50, max: 75),
    'choruses': const KeyDef(ValueType.integer, min: 1, max: 20, fallback: '2'),
    'split': const KeyDef(ValueType.note, fallback: 'C4'),
    'questions': const KeyDef(
      ValueType.integer,
      min: 1,
      max: 40,
      fallback: '6',
    ),
    'answer-window': const KeyDef(
      ValueType.integer,
      min: 1,
      max: 16,
      fallback: '4',
    ),
    'enter': const KeyDef(ValueType.enterSpec),
    'cues': KeyDef(
      ValueType.optionOrList,
      values: _wires(FormSignal.values),
      minItems: 1,
      fallback: 'again, next, end',
    ),
    'pattern': const KeyDef(ValueType.patternSpec),
    'intro': KeyDef(
      ValueType.optionOrList,
      values: [..._wires(FormIntro.values), 'random'],
      minItems: 1,
    ),
    'ending': KeyDef(
      ValueType.optionOrList,
      values: [..._wires(FormEnding.values), 'random'],
      minItems: 1,
    ),
    'count-in-by': KeyDef(
      ValueType.option,
      values: _wires(CountInBy.values),
      fallback: 'app',
    ),
    'break-bars': const KeyDef(ValueType.measureRange),
    'break-task': KeyDef(
      ValueType.option,
      values: _wires(BreakTask.values),
      fallback: 'silent',
    ),
    'trade-bars': const KeyDef(
      ValueType.option,
      values: ['4', '8'],
      fallback: '4',
    ),
    'keys': const KeyDef(ValueType.keyChoice, minItems: 1),
    'cycle': KeyDef(ValueType.option, values: _wires(KeyCycle.values)),
    'key-start': KeyDef(
      ValueType.option,
      values: _wires(KeyStart.values),
      fallback: 'written',
    ),
    'backing': const KeyDef(ValueType.backingSpec),
  },
  // EX17, JZ28: a melodia do autor (`file`, com as cifras), o molde ou o
  // estilo, o tom por rodada, a base e a ajuda de antecipação. O `abc` ainda não
  // roda; o leitor o recusa com "ainda não roda".
  ExerciseType.playLeadSheet: {
    'click': _click,
    'file': const KeyDef(ValueType.path, extensions: kScoreExtensions),
    'abc': _abc,
    'pattern': const KeyDef(ValueType.text, fallback: 'block'),
    'style': KeyDef(ValueType.option, values: _wires(LeadStyle.values)),
    'melody': KeyDef(
      ValueType.option,
      values: _wires(LeadMelody.values),
      fallback: 'check',
    ),
    'anticipate': KeyDef(
      ValueType.option,
      values: _wires(LeadAnticipate.values),
      fallback: 'free',
    ),
    'bpm': const KeyDef(ValueType.integer, min: 30, max: 240, fallback: '80'),
    'swing': const KeyDef(ValueType.swing, min: 50, max: 75),
    'split': const KeyDef(ValueType.note, fallback: 'C4'),
    'keys': const KeyDef(ValueType.keyChoice, minItems: 1),
    'cycle': KeyDef(ValueType.option, values: _wires(KeyCycle.values)),
    'key-start': KeyDef(
      ValueType.option,
      values: _wires(KeyStart.values),
      fallback: 'written',
    ),
    'backing': const KeyDef(ValueType.backingSpec),
  },
  ExerciseType.listenProgression: {
    'answer': KeyDef(
      ValueType.option,
      values: _wires(ProgressionAnswer.values),
      fallback: 'choice',
    ),
    'progressions': const KeyDef(
      ValueType.stringList,
      required: true,
      minItems: 1,
    ),
    'key': KeyDef(
      ValueType.option,
      values: [...kKeyNames, 'random'],
      fallback: 'C',
    ),
    'style': KeyDef(
      ValueType.option,
      values: ['block', ...backingStyleNames],
      fallback: 'block',
    ),
    'bpm': const KeyDef(ValueType.integer, min: 50, max: 140, fallback: '90'),
    'count': const KeyDef(ValueType.integer, min: 1, max: 40, fallback: '8'),
  },
};

/// Chaves comuns a todo exercício (`id`, `type`, `title`, `pass`).
Map<String, KeyDef> get commonExerciseKeys => _commonExerciseKeys;

/// Chaves próprias do [type], sem as comuns.
Map<String, KeyDef> typeKeys(ExerciseType type) => _typeKeys[type]!;

/// Todas as chaves aceitas num exercício de [type].
Map<String, KeyDef> exerciseKeys(ExerciseType type) => {
  ..._commonExerciseKeys,
  ..._typeKeys[type]!,
};
