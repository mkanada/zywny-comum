import 'package:yaml/yaml.dart';

import 'course_issue.dart';
import 'course_model.dart';
import 'field_reader.dart';
import 'figure_rules.dart';
import 'lesson_scanner.dart';

import 'package:zywny_music/backing_styles.dart';
import 'package:zywny_music/chord.dart';
import 'package:zywny_music/chord_chart.dart';
import 'package:zywny_music/chord_degree.dart';
import 'package:zywny_music/chord_sequence.dart';
import 'package:zywny_music/chord_voicing.dart';
import 'package:zywny_music/click_plan.dart';
import 'package:zywny_music/comping_patterns.dart';
import 'package:zywny_music/fingering.dart';
import 'package:zywny_music/note_name.dart';
import 'package:zywny_music/progressions.dart';
import 'package:zywny_music/rhythm_grooves.dart';
import 'package:zywny_music/scale.dart';

import 'suggest.dart';
import 'vocabulary.dart';

/// Lê uma marca ` ```zywny-… ` e devolve o bloco da lição, ou `null` se a
/// marca tem erro (já registrado em [issues]).
LessonBlock? parseMark(
  MarkSegment mark,
  FileIssues issues,
  Set<String> existing,
) {
  final reader = FieldReader(issues, existing);
  if (mark.name != kExerciseMark && !kContentMarkKeys.containsKey(mark.name)) {
    final hint = suggestFor(mark.name, kMarkNames);
    issues.error(
      mark.line,
      'marca desconhecida `zywny-${mark.name}`'
      '${hint != null ? ' — você quis dizer `zywny-$hint`?' : ''} '
      '(marcas: ${kMarkNames.map((n) => 'zywny-$n').join(', ')}).',
    );
    return null;
  }
  final map = reader.parseMap(mark.body, mark.bodyLine, blockLine: mark.line);
  if (map == null) return null;
  final where = 'na marca `zywny-${mark.name}`';

  if (mark.name == kExerciseMark) {
    final spec = _parseExercise(map, mark, reader, issues);
    if (spec == null) return null;
    // O leitor já recusou o que não é texto `capítulo.número` (JZ14).
    return ExerciseMark(
      spec,
      mark.line,
      criterion: map['criterion'] as String?,
    );
  }

  final fields = reader.read(
    map,
    kContentMarkKeys[mark.name]!,
    FieldBlock(firstLine: mark.bodyLine, blockLine: mark.line, where: where),
  );
  if (fields.failed) return null;
  final before = issues.errorCount;
  final block = switch (mark.name) {
    'score' => _score(fields, mark, issues),
    'keyboard' => _keyboard(fields, mark, issues),
    'chart' => _chart(fields, mark, issues),
    'check' => CheckMark(
      line: mark.line,
      id: fields.get<String>('id')!,
      question: fields.get<String>('question')!,
      criterion: fields.get<String>('criterion')!,
      recording: fields.get<String>('recording'),
    ),
    'audio' => AudioMark(
      line: mark.line,
      file: fields.get<String>('file')!,
      caption: fields.get<String>('caption'),
    ),
    _ => VideoMark(
      line: mark.line,
      link: fields.get<String>('link')!,
      caption: fields.get<String>('caption'),
    ),
  };
  return issues.errorCount > before ? null : block;
}

/// `abc` xor `file`; devolve a fonte ou `null` (erro registrado).
ScoreSource? _scoreSource(Fields f, FileIssues issues, {String? missing}) {
  final abc = f.get<String>('abc');
  final file = f.get<String>('file');
  if (abc != null && file != null) {
    issues.error(f.lineOf('file'), 'use só um: `abc` ou `file`, não os dois.');
    return null;
  }
  if (abc != null) return AbcSource(abc);
  if (file != null) return FileSource(file);
  issues.error(f.blockLine, missing ?? 'informe `abc` ou `file`.');
  return null;
}

/// `keys:` do `play-score` (EX05): `all`, `random` ou a lista de tons. Um valor
/// inválido já deu erro no leitor (e a chave some do `Fields`).
KeyChoice? _keyChoice(Fields f) {
  final value = f.get<Object>('keys');
  if (value is List<Object>) return FixedKeys(value.cast<String>());
  return switch (value) {
    'all' => const AllKeys(),
    'random' => const RandomKeys(),
    _ => null,
  };
}

/// Os tons do `play-score` (EX05) não se misturam: `keys` ou `cycle`, nunca os
/// dois. O `key-start` pede um dos dois, e com `keys: random` não há começo
/// para ele.
bool _keyRules(Fields f, FileIssues issues) {
  var ok = true;
  if (f.has('keys') && f.has('cycle')) {
    issues.error(
      f.lineOf('cycle'),
      '`keys` e `cycle` não valem juntos: escolha uma lista de tons ou um ciclo.',
    );
    ok = false;
  }
  if (f.has('key-start')) {
    if (!f.has('keys') && !f.has('cycle')) {
      issues.error(
        f.lineOf('key-start'),
        '`key-start` só vale com `keys` ou `cycle`.',
      );
      ok = false;
    } else if (f.get<Object>('keys') == 'random') {
      issues.error(
        f.lineOf('key-start'),
        '`key-start` não vale com `keys: random`: o sorteio não tem começo.',
      );
      ok = false;
    }
  }
  return ok;
}

/// As regras do `play-score` da leitura pela música (T18): o `.mxl`, o
/// `transpose` e o `student` (a parte do aluno). Devolve `false` se algo não
/// vale; o erro já foi dado em [issues].
bool _playScoreT18Rules(Fields f, ScoreSource source, FileIssues issues) {
  final cumulative = f.has('practice');
  final sequence = f.get<String>('hand') == 'sequence';
  // Cada regra confere o que lhe cabe, sem parar na primeira.
  final mxl = _mxlRules(f, cumulative, issues);
  final transpose = _transposeRules(f, issues);
  final student =
      !f.has('student') ||
      _studentRules(f, source, issues, cumulative || sequence);
  return mxl && transpose && student;
}

/// Um `.mxl` não vale com `keys`, `cycle` nem `practice: cumulative`.
bool _mxlRules(Fields f, bool cumulative, FileIssues issues) {
  final file = f.get<String>('file');
  if (file == null || !file.toLowerCase().endsWith('.mxl')) return true;
  if (!f.has('keys') && !f.has('cycle') && !cumulative) return true;
  issues.error(
    f.lineOf('file'),
    'um `.mxl` não vale com `keys`, `cycle` nem `practice: cumulative`: '
    'use o `.musicxml` descompactado.',
  );
  return false;
}

/// `transpose` não vale junto com `keys` nem `cycle`.
bool _transposeRules(Fields f, FileIssues issues) {
  if (!f.has('transpose') || (!f.has('keys') && !f.has('cycle'))) return true;
  issues.error(
    f.lineOf('transpose'),
    '`transpose` não vale junto com `keys` nem `cycle`: escolha um jeito de '
    'mudar o tom.',
  );
  return false;
}

/// `student` (a parte do aluno): só com `file`, sem `practice: cumulative` nem
/// `hand: sequence` ([practiceOrSequence]), e sem id repetido.
bool _studentRules(
  Fields f,
  ScoreSource source,
  FileIssues issues,
  bool practiceOrSequence,
) {
  var ok = true;
  if (source is! FileSource) {
    issues.error(
      f.lineOf('student'),
      '`student` só vale com `file`: os ids das notas vêm do arquivo '
      'MusicXML.',
    );
    ok = false;
  }
  if (practiceOrSequence) {
    issues.error(
      f.lineOf('student'),
      '`student` não vale com `practice: cumulative` nem `hand: sequence`.',
    );
    ok = false;
  }
  final unique = _studentIdsUnique(f, issues);
  return ok && unique;
}

bool _studentIdsUnique(Fields f, FileIssues issues) {
  var ok = true;
  final seen = <String>{};
  for (final item in f.get<List<Object>>('student') ?? const <Object>[]) {
    final ids = '$item'.split(RegExp(r'\s+')).where((id) => id.isNotEmpty);
    for (final id in ids) {
      if (!seen.add(id)) {
        issues.error(
          f.lineOf('student'),
          'o id `$id` aparece duas vezes em `student`.',
        );
        ok = false;
      }
    }
  }
  return ok;
}

ScoreMark? _score(Fields f, MarkSegment mark, FileIssues issues) {
  final source = _scoreSource(f, issues);
  if (source == null) return null;
  _headerKeys(f, source, ['clef', 'key', 'time'], issues);
  return ScoreMark(
    line: mark.line,
    source: source,
    clef: _enumOf(Clef.values, f.get<String>('clef')) ?? Clef.treble,
    key: f.get<String>('key'),
    time: f.get<String>('time'),
    highlight: f.get<List<Object>>('highlight')?.cast<Pitch>() ?? const [],
    caption: f.get<String>('caption'),
  );
}

/// `clef`/`key`/`time` só fazem sentido num `abc` de corpo: o ABC completo
/// (`X:`) e o `.musicxml` já trazem o cabeçalho.
void _headerKeys(
  Fields f,
  ScoreSource source,
  List<String> keys,
  FileIssues issues,
) {
  final given = keys.where(f.has).toList();
  if (given.isEmpty) return;
  final names = given.map((k) => '`$k`').join(', ');
  if (source is AbcSource && source.isComplete) {
    issues.error(
      f.lineOf(given.first),
      'um `abc` com `X:` já traz o cabeçalho: tire $names.',
    );
  } else if (source is FileSource) {
    issues.error(
      f.lineOf(given.first),
      '$names só valem com `abc`; o arquivo `.musicxml` traz o cabeçalho.',
    );
  }
}

KeyboardMark? _keyboard(Fields f, MarkSegment mark, FileIssues issues) {
  final from = f.get<Pitch>('from') ?? Pitch.parse('C3');
  final to = f.get<Pitch>('to') ?? Pitch.parse('C5');
  final marked = f.get<List<Object>>('mark')?.cast<Pitch>() ?? const [];
  if (from.midi > to.midi) {
    issues.error(
      f.lineOf('from'),
      '`from` ($from) precisa ser mais grave que `to` ($to).',
    );
    return null;
  }
  for (final pitch in marked) {
    if (pitch.midi < from.midi || pitch.midi > to.midi) {
      issues.error(
        f.lineOf('mark'),
        'a nota `$pitch` em `mark` está fora da faixa $from-$to do teclado.',
      );
      return null;
    }
  }
  return KeyboardMark(
    line: mark.line,
    from: from,
    to: to,
    mark: marked,
    names: f.get<bool>('names') ?? false,
    caption: f.get<String>('caption'),
  );
}

/// `zywny-chart` (EX09): ou o texto da grade (`chart`), ou uma progressão da
/// biblioteca (`progression`), nunca os dois. O texto passa pelo leitor de
/// grades aqui, para o erro sair na lição; o erro traz a coluna na linha.
ChartMark? _chart(Fields f, MarkSegment mark, FileIssues issues) {
  final text = f.get<String>('chart');
  final progression = f.get<String>('progression');
  if (text == null && progression == null) {
    issues.error(
      f.blockLine,
      'informe `chart` (a grade escrita) ou `progression` (um nome da '
      'biblioteca).',
    );
    return null;
  }
  if (text != null && progression != null) {
    issues.error(
      f.lineOf('progression'),
      'use só um: `chart` ou `progression`, não os dois.',
    );
    return null;
  }
  if (progression == null && f.has('bars')) {
    issues.error(
      f.lineOf('bars'),
      '`bars` só vale com `progression`: a grade escrita já tem os seus '
      'compassos.',
    );
    return null;
  }
  final key = f.get<String>('key') ?? 'C';
  final time = f.get<String>('time') ?? '4/4';
  if (!_gradeReads(f, issues)) return null;
  return ChartMark(
    line: mark.line,
    key: key,
    time: time,
    chart: text,
    progression: progression,
    bars: f.get<int>('bars'),
    degrees: f.get<bool>('degrees') ?? false,
    caption: f.get<String>('caption'),
  );
}

/// Confere a grade da marca: o nome da progressão, ou o texto lido pelo leitor
/// do EX09 (cada erro sai com a coluna). Falso se há erro.
bool _gradeReads(Fields f, FileIssues issues) => _gradeOf(
  issues: issues,
  reading: (
    text: f.get<String>('chart'),
    progression: f.get<String>('progression'),
    key: f.get<String>('key') ?? 'C',
    time: f.get<String>('time') ?? '4/4',
    textLine: f.lineOf('chart'),
    progressionLine: f.lineOf('progression'),
  ),
);

/// A grade de uma marca ou de um exercício: o nome da progressão da biblioteca,
/// ou o texto lido pelo leitor do EX09 (cada erro sai com a coluna).
bool _gradeOf({
  required ({
    String? text,
    String? progression,
    String key,
    String time,
    int textLine,
    int progressionLine,
  })
  reading,
  required FileIssues issues,
}) {
  final text = reading.text;
  final progression = reading.progression;
  final key = reading.key;
  final time = reading.time;
  final textLine = reading.textLine;
  final progressionLine = reading.progressionLine;
  if (progression != null) {
    if (progressionNamed(progression) != null) return true;
    final hint = suggestFor(progression, [
      for (final p in kProgressions) p.name,
    ]);
    issues.error(
      progressionLine,
      'não há a progressão `$progression` na biblioteca'
      '${hint != null ? ' — você quis dizer `$hint`?' : ''}.',
    );
    return false;
  }
  final grade = ChordChart.parse(
    text!,
    key: KeySpec.parse(key)!,
    time: time,
    error: (message, col) =>
        issues.error(textLine, 'na grade (coluna $col): $message'),
  );
  return grade != null;
}

T? _enumOf<T extends WireEnum>(List<T> values, String? wire) =>
    wire == null ? null : values.firstWhere((v) => v.wire == wire);

ExerciseSpec? _parseExercise(
  YamlMap map,
  MarkSegment mark,
  FieldReader reader,
  FileIssues issues,
) {
  final type = _exerciseTypeOf(map, mark, issues);
  if (type == null) return null;
  final f = reader.read(
    map,
    exerciseKeys(type),
    FieldBlock(
      firstLine: mark.bodyLine,
      blockLine: mark.line,
      where: 'no exercício `${type.wire}`',
    ),
  );
  final before = issues.errorCount;
  // `pass` é conferido mesmo se outra chave falhou: o autor vê tudo de uma vez.
  _checkPass(type, f.get<Fields>('pass'), issues, (
    realtime: _isRealtime(type, f),
    hasTempo: _hasTempo(type, f),
  ));
  _checkBalanceVoice(type, f, issues);
  if (f.failed) return null;
  final spec = _buildExercise(type, f, mark, issues);
  if (spec != null) {
    _clickRules(spec, f, issues);
    _clickPassRules(spec, f, issues);
    _meterPassRules(spec, f, issues);
    _rubatoRules(spec, f, issues);
  }
  return issues.errorCount > before ? null : spec;
}

/// `click:` (JZ07): não vale com `metronome:`; `2-4` só em 4/4 (o compasso de
/// uma partitura em arquivo ou ABC só o Verovio sabe: quem o confere é o app, ao
/// abrir a rodada, e o `--render`); sem andamento não tem efeito (aviso).
void _clickRules(ExerciseSpec spec, Fields f, FileIssues issues) {
  if (!f.has('click')) return;
  if (f.has('metronome')) {
    issues.error(
      f.lineOf('click'),
      '`click` e `metronome` não valem juntos: fique com o `click` (`all` é o '
      '`metronome: true`, e `none` é o `false`).',
    );
  }
  if (_clickWithoutTempo(spec) case final reason?) {
    issues.warning(
      f.lineOf('click'),
      '`click` não tem efeito $reason, ou tire `click`.',
    );
    return;
  }
  if (spec.click != const ClickPlan.twoAndFour()) return;
  final time = switch (spec) {
    RhythmSpec(:final time) => time,
    PlayChartSpec(:final time) => time,
    TargetNotesSpec(:final time) => time,
    FollowFormSpec(:final time) => time,
    ImproviseSpec(:final time) => time,
    _ => null,
  };
  if (time != null && time != '4/4' && time != 'C') {
    issues.error(
      f.lineOf('click'),
      '`click: 2-4` só vale em 4/4, e o exercício é em $time: use `all` ou '
      '`farol`.',
    );
  }
  if (spec case PlayChordSpec(:final beats) when beats != 4) {
    issues.error(
      f.lineOf('click'),
      '`click: 2-4` só vale em 4/4, e cada acorde dura $beats tempos: use '
      '`beats: 4`, `all` ou `farol`.',
    );
  }
}

/// `click-turn` e `click-return` (JZ08) só se medem com o `click` que os
/// explica: a virada com `2-4`, a volta com `{on, off}`.
void _clickPassRules(ExerciseSpec spec, Fields f, FileIssues issues) {
  final pass = f.get<Fields>('pass');
  if (pass == null) return;
  // O tipo que não aceita a chave já tem o erro dele (`_checkPass`).
  bool accepts(String key) => kPassKeys[key]!.types.contains(spec.type);
  if (pass.has('click-turn') &&
      accepts('click-turn') &&
      spec.click != const ClickPlan.twoAndFour()) {
    issues.error(
      pass.lineOf('click-turn'),
      '`click-turn` pede `click: 2-4`: sem o clique no 2 e no 4 não há o que '
      'virar.',
    );
  }
  if (pass.has('click-return') &&
      accepts('click-return') &&
      spec.click?.mode != ClickMode.onOff) {
    issues.error(
      pass.lineOf('click-return'),
      '`click-return` pede `click: {on: 4, off: 4}` (o clique que some e '
      'volta).',
    );
  }
}

/// `pass: {rubato}` (JZ13b): o aluno toca no tempo dele, então nada que se meça
/// contra o relógio vale junto, nem o que o app tocaria no tempo.
void _rubatoRules(ExerciseSpec spec, Fields f, FileIssues issues) {
  final pass = f.get<Fields>('pass');
  if (pass == null || !pass.has('rubato') || spec is! PlayScoreSpec) return;
  const exercise = {
    'click': 'o clique marca o relógio, e com `rubato` só há a contagem',
    'swing': 'o swing põe cada colcheia num instante do relógio',
    'curtain': 'a cortina anda com o relógio',
    'student': 'a parte do app tocaria no relógio, e com `rubato` o app cala',
  };
  for (final MapEntry(:key, value: why) in exercise.entries) {
    if (f.has(key)) {
      issues.error(f.lineOf(key), '`$key` não vale com `rubato`: $why.');
    }
  }
  const measured = {
    'speed': 'não há andamento a cobrar, o aluno escolhe o dele',
    'tempo-ladder': 'a escada é de andamento, e o aluno escolhe o dele',
    'swing': 'mede onde a colcheia cai no tempo do relógio',
    'steadiness': 'mede o atraso de cada nota contra o relógio',
    'staccato': 'compara quanto a nota soou com a duração no relógio',
  };
  for (final MapEntry(:key, value: why) in measured.entries) {
    if (pass.has(key)) {
      issues.error(pass.lineOf(key), '`$key` não vale com `rubato`: $why.');
    }
  }
}

/// Os medidores do JZ13 só passam onde o exercício tem o que eles medem: a mão
/// pedida, a voz, o acento ou o preenchimento.
void _meterPassRules(ExerciseSpec spec, Fields f, FileIssues issues) {
  final pass = f.get<Fields>('pass');
  if (pass == null) return;
  bool wants(String key) =>
      pass.has(key) && kPassKeys[key]!.types.contains(spec.type);
  void refuse(String key, String message) =>
      issues.error(pass.lineOf(key), message);
  final criteria = spec.pass;

  if (wants('steadiness') && criteria.steadinessHand != null) {
    final why = _noSteadinessHand(spec, criteria.steadinessHand!);
    if (why != null) refuse('steadiness', '`steadiness` com `hand`: $why');
  }
  if (wants('fill')) {
    final voice = criteria.balanceVoice;
    if (voice != 'right' && voice != 'left') {
      refuse(
        'fill',
        '`fill` pede `balance-voice: right` ou `left`: a mão da melodia (a '
            'outra é o preenchimento).',
      );
    }
  }
  if (spec case PlayChartSpec(:final pattern)) {
    if (wants('accents') && !_hasAccentAndPlain(pattern)) {
      refuse(
        'accents',
        '`accents` no `play-chart` pede um molde escrito com acento (`C>`) e '
            'sem acento: o `pattern: ${pattern.name}` não marca nenhum assim.',
      );
    }
    if (wants('balance')) {
      final voice = criteria.balanceVoice;
      if (voice == 'right' || voice == 'left') {
        if (!_attacksHand(pattern, 'left') || !_attacksHand(pattern, 'right')) {
          refuse(
            'balance',
            '`balance-voice: $voice` compara as duas mãos, e o molde '
                '`${pattern.name}` só toca uma.',
          );
        }
      } else if (!_hasVoices(pattern)) {
        refuse(
          'balance',
          '`balance` compara as notas tocadas juntas, e o molde '
              '`${pattern.name}` nunca pede duas.',
        );
      }
    }
  }
  if (spec case PlayLeadSheetSpec(:final style)) {
    if (wants('together') && !LeadStyle.blockStyles.contains(style)) {
      refuse(
        'together',
        '`together` no `play-lead-sheet` só vale nos estilos de bloco '
            '(${[for (final s in LeadStyle.blockStyles) s.wire].join(', ')}): '
            'sem blocos não há o que medir.',
      );
    }
  }
  if (spec case PlayLeadSheetSpec(melody: LeadMelody.free)) {
    if (wants('accents')) {
      refuse(
        'accents',
        '`accents` compara os acentos escritos da melodia, e com '
            '`melody: free` ela não é cobrada.',
      );
    }
  }
}

/// Por que o exercício não tem a mão [hand] para medir; `null` se tem.
String? _noSteadinessHand(ExerciseSpec spec, String hand) {
  final name = hand == 'left' ? 'esquerda' : 'direita';
  final missing = 'este exercício não pede nada na mão $name.';
  String? pattern(CompingPattern? p) =>
      p == null || _attacksHand(p, hand) ? null : missing;
  return switch (spec) {
    RhythmSpec(right: null) =>
      hand == 'right' ? null : 'o `rhythm` de uma mão só não tem a esquerda.',
    RhythmSpec(left: null) =>
      hand == 'right' ? null : 'o `rhythm` de uma mão só não tem a esquerda.',
    PlayScoreSpec(hand: final h) =>
      h == HandChoice.right && hand == 'left' ||
              h == HandChoice.left && hand == 'right'
          ? missing
          : null,
    PlayPatternSpec(hand: final h) =>
      h == PatternHand.right && hand == 'left' ||
              h == PatternHand.left && hand == 'right'
          ? missing
          : null,
    PlayChartSpec(pattern: final p) => pattern(p),
    PlayLeadSheetSpec(melody: LeadMelody.free) when hand == 'right' =>
      'com `melody: free` a melodia não é cobrada.',
    PlayLeadSheetSpec(style: null, pattern: final name) => pattern(
      name == 'any' ? null : compingPatternNamed(name),
    ),
    _ => null,
  };
}

/// Os símbolos que o molde toca, por mão.
Iterable<CompingSymbol> _symbolsOf(CompingPattern pattern, String hand) => [
  for (final bar in hand == 'left' ? pattern.leftBars : pattern.rightBars)
    for (final symbol in bar)
      if (symbol.isAttack) symbol,
];

bool _attacksHand(CompingPattern pattern, String hand) =>
    pattern.name == 'any' || _symbolsOf(pattern, hand).isNotEmpty;

bool _hasAccentAndPlain(CompingPattern pattern) {
  if (pattern.name == 'any') return false;
  final all = [..._symbolsOf(pattern, 'left'), ..._symbolsOf(pattern, 'right')];
  return all.any((s) => s.accent) && all.any((s) => !s.accent);
}

/// O molde pede duas notas juntas em algum lugar: um acorde, um par de graus ou
/// as duas mãos no mesmo ponto.
bool _hasVoices(CompingPattern pattern) {
  if (pattern.name == 'any') return true;
  final left = pattern.leftBars, right = pattern.rightBars;
  for (var b = 0; b < left.length; b++) {
    for (var i = 0; i < left[b].length; i++) {
      final l = left[b][i], r = right[b][i];
      if (l.isAttack && r.isAttack) return true;
      for (final s in [l, r]) {
        if (s.kind == CompingKind.chord || s.kind == CompingKind.dyad) {
          return true;
        }
      }
    }
  }
  return false;
}

/// Por que o exercício não tem andamento onde o `click` soar; `null` se tem.
String? _clickWithoutTempo(ExerciseSpec spec) => switch (spec) {
  PlayScoreSpec(:final mode) || PlayPatternSpec(:final mode)
      when !mode.hasTempo =>
    'no modo espera: use `mode: realtime`',
  PlayChordSpec(bpm: null) => 'sem andamento: ponha `bpm`',
  HarmonizeSpec(mode: HarmonizeMode.degrees) =>
    'no modo `degrees`: use `mode: play`',
  _ => null,
};

/// O tipo do exercício (a chave `type`); `null` se falta ou não existe, com o
/// erro já dado.
ExerciseType? _exerciseTypeOf(
  YamlMap map,
  MarkSegment mark,
  FileIssues issues,
) {
  final typeNode = map.nodes['type'];
  final wires = ExerciseType.values.map((t) => t.wire).toList();
  final typeName = typeNode?.value;
  final type = typeName is String
      ? ExerciseType.values.where((t) => t.wire == typeName).firstOrNull
      : null;
  if (type != null) return type;
  final line = typeNode == null
      ? mark.line
      : mark.bodyLine + typeNode.span.start.line;
  if (typeNode == null) {
    issues.error(
      line,
      'falta a chave obrigatória `type` na marca `zywny-exercise` '
      '(tipos: ${wires.join(', ')}).',
    );
  } else {
    final hint = typeName is String ? suggestFor(typeName, wires) : null;
    issues.error(
      line,
      'tipo de exercício desconhecido `$typeName`'
      '${hint != null ? ' — você quis dizer `$hint`?' : ''} '
      '(tipos: ${wires.join(', ')}).',
    );
  }
  return null;
}

/// Os tipos que são sempre em tempo real, e o `play-score`/`play-pattern` com
/// `mode: realtime`: o `pass` deles aceita `realtime`.
bool _isRealtime(ExerciseType type, Fields f) =>
    type == ExerciseType.rhythm ||
    type == ExerciseType.playChart ||
    type == ExerciseType.playLeadSheet ||
    type == ExerciseType.improvise ||
    ((type == ExerciseType.playScore || type == ExerciseType.playPattern) &&
        f.get<String>('mode') == 'realtime');

/// Os tipos com andamento: o tempo real (`_isRealtime`) e o `play-score`/
/// `play-pattern` com `mode: hold` (ND03). No `hold` a duração de cada nota no
/// relógio depende do `speed`; os medidores (legato, pedal…) seguem só no
/// tempo real, por isso `_checkPass` separa as duas perguntas.
bool _hasTempo(ExerciseType type, Fields f) =>
    _isRealtime(type, f) ||
    ((type == ExerciseType.playScore || type == ExerciseType.playPattern) &&
        f.get<String>('mode') == 'hold');

PassCriteria _pass(Fields? pass) => PassCriteria(
  accuracy: pass?.get<int>('accuracy') ?? 90,
  rounds: pass?.get<int>('rounds') ?? 1,
  speed: pass?.get<int>('speed') ?? 100,
  timeLimit: pass?.get<int>('time-limit'),
  legato: pass?.get<int>('legato'),
  staccato: pass?.get<int>('staccato'),
  dynamics: pass?.get<bool>('dynamics') ?? false,
  balance: pass?.get<int>('balance'),
  pedal: pass?.get<int>('pedal'),
  steadiness: switch (pass?.values['steadiness']) {
    final int value => value,
    (hand: String _, :final int max) => max,
    _ => null,
  },
  steadinessHand: switch (pass?.values['steadiness']) {
    (:final String hand, max: int _) => hand,
    _ => null,
  },
  offbeatAccent: switch (pass?.values['offbeat-accent']) {
    final (int, int) range => range,
    _ => null,
  },
  fill: pass?.get<int>('fill'),
  rubato: switch (pass?.values['rubato']) {
    final (int, int) range => range,
    _ => null,
  },
  swing: _swingRangeOf(pass),
  swingAuto: pass?.values['swing'] == 'auto',
  accents: pass?.get<int>('accents'),
  choruses: pass?.get<int>('choruses'),
  source: pass?.get<int>('source'),
  rule: pass?.get<int>('rule'),
  tempoLadder: _ladderOf(pass?.get<Fields>('tempo-ladder')),
  evenness: pass?.get<int>('evenness'),
  together: pass?.get<int>('together'),
  balanceVoice: pass?.get<String>('balance-voice'),
  clickTurn: pass?.get<int>('click-turn'),
  clickReturn: pass?.get<int>('click-return'),
  keys: pass?.get<int>('keys'),
  form: pass?.get<int>('form'),
  uses: pass?.get<int>('uses'),
  anticipations: pass?.get<int>('anticipations'),
);

/// A faixa de `pass.swing`; `null` sem ela ou com `auto`.
(int, int)? _swingRangeOf(Fields? pass) => switch (pass?.values['swing']) {
  final (int, int) range => range,
  _ => null,
};

/// O `tempo-ladder` lido (EX22). Com uma chave faltando, o erro já foi
/// registrado pelo leitor, e a especificação sai de qualquer jeito (com
/// `null`): o `pass` sem escada não é usado.
TempoLadder? _ladderOf(Fields? f) {
  final from = f?.get<int>('from');
  final to = f?.get<int>('to');
  final step = f?.get<int>('step');
  final back = f?.get<int>('back');
  if (from == null || to == null || step == null || back == null) return null;
  return TempoLadder(from: from, to: to, step: step, back: back);
}

/// `tempo-ladder` (EX22) troca o `speed` (o andamento é o da escada), e a meta
/// (`to`) não fica abaixo do começo (`from`).
void _checkLadder(Fields pass, FileIssues issues) {
  if (!pass.has('tempo-ladder')) return;
  final line = pass.lineOf('tempo-ladder');
  if (pass.has('speed')) {
    issues.error(
      pass.lineOf('speed'),
      '`speed` não vale junto com `tempo-ladder`: a escada já põe o andamento '
      '(tire `speed`).',
    );
  }
  final ladder = pass.get<Fields>('tempo-ladder');
  final from = ladder?.get<int>('from');
  final to = ladder?.get<int>('to');
  if (from != null && to != null && to < from) {
    issues.error(
      line,
      '`tempo-ladder`: a meta (`to: $to`) fica abaixo do começo (`from: $from`).',
    );
  }
}

/// `pass` só pode ter as chaves que valem no tipo (e `speed` só com andamento:
/// tempo real ou `hold`; os medidores só com tempo real).
void _checkPass(
  ExerciseType type,
  Fields? pass,
  FileIssues issues,
  ({bool realtime, bool hasTempo}) tempo,
) {
  if (pass == null) return;
  _checkLadder(pass, issues);
  for (final key in pass.values.keys) {
    final rule = kPassKeys[key]!;
    if (!rule.types.contains(type)) {
      issues.error(
        pass.lineOf(key),
        '`$key` não vale em `${type.wire}`: ${rule.note ?? 'ver a '
                'especificação'}.',
      );
    } else if (rule.realtimeOnly &&
        !(key == 'speed' ? tempo.hasTempo : tempo.realtime)) {
      issues.error(
        pass.lineOf(key),
        key == 'speed'
            ? 'o modo espera não tem andamento: tire `speed` ou use '
                  '`mode: realtime` ou `mode: hold`.'
            : 'o modo espera não mede o tempo tocado: tire `$key` ou use '
                  '`mode: realtime`.',
      );
    }
  }
}

/// `balance-voice` (EX24) escolhe a voz que o `balance` mede: sem ele não há o
/// que medir, e `right`/`left` pedem as duas mãos.
void _checkBalanceVoice(ExerciseType type, Fields f, FileIssues issues) {
  final pass = f.get<Fields>('pass');
  final voice = pass?.get<String>('balance-voice');
  if (pass == null || voice == null) return;
  final line = pass.lineOf('balance-voice');
  if (!pass.has('balance') && !pass.has('fill')) {
    issues.error(
      line,
      '`balance-voice` pede `balance` ou `fill` (a diferença mínima).',
    );
  }
  if (voice != 'right' && voice != 'left') return;
  final hand = f.get<String>('hand');
  // O `play-pattern` sem `hand` é só da direita; o `play-score`, das duas.
  final oneHand =
      hand == 'right' ||
      hand == 'left' ||
      (hand == null && type == ExerciseType.playPattern);
  if (oneHand) {
    issues.error(
      line,
      '`balance-voice: $voice` compara as duas mãos: use `hand: both`.',
    );
  }
}

/// Os naturais de [range] que o `only` aceita (todos, sem `only`).
List<Pitch> _pool(NoteRange range, OnlyOn? only) => [
  for (final pitch in range.naturals)
    if (only == null || (only == OnlyOn.lines) == pitch.onLine) pitch,
];

/// As regras da leitura de notas de um exercício: quantas notas vêm por padrão,
/// se só valem as naturais (com as [letters] escolhidas) e de qual chave lê.
class _NotesRule {
  const _NotesRule({
    required this.defaultCount,
    this.naturalsOnly = false,
    this.letters,
    this.key = 'notes',
  });

  final int defaultCount;
  final bool naturalsOnly;
  final List<String>? letters;
  final String key;
}

/// `notes` como [NotesSpec]; confere faixa, `only` e quantidade. [letters]
/// e [naturalsOnly] valem para o `name-note`. [key] lê outra chave com a
/// mesma sintaxe (o `roots` do `listen-chord`).
NotesSpec? _notes(Fields f, FileIssues issues, _NotesRule rule) {
  final raw = f.values[rule.key];
  final line = f.lineOf(rule.key);
  if (raw is List) {
    return _fixedNotes(raw.cast<Pitch>(), line, rule, issues);
  }
  final random = raw as Fields;
  if (random.failed) return null;
  return _randomNotes(random, line, rule, issues);
}

/// Notas escritas: cada uma tem de caber no tipo (`naturalsOnly`, `letters`).
NotesSpec? _fixedNotes(
  List<Pitch> notes,
  int line,
  _NotesRule rule,
  FileIssues issues,
) {
  final letters = rule.letters;
  for (final pitch in notes) {
    if (rule.naturalsOnly && !pitch.isNatural) {
      issues.error(
        line,
        '`$pitch` tem sustenido ou bemol: neste tipo só '
        'valem as notas naturais.',
      );
      return null;
    }
    if (letters != null && !letters.contains(pitch.step)) {
      issues.error(
        line,
        '`$pitch` não tem botão em `choices` '
        '(${letters.join(', ')}): a pergunta ficaria sem resposta.',
      );
      return null;
    }
  }
  return FixedNotes(notes);
}

/// O sorteio (`random`, `only`, `count`): a faixa precisa de duas notas, e
/// com `only` ter pelo menos duas; as notas sorteadas têm de caber em
/// `letters`. [line] é a linha de `notes`.
NotesSpec? _randomNotes(
  Fields random,
  int line,
  _NotesRule rule,
  FileIssues issues,
) {
  final range = _randomRange(random, issues);
  if (range == null) return null;
  final only = _enumOf(OnlyOn.values, random.get<String>('only'));
  if (range.to.midi == range.from.midi) {
    issues.error(
      random.lineOf('random'),
      'a faixa $range tem uma nota só: o sorteio '
      'precisa de pelo menos duas.',
    );
    return null;
  }
  final pool = _pool(range, only);
  if (only != null && pool.length < 2) {
    issues.error(
      random.lineOf('only'),
      'a faixa $range tem ${pool.length} '
      '${only == OnlyOn.lines ? 'nota em linha' : 'nota em espaço'}: '
      'com `only: ${only.wire}` o sorteio precisa de pelo menos duas.',
    );
    return null;
  }
  final letters = rule.letters;
  if (letters != null) {
    final missing = {for (final p in pool) p.step}
        .where((l) => !letters.contains(l));
    if (missing.isNotEmpty) {
      issues.error(
        line,
        'a faixa $range sorteia ${missing.join(', ')}, '
        '${missing.length == 1 ? 'que não tem botão' : 'que não têm botão'} '
        'em `choices` (${letters.join(', ')}).',
      );
      return null;
    }
  }
  return RandomNotes(
    range: range,
    count: random.get<int>('count') ?? rule.defaultCount,
    only: only,
  );
}

/// A faixa do sorteio (`random: C4-G5`): `null`, com o erro, se não é uma faixa.
NoteRange? _randomRange(Fields random, FileIssues issues) {
  final text = random.get<String>('random')!;
  final range = NoteRange.tryParse(text);
  if (range != null) return range;
  issues.error(
    random.lineOf('random'),
    '`$text` não é uma faixa de notas: escreva da mais grave para a mais '
    'aguda, como C4-G5.',
  );
  return null;
}

/// Cada figura precisa caber em um compasso de [time].
bool _figuresFit(
  List<Figure> figures,
  String time,
  Fields f,
  FileIssues issues,
) {
  final length = measureUnits(time);
  for (final figure in figures) {
    if (figure.units > length) {
      issues.error(
        f.lineOf('figures'),
        'a figura `${figure.wire}` não cabe em um compasso $time.',
      );
      return false;
    }
  }
  if (!figuresTileMeasure(figures, time)) {
    issues.error(
      f.lineOf('figures'),
      figures.every((x) => x.rest)
          ? '`figures` só tem pausas: o aluno não teria o que tocar.'
          : 'estas `figures` não preenchem um compasso $time sem sobra '
                '(colcheias saem em pares) e com ao menos uma nota: junte '
                'uma figura que complete o compasso.',
    );
    return false;
  }
  // Nos compassos de sempre, uma figura sem lugar já se aceitava (e nunca saía).
  for (final figure in unusableFigures(figures, time)) {
    if (!figure.isSubdivision && kTimeSignatures.contains(time)) continue;
    issues.error(
      f.lineOf('figures'),
      'a figura `${figure.wire}` não tem lugar em um compasso $time com estas '
      '`figures`: o sorteio nunca a usaria.',
    );
    return false;
  }
  return true;
}

/// O cabeçalho de um exercício: o id, o título, a linha, e o bloco `pass:`.
typedef _Head = ({String id, String title, int line, Fields? pass});

ExerciseSpec? _buildExercise(
  ExerciseType type,
  Fields f,
  MarkSegment mark,
  FileIssues issues,
) {
  final head = (
    id: f.get<String>('id')!,
    title: f.get<String>('title')!,
    line: mark.line,
    pass: f.get<Fields>('pass'),
  );
  return switch (type) {
    ExerciseType.findKey => _findKeySpec(f, head, issues),
    ExerciseType.playNotes => _playNotesSpec(f, head, issues),
    ExerciseType.nameNote => _nameNoteSpec(f, head, issues),
    ExerciseType.rhythm => _rhythm(f, head, issues),
    ExerciseType.countBeats => _countBeatsSpec(f, head, issues),
    ExerciseType.playScore => _playScoreSpec(f, head, issues),
    ExerciseType.choice => _choiceSpec(f, head, issues),
    ExerciseType.listenNote => _listenNoteSpec(f, head, issues),
    ExerciseType.listenInterval => _listenIntervalSpec(f, head, issues),
    ExerciseType.listenScore => _listenScoreSpec(f, head, issues),
    ExerciseType.playChord => _playChord(f, head, issues),
    ExerciseType.playPattern => _playPattern(f, head, issues),
    ExerciseType.playChart => _playChart(f, head, issues),
    ExerciseType.listenChord => _listenChord(f, head, issues),
    ExerciseType.listenGroove => _listenGroove(f, head, issues),
    ExerciseType.echo => _echo(f, head, issues),
    ExerciseType.listenProgression => _listenProgression(f, head, issues),
    ExerciseType.harmonize => _harmonize(f, head, issues),
    ExerciseType.playLeadSheet => _playLeadSheet(f, head, issues),
    ExerciseType.targetNotes => _targetNotes(f, head, issues),
    ExerciseType.improvise => _improvise(f, head, issues),
    ExerciseType.followForm => _followForm(f, head, issues),
    ExerciseType.theoryQuiz => _theoryQuiz(f, head, issues),
    ExerciseType.quiz => _quiz(f, head, issues),
  };
}

ExerciseSpec? _findKeySpec(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final notes = _notes(f, issues, _NotesRule(defaultCount: 10));
  if (notes == null) return null;
  return FindKeySpec(
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    notes: notes,
    octave:
        _enumOf(OctaveRule.values, f.get<String>('octave')) ?? OctaveRule.any,
  );
}

ExerciseSpec? _playNotesSpec(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final notes = _notes(f, issues, _NotesRule(defaultCount: 12));
  if (notes == null) return null;
  final accidentals =
      _enumOf(Accidentals.values, f.get<String>('accidentals')) ??
      Accidentals.none;
  if (f.has('accidentals') && notes is FixedNotes) {
    issues.error(
      f.lineOf('accidentals'),
      '`accidentals` só vale com sorteio (`notes: {random: …}`); numa '
      'lista fixa escreva a nota com # ou b, como F#4.',
    );
    return null;
  }
  return PlayNotesSpec(
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    clef: _enumOf(Clef.values, f.get<String>('clef')) ?? Clef.treble,
    key: f.get<String>('key'),
    notes: notes,
    accidentals: accidentals,
  );
}

ExerciseSpec? _nameNoteSpec(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final choices =
      f.get<List<Object>>('choices')?.cast<String>() ??
      const ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
  final notes = _notes(
    f,
    issues,
    _NotesRule(defaultCount: 12, naturalsOnly: true, letters: choices),
  );
  if (notes == null) return null;
  return NameNoteSpec(
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    clef: _enumOf(Clef.values, f.get<String>('clef')) ?? Clef.treble,
    key: f.get<String>('key'),
    notes: notes,
    choices: choices,
  );
}

ExerciseSpec? _countBeatsSpec(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final time = f.get<String>('time') ?? '4/4';
  final figures = f.get<List<Object>>('figures')!.cast<Figure>();
  if (!_figuresFit(figures, time, f, issues)) return null;
  return CountBeatsSpec(
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    time: time,
    figures: figures,
    count: f.get<int>('count') ?? 8,
  );
}

/// `ornaments` e `trill-start` (EX23): o modo `hold` mede a duração escrita da
/// nota, que o enfeite reparte.
bool _ornamentRules(Fields f, PlayMode mode, FileIssues issues) {
  if (f.has('trill-start') && !f.has('ornaments')) {
    issues.error(
      f.lineOf('trill-start'),
      '`trill-start` só vale com `ornaments`.',
    );
    return false;
  }
  if (f.has('ornaments') && mode == PlayMode.hold) {
    issues.error(
      f.lineOf('ornaments'),
      '`ornaments` não vale com `mode: hold`: o enfeite reparte a nota que o '
      'aluno teria de segurar.',
    );
    return false;
  }
  return true;
}

ExerciseSpec? _playScoreSpec(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final mode = _enumOf(PlayMode.values, f.get<String>('mode')) ?? PlayMode.wait;
  final source = _scoreSource(f, issues);
  if (source == null) return null;
  final keys = _keyChoice(f);
  final cycle = _enumOf(KeyCycle.values, f.get<String>('cycle'));
  if (!_keyRules(f, issues)) return null;
  if (!_playScoreT18Rules(f, source, issues)) return null;
  final curtain = f.get<bool>('curtain') ?? false;
  if (curtain && mode != PlayMode.realtime) {
    issues.error(
      f.lineOf('curtain'),
      '`curtain: true` só vale com `mode: realtime` (no modo espera a '
      'partitura não anda sozinha).',
    );
    return null;
  }
  if (!_ornamentRules(f, mode, issues)) return null;
  if (f.has('sustain') && mode != PlayMode.wait) {
    issues.error(
      f.lineOf('sustain'),
      '`sustain` só vale no modo espera (`mode: wait`).',
    );
    return null;
  }
  if (!_playScoreSwingRules(f, mode, source, issues)) return null;
  return PlayScoreSpec(
    click: f.get<ClickPlan>('click'),
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    source: source,
    hand: _enumOf(HandChoice.values, f.get<String>('hand')) ?? HandChoice.both,
    mode: mode,
    bpm: f.get<int>('bpm'),
    measures: f.get<MeasureRange>('measures'),
    keys: keys,
    cycle: cycle,
    keyStart:
        _enumOf(KeyStart.values, f.get<String>('key-start')) ??
        KeyStart.written,
    practice: _enumOf(PracticeChoice.values, f.get<String>('practice')),
    curtain: curtain,
    transpose: f.get<int>('transpose') ?? 0,
    student: [
      for (final item in f.get<List<Object>>('student') ?? const <Object>[])
        [
          for (final id in '$item'.split(RegExp(r'\s+')))
            if (id.isNotEmpty) id,
        ],
    ],
    ornaments: _enumOf(OrnamentChoice.values, f.get<String>('ornaments')),
    trillStart:
        _enumOf(TrillStart.values, f.get<String>('trill-start')) ??
        TrillStart.upper,
    sustain: _enumOf(SustainSpan.values, f.get<String>('sustain')),
    swing: _swingOf(f),
    swingAuto: _swingAutoOf(f),
  );
}

/// O `M:` de um ABC com a unidade de colcheia ou menor (6/8, 12/8, 3/8…), no
/// cabeçalho ou no meio (`[M:6/8]`).
final _abcCompoundMeter = RegExp(
  r'(?:^\s*|\[)M:\s*\d+\s*/\s*(?:8|16|32)\b',
  multiLine: true,
);

/// `swing` do `play-score` (JZ04): no modo espera não tem efeito (aviso), e o
/// compasso composto se recusa. O compasso de um `file` só o Verovio sabe: quem
/// o confere é o app, ao abrir a rodada, e o `--render`.
bool _playScoreSwingRules(
  Fields f,
  PlayMode mode,
  ScoreSource source,
  FileIssues issues,
) {
  if (!f.has('swing')) return true;
  if (mode == PlayMode.wait) {
    issues.warning(
      f.lineOf('swing'),
      '`swing` não tem efeito no modo espera: use `mode: realtime`, ou tire '
      '`swing`.',
    );
    return true;
  }
  if (f.values['swing'] != 50 &&
      source is AbcSource &&
      _abcCompoundMeter.hasMatch(source.abc)) {
    issues.error(
      f.lineOf('swing'),
      '`swing` não vale em compasso composto (6/8, 12/8…): tire `swing`, ou '
      'escreva a peça em 4/4.',
    );
    return false;
  }
  return true;
}

ExerciseSpec? _choiceSpec(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final options = f.get<List<Object>>('options')!.cast<String>();
  final answer = f.get<String>('answer')!;
  var ok = true;
  if (options.toSet().length != options.length) {
    issues.error(f.lineOf('options'), '`options` repete uma opção.');
    ok = false;
  }
  final index = options.indexOf(answer);
  if (index < 0) {
    issues.error(
      f.lineOf('answer'),
      '`answer` (`$answer`) precisa ser igual a uma das `options`: '
      '${options.map((o) => '`$o`').join(', ')}.',
    );
    ok = false;
  }
  if (f.has('image') && f.has('abc')) {
    issues.error(f.lineOf('abc'), 'use só um: `image` ou `abc`.');
    ok = false;
  }
  if (!ok) return null;
  return ChoiceSpec(
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    question: f.get<String>('question')!,
    options: options,
    answer: index,
    image: f.get<String>('image'),
    abc: f.get<String>('abc'),
  );
}

ExerciseSpec? _listenNoteSpec(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final input =
      _enumOf(AnswerInput.values, f.get<String>('input')) ??
      AnswerInput.keyboard;
  final buttons = input == AnswerInput.buttons;
  var ok = true;
  for (final k in buttons ? ['octave', 'key'] : ['choices']) {
    if (f.has(k)) {
      issues.error(
        f.lineOf(k),
        '`$k` só vale com `input: ${buttons ? 'keyboard' : 'buttons'}`.',
      );
      ok = false;
    }
  }
  if (!ok) return null;
  final choices =
      f.get<List<Object>>('choices')?.cast<String>() ??
      const ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
  final notes = buttons
      ? _notes(
          f,
          issues,
          _NotesRule(defaultCount: 10, naturalsOnly: true, letters: choices),
        )
      : _notes(f, issues, _NotesRule(defaultCount: 10));
  if (notes == null) return null;
  return ListenNoteSpec(
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    notes: notes,
    reference: f.get<Pitch>('reference'),
    input: input,
    octave:
        _enumOf(OctaveRule.values, f.get<String>('octave')) ?? OctaveRule.any,
    choices: choices,
    key: f.get<String>('key'),
  );
}

ExerciseSpec? _listenIntervalSpec(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final notes = _notes(f, issues, _NotesRule(defaultCount: 10));
  if (notes == null) return null;
  final intervals = <IntervalName>[];
  for (final text in f.get<List<Object>>('intervals')!.cast<String>()) {
    final interval = IntervalName.values
        .where((i) => i.wire == text)
        .firstOrNull;
    if (interval == null) {
      issues.error(
        f.lineOf('intervals'),
        '`$text` não é um intervalo; use: '
        '${IntervalName.values.map((i) => i.wire).join(', ')}.',
      );
      return null;
    }
    if (intervals.contains(interval)) {
      issues.error(f.lineOf('intervals'), '`intervals` repete um intervalo.');
      return null;
    }
    intervals.add(interval);
  }
  return ListenIntervalSpec(
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    notes: notes,
    intervals: intervals,
    direction:
        _enumOf(IntervalDirection.values, f.get<String>('direction')) ??
        IntervalDirection.up,
    play:
        _enumOf(IntervalPlay.values, f.get<String>('play')) ??
        IntervalPlay.melodic,
  );
}

ExerciseSpec? _listenScoreSpec(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final step = f.get<String>('step')!;
  final match = _stepPattern.firstMatch(step);
  if (match == null) {
    issues.error(
      f.lineOf('step'),
      '`$step` não é um passo do treino de leitura: use de `1a` a `100d`.',
    );
    return null;
  }
  final answer =
      _enumOf(ScoreAnswer.values, f.get<String>('answer')) ??
      ScoreAnswer.measure;
  if (answer == ScoreAnswer.dictation && f.has('change')) {
    issues.error(
      f.lineOf('change'),
      '`change` não vale com `answer: dictation`: a frase soa como está escrita.',
    );
    return null;
  }
  final change =
      _enumOf(ScoreChange.values, f.get<String>('change')) ?? ScoreChange.pitch;
  if (change == ScoreChange.accidental && int.parse(match.group(1)!) < 11) {
    issues.error(
      f.lineOf('change'),
      '`change: accidental` pede um passo com armadura, do `11a` em diante.',
    );
    return null;
  }
  return ListenScoreSpec(
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    step: step,
    change: change,
    answer: answer,
    count: f.get<int>('count') ?? 5,
    bpm: f.get<int>('bpm'),
  );
}

/// `play-chord` (EX02): as cifras, a inversão, o molde, a mão e a faixa. Os
/// erros de cifra, de grau, de inversão e de molde saem já na leitura, com a
/// linha da chave ou do item.
/// `play-pattern` (EX06): o padrão, o tom (`key:`, ou `keys:` e `cycle:` como
/// no `play-score`), a mão e as variações. Chave que só vale com outro padrão é
/// erro; `fingering: true` num padrão sem dedilhado só avisa.
PlayPatternSpec? _playPattern(Fields f, _Head head, FileIssues issues) {
  final pattern = _enumOf(PatternKind.values, f.get<String>('pattern'))!;
  var ok = _patternRules(f, pattern, issues);
  final motif = _motifOf(f, issues);
  if (!motif.ok) ok = false;
  if (!_chordRange(f, issues)) ok = false;
  if (!_scaleRules(f, pattern, issues)) ok = false;
  // Os tempos só se conferem com o resto certo (escala, mão, padrão).
  if (ok && !_beatsRule(f, issues)) ok = false;
  if (!ok) return null;

  _warnFingering(f, issues, pattern);
  return _playPatternSpec(f, head, pattern, motif.motif);
}

/// O `play-pattern` já lido e sem erro: o padrão, a escala e os tons, a mão,
/// as variações e o andamento (os valores vêm de [f]; as regras já passaram).
PlayPatternSpec _playPatternSpec(
  Fields f,
  _Head head,
  PatternKind pattern,
  List<int> motif,
) {
  return PlayPatternSpec(
    click: f.get<ClickPlan>('click'),
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    pattern: pattern,
    scale: _patternScaleOf(f, pattern),
    startOnChordTone: _isWire(f, 'start', 'chord-tone'),
    chordOnBeats: f.get<bool>('chord-on-beats') ?? false,
    drop2: _isWire(f, 'voicing', 'sixth-dim-drop-2'),
    chord: f.get<String>('chord') ?? 'M',
    chords: _choice(f, 'chords', PatternChords.values, PatternChords.triads),
    style: _choice(f, 'style', PatternStyle.values, PatternStyle.block),
    figure: _choice(
      f,
      'figure',
      PatternFigure.values,
      PatternFigure.figure1353,
    ),
    order: _choice(f, 'order', PatternOrder.values, PatternOrder.order123),
    source: _choice(f, 'source', PatternSource.values, PatternSource.scale),
    motif: motif,
    key: f.get<String>('key') ?? 'C',
    keys: _keyChoice(f),
    cycle: _enumOf(KeyCycle.values, f.get<String>('cycle')),
    keyStart: _choice(f, 'key-start', KeyStart.values, KeyStart.written),
    octaves: f.get<int>('octaves') ?? 1,
    direction: _choice(
      f,
      'direction',
      PatternDirection.values,
      PatternDirection.upDown,
    ),
    hand: _patternHandOf(f),
    handSequence: _isWire(f, 'hand', 'sequence'),
    fingering: f.get<bool>('fingering') ?? true,
    articulation: _choice(
      f,
      'articulation',
      PatternArticulation.values,
      PatternArticulation.legato,
    ),
    grouping: _choice(
      f,
      'grouping',
      PatternGrouping.values,
      PatternGrouping.two,
    ),
    mode: _choice(f, 'mode', PlayMode.values, PlayMode.wait),
    bpm: f.get<int>('bpm'),
  );
}

/// Se a chave [key] foi escrita como [wire].
bool _isWire(Fields f, String key, String wire) => f.get<String>(key) == wire;

/// A mão do molde. `sequence` (EX22) não é um PatternHand: a mão do molde é as
/// duas, e a rodada troca a mão em cada passo.
PatternHand _patternHandOf(Fields f) => f.get<String>('hand') == 'sequence'
    ? PatternHand.both
    : _choice(f, 'hand', PatternHand.values, PatternHand.right);

/// O valor escrito em [key] (uma palavra de [values]), ou [fallback] se a
/// chave não existe ou não casa.
T _choice<T extends WireEnum>(
  Fields f,
  String key,
  List<T> values,
  T fallback,
) => _enumOf(values, f.get<String>(key)) ?? fallback;

/// As regras de tom e de chaves de um `play-pattern`: a chave `key` com
/// `keys`, as que só valem com alguns padrões e o `motif` do `sequence`.
bool _patternRules(Fields f, PatternKind pattern, FileIssues issues) {
  var ok = _keyRules(f, issues);
  // `key:` é o tom de um padrão só, e o ponto de partida do `cycle:` (EX05);
  // com `keys:`, a lista já traz os tons.
  if (f.has('key') && f.has('keys')) {
    issues.error(
      f.lineOf('key'),
      '`key` não vale com `keys`: a lista já traz os tons.',
    );
    ok = false;
  }
  for (final MapEntry(key: key, value: kinds) in _onlyWithPattern.entries) {
    if (f.has(key) && !kinds.contains(pattern)) {
      issues.error(
        f.lineOf(key),
        '`$key` só vale com `pattern: ${kinds.map((k) => k.wire).join(' ou ')}`.',
      );
      ok = false;
    }
  }
  if (pattern == PatternKind.sequence && !f.has('motif')) {
    issues.error(
      f.blockLine,
      '`pattern: sequence` pede `motif`, com os graus do motivo (como [1, 2, 3, 1]).',
    );
    ok = false;
  }
  return ok;
}

/// O `motif` (os graus) do `play-pattern`: `motif` (de 1 a 7). Erro se algum
/// grau está fora disso; [ok] diz se todos presta.
({List<int> motif, bool ok}) _motifOf(Fields f, FileIssues issues) {
  var ok = true;

  final motif = <int>[];
  final wires =
      f.get<List<Object>>('motif')?.cast<String>() ?? const <String>[];
  for (final wire in wires) {
    final degree = int.tryParse(wire);
    if (degree == null || degree < 1 || degree > 7) {
      issues.error(
        f.lineOf('motif'),
        '`motif` tem graus de 1 a 7; recebi `$wire`.',
      );
      ok = false;
    } else {
      motif.add(degree);
    }
  }
  return (motif: motif, ok: ok);
}

/// `chord: 3-5-7-9` (o jazz) é de uma oitava só: a descida é 7 5 3 1. `false`
/// (com o erro) se passa disso.
bool _chordRange(Fields f, FileIssues issues) {
  var ok = true;
  // O arpejo de 3-5-7-9 (o jazz) é de uma oitava só: a descida é 7 5 3 1.
  if (f.get<String>('chord') == '3-5-7-9' && (f.get<int>('octaves') ?? 1) > 1) {
    issues.error(
      f.lineOf('octaves'),
      '`chord: 3-5-7-9` vai só até uma oitava (a descida é 7 5 3 1).',
    );
    ok = false;
  }
  return ok;
}

/// O aviso do dedilhado que o padrão não traz (ver `fingering:`).
void _warnFingering(Fields f, FileIssues issues, PatternKind pattern) {
  final scale = _scaleOf(f.get<String>('scale'));
  final keys = _keyChoice(f);
  final cycle = _enumOf(KeyCycle.values, f.get<String>('cycle'));
  final key = f.get<String>('key') ?? 'C';
  final octaves = f.get<int>('octaves') ?? 1;
  if (f.has('fingering') && (f.get<bool>('fingering') ?? true)) {
    final gap = f.get<String>('hand') == 'contrary'
        ? 'sem dedilhado na mão contrária: o livro não traz. '
              'Use `fingering: false` para calar o aviso.'
        : f.get<String>('start') == 'chord-tone'
        ? 'sem dedilhado fora da tônica: o livro não traz. '
              'Use `fingering: false` para calar o aviso.'
        : _fingeringGap(pattern, (
            scale: scale,
            chord: f.get<String>('chord') ?? 'M',
            key: key,
            keys: keys,
            cycle: cycle,
            octaves: octaves,
          ));
    if (gap != null) issues.warning(f.lineOf('fingering'), gap);
  }
}

/// As chaves de `play-pattern` que só valem com alguns padrões (o erro diz
/// quais).
const _onlyWithPattern = <String, Set<PatternKind>>{
  'figure': {PatternKind.brokenChord},
  'chord': {PatternKind.arpeggio, PatternKind.brokenChord},
  'chords': {PatternKind.diatonicChords},
  'style': {PatternKind.diatonicChords},
  'order': {PatternKind.threeNote},
  'source': {PatternKind.threeNote},
  'motif': {PatternKind.sequence},
  'start': {PatternKind.scale},
  'chord-on-beats': {PatternKind.scale},
  'voicing': {PatternKind.sixthDiminished},
};

/// Os padrões em blocos do JZ11: mínimas, sem `grouping` nem mão contrária.
const _blockPatterns = {PatternKind.quartalClimb, PatternKind.sixthDiminished};

/// As escalas do `sixth-diminished`.
const _sixthScales = {
  ScaleKind.majorSixthDiminished,
  ScaleKind.minorSixthDiminished,
};

/// As escalas do padrão: a de [_sixthScales] sem `scale:` é a maior.
ScaleKind _patternScaleOf(Fields f, PatternKind pattern) {
  final wire = f.get<String>('scale');
  if (wire == null && pattern == PatternKind.sixthDiminished) {
    return ScaleKind.majorSixthDiminished;
  }
  return _scaleOf(wire);
}

/// As regras de `scale:` por padrão e as das chaves do JZ11.
bool _scaleRules(Fields f, PatternKind pattern, FileIssues issues) {
  var ok = true;
  void error(String key, String message) {
    issues.error(f.lineOf(key), message);
    ok = false;
  }

  final wire = f.get<String>('scale');
  if (wire != null) {
    final scale = _scaleOf(wire);
    if (pattern == PatternKind.sixthDiminished) {
      if (!_sixthScales.contains(scale)) {
        error(
          'scale',
          '`pattern: sixth-diminished` pede `scale: '
              '${_sixthScales.map((s) => s.wire).join(' ou ')}`.',
        );
      }
    } else if (pattern == PatternKind.quartalClimb) {
      if (scale.steps.length != 7) {
        error(
          'scale',
          '`pattern: quartal-climb` pede um modo de sete notas (como '
              '`dorian`); `$wire` tem ${scale.steps.length}.',
        );
      }
    } else if (_jazzScales.contains(scale) &&
        !_patternsWithScale.contains(pattern)) {
      error(
        'scale',
        '`scale: $wire` só vale com `pattern: '
            '${_patternsWithScale.map((k) => k.wire).join(' ou ')}`.',
      );
    }
  }
  if (_blockPatterns.contains(pattern) && f.has('grouping')) {
    error(
      'grouping',
      '`grouping` não vale com `pattern: ${pattern.wire}`: os blocos são em '
          'mínimas.',
    );
  }
  if (!_contraryRule(f, pattern, issues)) ok = false;
  return ok;
}

/// `hand: contrary` não vale com os blocos nem com as chaves do JZ11.
bool _contraryRule(Fields f, PatternKind pattern, FileIssues issues) {
  if (f.get<String>('hand') != 'contrary') return true;
  final why = _blockPatterns.contains(pattern)
      ? '`pattern: ${pattern.wire}`'
      : f.get<String>('start') == 'chord-tone'
      ? '`start: chord-tone`'
      : (f.get<bool>('chord-on-beats') ?? false)
      ? '`chord-on-beats`'
      : null;
  if (why == null) return true;
  issues.error(f.lineOf('hand'), '`hand: contrary` não vale com $why.');
  return false;
}

/// `chord-on-beats` (JZ11): a nota de cada tempo tem de ser do acorde da
/// escala, em cada começo que a rodada pode sortear. Senão, o erro explica.
bool _beatsRule(Fields f, FileIssues issues) {
  if (!(f.get<bool>('chord-on-beats') ?? false)) return true;
  final scale = _scaleOf(f.get<String>('scale'));
  final starts = f.get<String>('start') == 'chord-tone'
      ? scale.chordSteps
      : const [0];
  final grouping = _choice(
    f,
    'grouping',
    PatternGrouping.values,
    PatternGrouping.two,
  );
  final direction = _choice(
    f,
    'direction',
    PatternDirection.values,
    PatternDirection.upDown,
  );
  final run = (
    octaves: f.get<int>('octaves') ?? 1,
    direction: direction,
    grouping: grouping,
  );
  for (final start in starts) {
    final off = _offChordBeat(scale, start, run);
    if (off == null) continue;
    issues.error(
      f.lineOf('chord-on-beats'),
      '`chord-on-beats` não fecha com `scale: ${scale.wire}`, `direction: '
      '${direction.wire}` e `grouping: ${grouping.wire}`: começando na '
      '${start + 1}ª nota da escala, a ${off.degree + 1}ª cai num tempo (o '
      '${off.beat}º) e não é do acorde. Fecha, por exemplo, com as escalas '
      'bebop-dominant, bebop-major e de sexta diminuta em `grouping: 2`.',
    );
    return false;
  }
  return true;
}

/// O percurso de um `scale`, como o `play-pattern` o escreve.
typedef _ScaleRun = ({
  int octaves,
  PatternDirection direction,
  PatternGrouping grouping,
});

/// A primeira nota do percurso que cai num tempo sem ser do acorde de [scale]:
/// a posição dela na escala (de 0) e o tempo (de 1). `null` se todas são. O
/// percurso e as figuras são os do gerador (`pattern_score.dart`), que o teste
/// do app confere contra este.
({int degree, int beat})? _offChordBeat(
  ScaleKind scale,
  int start,
  _ScaleRun how,
) {
  final (:octaves, :direction, :grouping) = how;
  final notes = scale.steps.length * octaves + 1;
  final up = [for (var i = 0; i < notes; i++) start + i];
  final down = up.reversed.toList();
  final run = switch (direction) {
    PatternDirection.up => up,
    PatternDirection.down => down,
    PatternDirection.upDown => [...up, ...down.skip(1)],
  };
  // Em doze avos de semínima (`kPatternDivisions` do app).
  var at = 0;
  for (var i = 0; i < run.length; i++) {
    final degree = run[i] % scale.steps.length;
    if (at % 12 == 0 && !scale.chordSteps.contains(degree)) {
      return (degree: degree, beat: at ~/ 12 + 1);
    }
    at += switch (grouping) {
      PatternGrouping.four => 3,
      PatternGrouping.three => 4,
      PatternGrouping.two => 6,
      PatternGrouping.dotted => i.isEven ? 9 : 3,
      PatternGrouping.swing => i.isEven ? 8 : 4,
    };
  }
  return null;
}

/// Os padrões que leem o `scale:`.
const _patternsWithScale = {
  PatternKind.scale,
  PatternKind.threeNote,
  PatternKind.sequence,
};

/// As escalas do JZ10: só valem nos [_patternsWithScale]. As antigas seguem
/// aceitas (sem efeito) nos outros padrões, para nenhum curso que abria passar
/// a ser recusado.
const _jazzScales = {
  ScaleKind.majorBlues,
  ScaleKind.bebopMajor,
  ScaleKind.bebopDorian,
  ScaleKind.locrianNatural2,
  ScaleKind.majorSixthDiminished,
  ScaleKind.minorSixthDiminished,
};

/// A escala de `scale:` (o padrão é a maior).
ScaleKind _scaleOf(String? wire) => ScaleKind.values.firstWhere(
  (scale) => scale.wire == wire,
  orElse: () => ScaleKind.major,
);

/// O tom de um dedilhado: a escala, a fundamental do acorde, o tom, a
/// escolha de tons (`keys:`), o ciclo e as oitavas.
typedef _FingerKey = ({
  ScaleKind scale,
  String chord,
  String key,
  KeyChoice? keys,
  KeyCycle? cycle,
  int octaves,
});

/// O aviso de `fingering: true` num padrão sem dedilhado, ou `null` quando o
/// livro traz. Com vários tons (`keys:`, `cycle:`), basta um tom fora da tabela
/// para avisar.
String? _fingeringGap(PatternKind pattern, _FingerKey key) {
  final scale = key.scale;
  final chord = key.chord;
  final keyName = key.key;
  final keys = key.keys;
  final cycle = key.cycle;
  final octaves = key.octaves;
  const none =
      'sem dedilhado para este padrão: o livro não traz. '
      'Use `fingering: false` para calar o aviso.';
  switch (pattern) {
    case PatternKind.fiveFinger:
      return null;
    case PatternKind.arpeggio when chord != 'M' && chord != 'm':
      // Só a tríade maior e a menor têm dedilhado (Pike, arpejos de duas oitavas).
      return none;
    case PatternKind.scale || PatternKind.arpeggio:
      if (cycle != null || keys != null) {
        final names = switch (keys) {
          FixedKeys(keys: final list) => list,
          _ => const <String>[],
        };
        final covered =
            names.isNotEmpty &&
            names.every((name) => _hasTable(pattern, scale, name, octaves));
        return covered ? null : none;
      }
      return _hasTable(pattern, scale, keyName, octaves) ? null : none;
    default:
      return none;
  }
}

/// Se a tônica [name] (`C`, `Bb`, `Am`) tem dedilhado para o padrão, na mão
/// direita.
bool _hasTable(PatternKind pattern, ScaleKind scale, String name, int octaves) {
  final key = KeySpec.parse(name);
  if (key == null) return false;
  if (pattern == PatternKind.arpeggio) {
    return arpeggioFingering(key, right: true, octaves: octaves) != null;
  }
  return scaleFingering(scale, key, right: true, octaves: octaves) != null;
}

PlayChordSpec? _playChord(Fields f, _Head head, FileIssues issues) {
  final chords = _chords(f, issues);
  if (chords == null) return null;
  final samples = chords.samples;
  final inversions = _chordInversions(f);
  var ok = _checkThirdInversion(f, issues, inversions, samples);
  if (!_checkVoicing(f, issues, samples)) ok = false;
  final mold = _moldOf(f);
  if (!_checkVoiceOrder(f, issues, 'voicing', mold.name)) ok = false;
  final range = _chordRangeOf(f, issues);
  if (!range.ok) ok = false;
  if (ok && !_checkVoicingRegion(f, issues, chords.spec, range.range)) {
    ok = false;
  }
  if (!_checkBeatsAndBpm(f, issues)) ok = false;
  if (!ok) return null;
  final bpm = f.get<int>('bpm');
  return PlayChordSpec(
    click: f.get<ClickPlan>('click'),
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    chords: chords.spec,
    inversions: inversions,
    voicing: mold.name,
    voicingDegrees: mold.degrees,
    voiceOrder: f.get<bool>('voice-order') ?? true,
    hand: _chordHand(f),
    split: f.get<Pitch>('split') ?? Pitch.parse('C4'),
    range: range.range,
    bpm: bpm,
    beats: f.get<int>('beats') ?? 4,
    strict: f.get<bool>('strict') ?? true,
    omit5: f.get<bool>('omit5') ?? true,
    prompt:
        _enumOf(ChordPrompt.values, f.get<String>('show')) ??
        ChordPrompt.symbol,
    voiceLeading: f.get<int>('voice-leading'),
  );
}

/// As inversões que o exercício sorteia (`inversion:`, uma ou uma lista).
List<ChordInversionChoice> _chordInversions(Fields f) {
  final rawInversion = f.values['inversion'];
  return rawInversion is List
      ? [
          for (final wire in rawInversion.cast<String>())
            _enumOf(ChordInversionChoice.values, wire)!,
        ]
      : [
          _enumOf(
            ChordInversionChoice.values,
            (rawInversion as String?) ?? 'any',
          )!,
        ];
}

/// A mão do acorde (`hand:`); sem ela, qualquer uma.
ChordHand _chordHand(Fields f) =>
    _enumOf(ChordHand.values, f.get<String>('hand')) ?? ChordHand.any;

/// A 3ª inversão pede uma cifra de sétima. `false` (com o erro) se alguma
/// cifra é tríade.
bool _checkThirdInversion(
  Fields f,
  FileIssues issues,
  List<ChordInversionChoice> inversions,
  List<ChordSymbol> samples,
) {
  if (inversions.contains(ChordInversionChoice.third) &&
      samples.any((sample) => sample.seventh == null)) {
    issues.error(
      f.lineOf('inversion'),
      'tríade não tem 3ª inversão: `third` pede uma cifra de sétima.',
    );
    return false;
  }
  return true;
}

/// O `voicing:` lido: o nome do molde, ou os graus escritos (e então o nome é o
/// texto deles, para a tela).
({String? name, List<String>? degrees}) _moldOf(Fields f) {
  final raw = f.values['voicing'];
  return raw is List<String>
      ? (name: raw.join(' '), degrees: raw)
      : (name: raw as String?, degrees: null);
}

/// O molde (`voicing:`): não pode vir com `inversion:`, tem que caber em todas
/// as cifras e, com `hand: left`, avisa o que não cabe na esquerda. `false`
/// (com o erro) se algo não presta.
bool _checkVoicing(Fields f, FileIssues issues, List<ChordSymbol> samples) {
  final (name: voicing, :degrees) = _moldOf(f);
  if (voicing == null) return true;
  var ok = true;
  final inversions = _chordInversions(f);
  if (inversions.any((i) => i != ChordInversionChoice.any)) {
    issues.error(
      f.lineOf('voicing'),
      'o molde já decide a ordem das notas; tire `inversion`.',
    );
    ok = false;
  }
  // Uma lista de graus se monta em qualquer cifra.
  if (degrees == null) {
    final unfit = _unfitChord(kVoicingShapes[voicing]!, samples);
    if (unfit != null) {
      issues.error(
        f.lineOf('voicing'),
        '`$voicing` não cabe em `${unfit.label(ChordNotation.american)}`.',
      );
      ok = false;
    }
  }
  if (_chordHand(f) == ChordHand.left &&
      const {
        'so-what',
        'upper-triad',
        'block',
        'so-what-9',
        'two-hand-a',
        'two-hand-b',
        'five-voice',
      }.contains(voicing)) {
    issues.warning(
      f.lineOf('hand'),
      '`$voicing` pede as duas mãos; com `hand: left` o acorde inteiro '
      'fica na esquerda.',
    );
  }
  return ok;
}

/// A primeira das [chords] em que o molde [shape] não se monta, ou `null`.
ChordSymbol? _unfitChord(VoicingShape shape, Iterable<ChordSymbol> chords) {
  for (final chord in chords) {
    try {
      buildVoicing(
        chord,
        shape: shape,
        bounds: VoicingBounds(lowest: 0, highest: 127),
      );
    } on ArgumentError {
      return chord;
    }
  }
  return null;
}

/// `voice-order:` só vale com um molde ([molde], o da chave [key]): sem ele é
/// erro; num molde que é conjunto de notas, um aviso, porque não muda nada.
bool _checkVoiceOrder(Fields f, FileIssues issues, String key, String? molde) {
  if (!f.has('voice-order')) return true;
  if (molde == null) {
    issues.error(
      f.lineOf('voice-order'),
      '`voice-order` só vale com um molde: escreva o molde em `$key`, ou '
      'tire a chave.',
    );
    return false;
  }
  // Os graus escritos têm sempre ordem.
  if (f.values[key] is! List &&
      !kOrderedShapes.contains(kVoicingShapes[molde])) {
    issues.warning(
      f.lineOf('voice-order'),
      '`$molde` não tem ordem de vozes (só ${_orderedNames()}); '
      '`voice-order` não muda nada.',
    );
  }
  return true;
}

String _orderedNames() => [
  for (final entry in kVoicingShapes.entries)
    if (kOrderedShapes.contains(entry.value)) '`${entry.key}`',
].join(', ');

/// O molde tem de caber, em **toda** cifra que o exercício pode pedir, na faixa
/// em que o acorde soa ([chordRegion]): sem isso não há resposta que passe. Com
/// a ordem das vozes, o molde não roda para caber. `false`, com o erro dado.
bool _checkVoicingRegion(
  Fields f,
  FileIssues issues,
  ChordsSpec chords,
  NoteRange? range,
) {
  final (name: voicing, :degrees) = _moldOf(f);
  if (voicing == null) return true;
  final shape = degrees == null ? kVoicingShapes[voicing]! : null;
  final isOrdered = shape == null || kOrderedShapes.contains(shape);
  final hand = _chordHand(f);
  final split = f.get<Pitch>('split') ?? Pitch.parse('C4');
  final region = chordRegion(range, hand, split);
  final ordered = f.get<bool>('voice-order') ?? true;
  bool fits(ChordSymbol chord, {required bool ordered}) {
    final bounds = VoicingBounds(
      lowest: region.low,
      highest: region.high,
      ordered: ordered,
    );
    try {
      shape == null
          ? buildDegreeVoicing(chord, degrees!, bounds: bounds)
          : buildVoicing(
              chord,
              shape: shape,
              inversion: Inversion.any,
              bounds: bounds,
            );
      return true;
    } on ArgumentError {
      return false;
    }
  }

  final drawable = _drawableChords(chords);
  final out = drawable.where((c) => !fits(c, ordered: ordered)).toList();
  if (out.isEmpty) return true;
  final advice = [
    'alargue a faixa (`range`)',
    if (hand != ChordHand.any) 'mude o `split`',
    if (ordered && isOrdered && out.every((c) => fits(c, ordered: false)))
      'use `voice-order: false`',
  ];
  final where = region.low > region.high
      ? 'a faixa fica toda do outro lado do `split`'
      : 'entre ${_midiName(region.low)} e ${_midiName(region.high)}'
            '${hand == ChordHand.any ? '' : ' (com `hand: ${hand.wire}`)'}';
  issues.error(
    f.lineOf(f.has('range') ? 'range' : 'voicing'),
    '`$voicing` de `${out.first.label(ChordNotation.american)}` não cabe: '
    '$where. ${_capitalized(_orList(advice))}.',
  );
  return false;
}

/// Todas as cifras que o `play-chord` pode pedir: as escritas, ou as do sorteio
/// (cada fundamental ou tom que ele pode tirar, como no app).
List<ChordSymbol> _drawableChords(ChordsSpec spec) {
  switch (spec) {
    case FixedChords(:final symbols):
      return [for (final text in symbols) ChordSymbol.parse(text)!];
    case RandomChords():
      final roots = spec.sequence != 'random'
          ? _sequencedRoots(spec.sequence, spec.key, spec.count)
          : spec.roots != null
          ? [for (final r in spec.roots!) ChordSymbol.parse(r)!.root]
          : spec.whiteOnly
          ? const [0, 2, 4, 5, 7, 9, 11]
          : [for (var pc = 0; pc < 12; pc++) pc];
      return [
        for (final root in roots)
          for (final quality in spec.qualities)
            ChordSymbol.parse(
              '${_flatRootNames[root]}${kChordQualities[quality]}',
            )!,
      ];
    case DegreeChords():
      final start = KeySpec.parse(spec.key);
      return [
        for (final tonic in _sequencedRoots(
          spec.sequence,
          spec.key,
          spec.count,
        ))
          for (final text in spec.degrees)
            ChordDegree.parse(text)!.inKey(
              KeySpec(
                tonic: tonic,
                minor: start?.minor ?? false,
                spelling: _flatRootNames[tonic],
              ),
            ),
      ];
  }
}

/// As fundamentais (ou os tons) de uma `sequence` a partir de [key]; com a
/// aleatória, as doze.
List<int> _sequencedRoots(String wire, String key, int count) {
  final sequence = switch (wire) {
    'cycle-5' => RootSequence.cycle5,
    'cycle-4' => RootSequence.cycle4,
    'chromatic' => RootSequence.chromatic,
    'whole-tone' => RootSequence.wholeTone,
    'diatonic' => RootSequence.diatonic,
    _ => null,
  };
  final start = KeySpec.parse(key);
  if (sequence == null || start == null) {
    return [for (var pc = 0; pc < 12; pc++) pc];
  }
  return rootSequence(
    sequence,
    from: start.tonic,
    count: count,
    extras: RootSequenceExtras(key: start),
  ).toSet().toList();
}

/// As 12 fundamentais como a cifra as escreve, com bemol.
const _flatRootNames = [
  'C',
  'Db',
  'D',
  'Eb',
  'E',
  'F',
  'F#',
  'G',
  'Ab',
  'A',
  'Bb',
  'B',
];

/// A nota de uma altura MIDI na grafia do curso (`C4`, `Bb3`).
String _midiName(int midi) => '${_flatRootNames[midi % 12]}${midi ~/ 12 - 1}';

/// "a", "a ou b", "a, b ou c".
String _orList(List<String> items) => items.length < 2
    ? items.join()
    : '${items.sublist(0, items.length - 1).join(', ')} ou ${items.last}';

String _capitalized(String text) =>
    '${text[0].toUpperCase()}${text.substring(1)}';

/// A faixa do exercício (`range:`, da mais grave para a mais aguda).
({NoteRange? range, bool ok}) _chordRangeOf(Fields f, FileIssues issues) {
  final rangeText = f.get<String>('range');
  if (rangeText == null) return (range: null, ok: true);
  final range = NoteRange.tryParse(rangeText);
  if (range == null) {
    issues.error(
      f.lineOf('range'),
      '`$rangeText` não é uma faixa de notas: escreva da mais grave para a '
      'mais aguda, como C3-C6.',
    );
    return (range: null, ok: false);
  }
  return (range: range, ok: true);
}

/// EX03: o modo com tempo. O `bpm` marca cada pergunta, então não vale junto
/// com o `time-limit` (que também marca o fim de cada pergunta). `false` (com
/// o erro) se algo não presta.
bool _checkBeatsAndBpm(Fields f, FileIssues issues) {
  var ok = true;
  final bpm = f.get<int>('bpm');
  if (bpm == null && f.has('beats')) {
    issues.error(
      f.lineOf('beats'),
      '`beats` só vale com `bpm`: o tempo de cada acorde vem do andamento.',
    );
    ok = false;
  }
  if (bpm != null && f.get<Fields>('pass')?.get<int>('time-limit') != null) {
    issues.error(
      f.lineOf('bpm'),
      '`bpm` e `time-limit` não valem juntos: o metrônomo já marca o fim de '
      'cada pergunta.',
    );
    ok = false;
  }
  return ok;
}

/// `play-chart` (EX11): a grade (texto, ou a progressão da biblioteca com
/// `chart: {progression, key, bars}`), o molde (um nome da biblioteca, ou o
/// mapa `pattern: {grid, left, right}`), o andamento e o juiz. Um molde de
/// outro compasso que a grade é erro; `swing` pede colcheias no molde.
/// O que o `play-chart` já conferiu e o spec leva.
typedef _ChartParts = ({
  String? text,
  String? progression,
  int? bars,
  String key,
  String time,
  CompingPattern pattern,
  BackingSpec? backing,
  String? score,
});

PlayChartSpec? _playChart(Fields f, _Head head, FileIssues issues) {
  final grade = _chartGrade(f, issues);
  if (grade == null) return null;
  var ok = grade.ok;
  final pattern = _patternOf(f, issues);
  if (pattern == null) ok = false;
  if (!_chartRules(f, pattern, grade.time, issues)) ok = false;
  final backing = pattern == null
      ? null
      : _backingOf(f, backingStyleFor(pattern), grade.time, issues);
  if (f.has('backing') && backing == null) ok = false;
  if (!_checkVoiceOrder(f, issues, 'voicing', _moldOf(f).name)) ok = false;
  if (grade.ok &&
      grade.score == null &&
      pattern != null &&
      !_checkChartVoicing(f, grade, pattern, issues)) {
    ok = false;
  }
  if (grade.ok && pattern != null) {
    if (!_continuousRules(f, grade, issues)) ok = false;
    if (!_formRules(f, grade, pattern, issues)) ok = false;
  }
  if (!ok || pattern == null) return null;
  return _chartSpec(f, head, (
    text: grade.text,
    progression: grade.progression,
    bars: grade.bars,
    key: grade.key,
    time: grade.time,
    pattern: pattern,
    backing: backing,
    score: grade.score,
  ));
}

/// A grade de `play-chart` e `target-notes`: o texto, ou a progressão da
/// biblioteca (com o tom dentro de `chart`), e o compasso. [ok] é falso se algo
/// não vale; `null` se não há `chart` (e nada mais se confere).
typedef _ChartGrade = ({
  bool ok,
  String time,
  String? text,
  String? progression,
  int? bars,
  String key,
  String? score,
});

/// `chart: {score}` (JZ23): as cifras vêm da partitura, lida pelo app com o
/// Verovio. O tom é o dela (não se escreve), e `progression` e `bars` não valem
/// junto. `false`, com o erro dado.
bool _scoreChartRules(Fields f, Fields map, FileIssues issues) {
  var ok = true;
  for (final key in const ['progression', 'key', 'bars']) {
    if (!map.has(key)) continue;
    issues.error(
      map.lineOf(key),
      '`$key` não vale com `chart: {score}`: a grade é a das cifras da '
      'partitura, no tom dela.',
    );
    ok = false;
  }
  if (f.has('key')) {
    issues.error(
      f.lineOf('key'),
      '`key` não vale com `chart: {score}`: o tom é o da partitura.',
    );
    ok = false;
  }
  return ok;
}

/// Um `chart:` em mapa sem `score` pede a progressão. `false` (com o erro dado)
/// quando não há grade a ler.
bool _libraryChartRules(Fields f, Fields map, FileIssues issues) {
  if (map.has('progression')) return true;
  // O arquivo que não existe, ou outro erro de forma, já saiu.
  if (map.failed) return false;
  issues.error(
    f.lineOf('chart'),
    '`chart` em mapa pede `progression` (um nome da biblioteca) ou `score` (uma '
    'partitura com cifras).',
  );
  return false;
}

_ChartGrade? _chartGrade(Fields f, FileIssues issues) {
  var ok = _keyRules(f, issues);
  final time = f.get<String>('time') ?? '4/4';
  final chart = f.values['chart'];
  final map = chart is Fields ? chart : null;
  final score = map?.get<String>('score');
  // Com a progressão, o tom vai dentro do `chart`; em texto, é o `key:`.
  if (map != null && score == null && f.has('key')) {
    issues.error(
      f.lineOf('key'),
      '`key` fica dentro de `chart` quando a grade vem da biblioteca: '
      '`chart: {progression: …, key: …}`.',
    );
    ok = false;
  }
  final key = map != null
      ? map.get<String>('key') ?? 'C'
      : f.get<String>('key') ?? 'C';
  if (chart == null) return null;
  final text = map == null ? chart as String : null;
  final progression = map?.get<String>('progression');
  if (map != null && score != null) {
    if (!_scoreChartRules(f, map, issues)) ok = false;
  } else if (map != null && !_libraryChartRules(f, map, issues)) {
    ok = false;
  } else if (!_gradeOf(
    issues: issues,
    reading: (
      text: text,
      progression: progression,
      key: key,
      time: time,
      textLine: f.lineOf('chart'),
      progressionLine: map?.lineOf('progression') ?? f.lineOf('chart'),
    ),
  )) {
    ok = false;
  }
  return (
    ok: ok,
    time: time,
    text: text,
    progression: progression,
    bars: map?.get<int>('bars'),
    key: key,
    score: score,
  );
}

/// O molde tem de se montar em toda cifra que o acompanhamento ataca com o
/// acorde ([_attackedChords]): sem isso o ataque não tem como passar. Com
/// `keys:` ou `cycle:`, o tom muda e a qualidade não, então basta o tom
/// escrito. `false`, com o erro dado.
bool _checkChartVoicing(
  Fields f,
  _ChartGrade grade,
  CompingPattern pattern,
  FileIssues issues,
) {
  final (name: voicing, :degrees) = _moldOf(f);
  if (voicing == null || degrees != null) return true;
  final chart = _chartOfGrade(grade);
  final unfit = _unfitChord(
    kVoicingShapes[voicing]!,
    _attackedChords(chart, pattern),
  );
  if (unfit == null) return true;
  issues.error(
    f.lineOf('voicing'),
    '`$voicing` não cabe em `${unfit.label(ChordNotation.american)}`, que está '
    'na grade: troque o molde ou a cifra.',
  );
  return false;
}

/// A grade lida, para as regras que olham as cifras e os compassos.
ChordChart _chartOfGrade(_ChartGrade grade) {
  final key = KeySpec.parse(grade.key)!;
  return grade.progression != null
      ? ChordChart.fromProgression(
          grade.progression!,
          key: key,
          time: grade.time,
          bars: grade.bars,
        )
      : ChordChart.parse(grade.text!, key: key, time: grade.time)!;
}

/// O que as cifras de uma grade lida de partitura (`chart: {score}`, JZ23) não
/// deixam fazer no exercício [spec], ou `null` se serve. O leitor do curso não
/// abre a partitura: quem a lê (o app e o validador, com o Verovio) pergunta
/// aqui o que, com a grade escrita, já sairia como erro da leitura.
String? scoreGradeProblem(ExerciseSpec spec, ChordChart grade) =>
    switch (spec) {
      PlayChartSpec() => _playChartGradeProblem(spec, grade),
      FollowFormSpec() => _followGradeProblem(spec, grade),
      _ => null,
    };

String? _playChartGradeProblem(PlayChartSpec spec, ChordChart grade) {
  final form = grade.expand().length;
  if (spec.continuous) {
    final tones = switch (spec.keys) {
      FixedKeys(:final keys) => keys.length,
      _ => 12,
    };
    final bars = tones * form * spec.choruses;
    if (bars > _maxContinuousBars) {
      return 'a rodada teria $bars compassos; o máximo é $_maxContinuousBars: '
          'tire tons ou voltas';
    }
  }
  final voicing = spec.voicing;
  if (voicing == null || spec.voicingDegrees != null) return null;
  final chords = _attackedChords(grade, spec.pattern).toList();
  if (spec.alternateForms) {
    if (chords.isEmpty) {
      return '`forms: alternate` não tem o que conferir: o `pattern` não toca '
          'o acorde';
    }
    for (final shape in [kFormShapes[voicing]!.$1, kFormShapes[voicing]!.$2]) {
      final unfit = _unfitChord(shape, chords);
      if (unfit != null) {
        return 'uma das formas de `$voicing` não cabe em '
            '`${unfit.label(ChordNotation.american)}`, que está na grade';
      }
    }
    return null;
  }
  final unfit = _unfitChord(kVoicingShapes[voicing]!, chords);
  return unfit == null
      ? null
      : '`$voicing` não cabe em `${unfit.label(ChordNotation.american)}`, que '
            'está na grade';
}

String? _followGradeProblem(FollowFormSpec spec, ChordChart grade) {
  final bars = grade.expand().length;
  final total = bars * spec.choruses;
  switch (spec.mode) {
    case FollowMode.enter:
      final enter = spec.enter;
      return enter == null
          ? null
          : _enterProblem(grade, enter.bars, enter.section);
    case FollowMode.jump:
      return _jumpGradeProblem(grade)?.message;
    case FollowMode.trading:
      return total > spec.tradeBars
          ? null
          : 'a forma tem $total compassos e a troca é de ${spec.tradeBars}';
    case FollowMode.breakBars:
      final range = spec.breakBars;
      if (range != null) {
        return range.to < total
            ? null
            : '`break-bars: $range` não cabe nos $total compassos';
      }
      return total == bars || bars < 3
          ? 'sem `break-bars`, a pausa pede duas voltas e 3 compassos ou mais'
          : null;
    case FollowMode.introOutro:
      if (grade.key.minor) {
        return '`mode: intro-outro` só vale em tom maior';
      }
      return spec.intros.contains(FormIntro.last8) && bars < 8
          ? '`intro: last-8` pede oito compassos, e a grade tem $bars'
          : null;
    case FollowMode.cues:
      final sections = grade.sections.length;
      for (final signal in spec.cues) {
        final missing = switch (signal) {
          FormSignal.bridge when !grade.sections.any((s) => s.label == 'B') =>
            true,
          FormSignal.next ||
          FormSignal.backToA ||
          FormSignal.bridge when sections < 2 => true,
          FormSignal.tag when grade.bars.length < 4 => true,
          _ => false,
        };
        if (missing) {
          return 'a grade da partitura não serve ao `${signal.wire}`';
        }
      }
      return null;
    case FollowMode.where:
      return null;
  }
}

/// O máximo de compassos de uma rodada contínua (JZ09).
const _maxContinuousBars = 192;

/// Quantos tons a rodada contínua emenda: os 12 do ciclo, de `all`, ou os da
/// lista.
int _toneCount(Fields f) => switch (_keyChoice(f)) {
  FixedKeys(:final keys) => keys.length,
  _ => 12,
};

/// O que só vale com `continuous` (JZ09), quando ele não está.
bool _withoutContinuous(Fields f, FileIssues issues) {
  var ok = true;
  final show = f.get<String>('show');
  if (show == 'key' || show == 'next') {
    issues.error(
      f.lineOf('show'),
      '`show: $show` pede `continuous: true` (os tons emendados).',
    );
    ok = false;
  }
  final pass = f.get<Fields>('pass');
  final keys = pass?.get<int>('keys');
  if (keys != null) {
    issues.error(
      pass!.lineOf('keys'),
      '`pass: {keys: $keys}` pede `continuous: true`: sem os tons emendados '
      'há um tom só por rodada (use `rounds`).',
    );
    ok = false;
  }
  return ok;
}

/// `continuous`, `show: key` e `next`, e o `pass.keys` (JZ09). `false`, com os
/// erros dados.
bool _continuousRules(Fields f, _ChartGrade grade, FileIssues issues) {
  final continuous = f.get<bool>('continuous') ?? false;
  final keys = f.get<Fields>('pass')?.get<int>('keys');
  var ok = true;
  if (!continuous) return _withoutContinuous(f, issues);
  if (!f.has('keys') && !f.has('cycle')) {
    issues.error(
      f.lineOf('continuous'),
      '`continuous: true` pede os tons: ponha `keys` (uma lista, ou `all`) ou '
      '`cycle`.',
    );
    return false;
  }
  if (f.get<Object>('keys') == 'random') {
    issues.error(
      f.lineOf('keys'),
      '`keys: random` sorteia um tom por rodada: com `continuous`, use `all` '
      '(os 12, em ordem sorteada).',
    );
    return false;
  }
  final tones = _toneCount(f);
  // Com `score`, o app confere quando lê a partitura ([scoreGradeProblem]).
  final form = grade.score == null ? _chartOfGrade(grade).expand().length : 0;
  final choruses = f.get<int>('choruses') ?? 1;
  final bars = tones * form * choruses;
  if (bars > _maxContinuousBars) {
    issues.error(
      f.lineOf('continuous'),
      'a rodada teria $bars compassos ($tones tons × $form × $choruses '
      '${choruses == 1 ? 'volta' : 'voltas'}); o máximo é '
      '$_maxContinuousBars: encurte a grade, tire tons ou voltas.',
    );
    ok = false;
  }
  if (keys != null && keys > tones) {
    issues.error(
      f.get<Fields>('pass')!.lineOf('keys'),
      '`keys: $keys` pede mais tons limpos do que a rodada tem ($tones).',
    );
    ok = false;
  }
  return ok;
}

/// `forms: alternate` (JZ09): pede um molde com as formas A e B, a ordem das
/// vozes cobrada, um molde de acompanhamento que toque o acorde e cifras que
/// formem as duas. `false`, com o erro dado.
bool _formRules(
  Fields f,
  _ChartGrade grade,
  CompingPattern pattern,
  FileIssues issues,
) {
  if (!f.has('forms')) return true;
  final (name: voicing, :degrees) = _moldOf(f);
  final shapes = degrees == null ? kFormShapes[voicing] : null;
  if (shapes == null) {
    issues.error(
      f.lineOf('forms'),
      '`forms: alternate` pede um `voicing` com formas A e B: '
      '${kFormShapes.keys.map((v) => '`$v`').join(', ')}.',
    );
    return false;
  }
  if (f.get<bool>('voice-order') == false) {
    issues.error(
      f.lineOf('voice-order'),
      '`forms: alternate` não vale com `voice-order: false`: sem a ordem não '
      'dá para saber a forma.',
    );
    return false;
  }
  if (grade.score != null) return true;
  final chords = _attackedChords(_chartOfGrade(grade), pattern).toList();
  if (chords.isEmpty) {
    issues.error(
      f.lineOf('forms'),
      '`forms: alternate` não tem o que conferir: o `pattern` não toca o acorde '
      '(`C`) em nenhum compasso.',
    );
    return false;
  }
  for (final shape in [shapes.$1, shapes.$2]) {
    final unfit = _unfitChord(shape, chords);
    if (unfit != null) {
      issues.error(
        f.lineOf('forms'),
        'uma das formas de `$voicing` não cabe em '
        '`${unfit.label(ChordNotation.american)}`, que está na grade: troque o '
        'molde ou a cifra.',
      );
      return false;
    }
  }
  return true;
}

/// As cifras que recebem um ataque de acorde: as que cobrem o tempo de um `C`
/// do molde (nenhuma, se o molde não tem `C`). A conta é a do `compingAttacks`
/// do app: o molde compasso a compasso, e o acorde que cobre o tempo de cada
/// símbolo. No `any`, o acorde é cobrado nos tempos 1 e 3.
Iterable<ChordSymbol> _attackedChords(
  ChordChart chart,
  CompingPattern pattern,
) sync* {
  final slots = chart.slots();
  final perBar = chart.beatsPerBar;
  final any = pattern.name == 'any';
  final left = any ? null : pattern.leftBars;
  final right = any ? null : pattern.rightBars;
  for (var bar = 0; bar < chart.expand().length; bar++) {
    final offsets = any
        ? [0.0, if (perBar > 2) 2.0]
        : [
            for (final line in [
              left![bar % pattern.bars],
              right![bar % pattern.bars],
            ])
              for (final (i, symbol) in line.indexed)
                if (symbol.kind == CompingKind.chord) i * perBar / line.length,
          ];
    for (final offset in offsets) {
      final beat = bar * perBar + offset;
      final slot = slots.lastWhere((s) => s.startBeat <= beat + 1e-9);
      final chord = slot.chord;
      if (chord != null) yield chord;
    }
  }
}

/// O compasso do molde (tem de ser o da grade), o `swing` (pede colcheias no
/// molde), e as chaves do JZ25 (deslocamento, voz de cima, walking e tempos).
bool _chartRules(
  Fields f,
  CompingPattern? pattern,
  String time,
  FileIssues issues,
) {
  var ok = true;
  if (pattern?.time != null && pattern!.time != time) {
    issues.error(
      f.lineOf('pattern'),
      'o molde `${pattern.name}` é de ${pattern.time}, e a grade é de $time.',
    );
    ok = false;
  }
  // `auto` também pede colcheias: é swing em qualquer andamento.
  final swing = f.values['swing'];
  if (pattern != null &&
      swing != null &&
      swing != 50 &&
      !const {6, 8, 16}.contains(pattern.grid)) {
    issues.error(
      f.lineOf('swing'),
      '`swing` pede colcheias no molde, e o `grid` ${pattern.grid} não tem '
      '(use grid 6, 8 ou 16, ou tire `swing`).',
    );
    ok = false;
  }
  if (!_chartAccompanimentRules(f, pattern, time, issues)) ok = false;
  return ok;
}

/// As chaves do acompanhamento (JZ25): `shift`, `approach`, `walking-report`,
/// `beats` e `top-voice`, e as combinações que o molde não aceita.
bool _chartAccompanimentRules(
  Fields f,
  CompingPattern? pattern,
  String time,
  FileIssues issues,
) {
  var ok = true;
  final shift = f.get<ChartShift>('shift');
  if (f.has('shift-every') &&
      (shift == null ||
          (shift.mode != ChartShiftMode.cycle &&
              shift.mode != ChartShiftMode.random))) {
    issues.error(
      f.lineOf('shift-every'),
      '`shift-every` só vale com `shift: cycle` ou `shift: random`: com uma '
      'posição fixa não há o que trocar.',
    );
    ok = false;
  }
  final walking = pattern != null && _patternHasApproach(pattern);
  if (f.has('approach') && pattern != null && !walking) {
    issues.error(
      f.lineOf('approach'),
      '`approach: step` pede um molde com `A` na esquerda (a nota que leva ao '
      'acorde seguinte), como `walking-bass`.',
    );
    ok = false;
  }
  if ((f.get<bool>('walking-report') ?? false) && pattern != null && !walking) {
    issues.error(
      f.lineOf('walking-report'),
      '`walking-report: true` pede um molde de walking com `A` na esquerda, '
      'como `walking-bass`.',
    );
    ok = false;
  }
  if (f.has('beats')) {
    if (pattern != null && !walking) {
      issues.error(
        f.lineOf('beats'),
        '`beats` pede um molde de walking com `A` na esquerda, como '
        '`walking-bass`.',
      );
      ok = false;
    }
    final maxBeat = _chartBeatsPerBar(time);
    for (final beat in f.get<List<int>>('beats') ?? const <int>[]) {
      if (beat > maxBeat) {
        issues.error(
          f.lineOf('beats'),
          '`beats: $beat` sai do compasso $time (tempos 1 a $maxBeat).',
        );
        ok = false;
      }
    }
  }
  if (f.has('top-voice') && pattern != null && !_patternHasChord(pattern)) {
    issues.error(
      f.lineOf('top-voice'),
      '`top-voice` pede um molde que toca o acorde (`C`), como `charleston`.',
    );
    ok = false;
  }
  if (!_rightTasksRules(f, issues)) ok = false;
  if (f.has('leap')) {
    if (pattern != null && pattern.name != 'stride') {
      issues.error(
        f.lineOf('leap'),
        '`leap: silent` pede o molde `stride` (o salto do stride): use '
        '`pattern: stride`.',
      );
      ok = false;
    }
  }
  return ok;
}

/// `right-tasks` (JZ26, J20): uma lista de tarefas da direita, cada uma um
/// valor de [RightTask]; `task-every` só vale com ela. Falso com erro.
bool _rightTasksRules(Fields f, FileIssues issues) {
  var ok = true;
  if (f.has('task-every') && !f.has('right-tasks')) {
    issues.error(
      f.lineOf('task-every'),
      '`task-every` só vale com `right-tasks` (de quantos em quantos '
      'compassos a tarefa da direita troca).',
    );
    ok = false;
  }
  if (!f.has('right-tasks')) return ok;
  final raw = f.values['right-tasks'];
  if (raw is! List) return ok; // o FieldReader já reclamou do tipo.
  final wires = [for (final task in RightTask.values) task.wire];
  for (final (i, item) in raw.indexed) {
    final name = '$item';
    if (!wires.contains(name)) {
      final hint = suggestFor(name, wires);
      issues.error(
        _itemLine(f, 'right-tasks', i),
        '`$name` não é uma tarefa da direita'
        '${hint != null ? ' — você quis dizer `$hint`?' : ''} '
        '(use ${wires.join(', ')}).',
      );
      ok = false;
    }
  }
  return ok;
}

/// Se o molde tem um `A` na esquerda (a linha de walking, JZ25).
bool _patternHasApproach(CompingPattern pattern) =>
    pattern.name != 'any' &&
    pattern.leftBars.any(
      (bar) => bar.any((symbol) => symbol.kind == CompingKind.approach),
    );

/// Se o molde ataca o acorde (`C`) em alguma mão; o `any` ataca na direita.
bool _patternHasChord(CompingPattern pattern) {
  if (pattern.name == 'any') return true;
  return [
    ...pattern.leftBars,
    ...pattern.rightBars,
  ].any((bar) => bar.any((s) => s.kind == CompingKind.chord));
}

/// Os tempos por compasso da fórmula [time], como no `ChordChart`.
int _chartBeatsPerBar(String time) {
  if (time == 'C') return 4;
  final parts = time.split('/');
  final top = int.parse(parts[0]);
  return parts[1] == '8' && top % 3 == 0 ? top ~/ 3 : top;
}

PlayChartSpec _chartSpec(Fields f, _Head head, _ChartParts p) {
  return PlayChartSpec(
    click: f.get<ClickPlan>('click'),
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    chartText: p.text,
    progression: p.progression,
    progressionBars: p.bars,
    chartScore: p.score,
    key: p.key,
    time: p.time,
    pattern: p.pattern,
    bpm: f.get<int>('bpm') ?? 80,
    swing: _swingOf(f),
    swingAuto: _swingAutoOf(f),
    choruses: f.get<int>('choruses') ?? 1,
    voicing: _moldOf(f).name,
    voicingDegrees: _moldOf(f).degrees,
    voiceOrder: f.get<bool>('voice-order') ?? true,
    split: f.get<Pitch>('split') ?? Pitch.parse('C4'),
    strict: f.get<bool>('strict') ?? true,
    omit5: f.get<bool>('omit5') ?? true,
    strictRhythm: f.get<bool>('strict-rhythm') ?? false,
    // Com a base, o metrônomo começa desligado (EX12).
    metronome: f.get<bool>('metronome') ?? p.backing == null,
    show: _choice(f, 'show', ChartShow.values, ChartShow.chords),
    keys: _keyChoice(f),
    cycle: _enumOf(KeyCycle.values, f.get<String>('cycle')),
    keyStart: _choice(f, 'key-start', KeyStart.values, KeyStart.written),
    backing: p.backing,
    continuous: f.get<bool>('continuous') ?? false,
    alternateForms: f.get<String>('forms') == 'alternate',
    shift: f.get<ChartShift>('shift'),
    shiftEvery: f.get<int>('shift-every') ?? kChartShiftEvery,
    topVoice: f.get<ChartTopVoice>('top-voice'),
    approachStep: f.get<String>('approach') == 'step',
    walkingReport: f.get<bool>('walking-report') ?? false,
    beats: f.get<List<int>>('beats'),
    judgeHand: _enumOf(ChartJudgeHand.values, f.get<String>('judge-hand')),
    rightTasks: _rightTasksOf(f),
    taskEvery: f.get<int>('task-every') ?? kChartTaskEvery,
    leap: _enumOf(ChartLeap.values, f.get<String>('leap')),
  );
}

/// A lista de tarefas da direita do `right-tasks:` já validada, ou `null`.
List<RightTask>? _rightTasksOf(Fields f) {
  final raw = f.values['right-tasks'];
  if (raw is! List) return null;
  return [for (final item in raw) ?_enumOf(RightTask.values, '$item')];
}

/// `target-notes` (EX18): a grade (texto, ou a progressão da biblioteca, como no
/// `play-chart`), a nota-alvo (`target`), onde ela cai (`when`), o que se toca
/// entre os alvos (`between`, e a fonte delas, `source`), a mão esquerda (`left`)
/// e a faixa da direita (`register`). O que o juiz confere (se a nota é a 3ª do
/// acorde, se o trecho cabe na fonte) é do app. `null` com erro (o erro já saiu).
TargetNotesSpec? _targetNotes(Fields f, _Head head, FileIssues issues) {
  final grade = _chartGrade(f, issues);
  if (grade == null) return null;
  final between = _choice(
    f,
    'between',
    TargetBetween.values,
    TargetBetween.free,
  );
  final betweenOk = _targetRules(f, between, grade.time, issues);
  final range = _registerRange(f, issues);
  final backing = _backingOf(
    f,
    backingStyleNamed('swing')!,
    grade.time,
    issues,
  );
  final backingOk = !f.has('backing') || backing != null;
  final left = f.get<String>('left');
  final orderOk = _checkVoiceOrder(
    f,
    issues,
    'left',
    left == 'none' || left == 'root' ? null : left,
  );
  if (!grade.ok || !betweenOk || range == null || !backingOk || !orderOk) {
    return null;
  }
  return _targetSpec(f, head, (
    grade: grade,
    between: between,
    range: range,
    backing: backing,
  ));
}

/// O que `target-notes` já conferiu e o spec leva.
typedef _TargetParts = ({
  _ChartGrade grade,
  TargetBetween between,
  NoteRange range,
  BackingSpec? backing,
});

TargetNotesSpec _targetSpec(Fields f, _Head head, _TargetParts p) {
  return TargetNotesSpec(
    click: f.get<ClickPlan>('click'),
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    chartText: p.grade.text,
    progression: p.grade.progression,
    progressionBars: p.grade.bars,
    chartScore: p.grade.score,
    key: p.grade.key,
    time: p.grade.time,
    bpm: f.get<int>('bpm') ?? 80,
    swing: _swingOf(f),
    swingAuto: _swingAutoOf(f),
    target: _choice(f, 'target', TargetNote.values, TargetNote.three),
    when: _choice(f, 'when', TargetWhen.values, TargetWhen.change),
    between: p.between,
    source: _choice(f, 'source', TargetSource.values, TargetSource.keyScale),
    left: f.get<String>('left') ?? 'none',
    voiceOrder: f.get<bool>('voice-order') ?? true,
    registerFrom: p.range.from,
    registerTo: p.range.to,
    split: _splitOf(f),
    keys: _keyChoice(f),
    cycle: _enumOf(KeyCycle.values, f.get<String>('cycle')),
    keyStart: _choice(f, 'key-start', KeyStart.values, KeyStart.written),
    backing: p.backing,
  );
}

/// `improvise` (JZ20, o EX19): o modo, a regra (a do modo, ou a do `rule:`),
/// a grade (opcional) e a base. O que a regra mede é do app. `null` com erro (o
/// erro já saiu).
ImproviseSpec? _improvise(Fields f, _Head head, FileIssues issues) {
  final mode = _choice(f, 'mode', ImproviseMode.values, ImproviseMode.scale);
  var ok = _improviseModeRules(f, mode, issues);
  if (!_improviseZoneRules(f, mode, issues)) ok = false;
  if (!_improviseMotifRules(f, mode, issues)) ok = false;
  if (!_improvisePassRules(f, mode, issues)) ok = false;
  final grade = _improviseGrade(f, issues);
  if (!grade.ok) ok = false;
  if (!_improviseCallRules(f, mode, grade.time, issues)) ok = false;
  if (!ok) return null;
  return _improviseSpec(f, head, (mode: mode, grade: grade));
}

/// A grade (opcional) do `improvise`, o compasso e a base.
typedef _ImproviseGrade = ({
  bool ok,
  String time,
  String key,
  _ChartGrade? chart,
  BackingSpec? backing,
});

_ImproviseGrade _improviseGrade(Fields f, FileIssues issues) {
  final chart = f.has('chart') ? _chartGrade(f, issues) : null;
  var ok = chart?.ok ?? true;
  final time = chart?.time ?? f.get<String>('time') ?? '4/4';
  final backing = _backingOf(f, backingStyleNamed('swing')!, time, issues);
  if (f.has('backing') && backing == null) ok = false;
  if (f.has('bars') && f.has('choruses')) {
    issues.error(
      f.lineOf('bars'),
      '`bars` e `choruses` não valem juntos: os dois dizem quanto dura o '
      'improviso.',
    );
    ok = false;
  }
  return (
    ok: ok,
    time: time,
    key: chart?.key ?? f.get<String>('key') ?? 'C',
    chart: chart,
    backing: backing,
  );
}

ImproviseSpec _improviseSpec(
  Fields f,
  _Head head,
  ({ImproviseMode mode, _ImproviseGrade grade}) p,
) {
  final grade = p.grade;
  return ImproviseSpec(
    click: f.get<ClickPlan>('click'),
    scales: [
      for (final name in _stringsOf(f.get<Object>('scales')) ?? const [])
        _enumScale(name),
    ],
    scaleBars: f.get<int>('scale-bars') ?? kImproviseScaleBars,
    showScale: f.get<bool>('show-scale') ?? true,
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    mode: p.mode,
    rule: f.get<ImproviseRule>('rule'),
    notes: f.get<List<Object>>('notes')?.cast<Pitch>(),
    source: f.get<ImproviseSource>('source') ?? ImproviseSource.keyScale,
    characteristic: f.get<bool>('characteristic') ?? false,
    avoid: f.get<bool>('avoid') ?? false,
    melodyFile: (f.values['melody'] as Fields?)?.get<String>('file'),
    chartText: grade.chart?.text,
    progression: grade.chart?.progression,
    progressionBars: grade.chart?.bars,
    chartScore: grade.chart?.score,
    key: grade.key,
    time: grade.time,
    bars: f.get<int>('bars'),
    bpm: f.get<int>('bpm') ?? 80,
    swing: _swingOf(f),
    swingAuto: _swingAutoOf(f),
    choruses: f.get<int>('choruses') ?? 1,
    split: _splitOf(f),
    left: f.get<String>('left') ?? 'none',
    minNotes: f.get<int>('min-notes'),
    record: f.get<bool>('record') ?? true,
    backing: grade.backing,
    sections: [...?f.get<List<Object>>('sections')?.cast<ImproviseSection>()],
    formula: _enumOf(ImproviseFormula.values, f.get<String>('formula')),
    shift: f.get<int>('shift') ?? kImproviseShift,
    motif: _improviseMotif(f),
    motifBars: _ownMotifBars(f) ?? 1,
    keys: _keyChoice(f),
    cycle: _enumOf(KeyCycle.values, f.get<String>('cycle')),
    keyStart: _choice(f, 'key-start', KeyStart.values, KeyStart.written),
  );
}

ImproviseMotif? _improviseMotif(Fields f) {
  final map = f.values['motif'] as Fields?;
  final file = map?.get<String>('score');
  if (file == null) return null;
  return ImproviseMotif(file: file, bars: map!.get<MeasureRange>('bars'));
}

/// O `bars` do `motif:` sem partitura (1 ou 2), ou `null`.
int? _ownMotifBars(Fields f) {
  final map = f.values['motif'] as Fields?;
  if (map == null || map.has('score')) return null;
  final bars = map.get<MeasureRange>('bars');
  if (bars == null || bars.from != bars.to || bars.to > 2) return null;
  return bars.to;
}

/// As chaves do `mode: in-out` (JZ22): `sections` ou `formula`, `shift` e os
/// tons, que só valem nele.
bool _improviseZoneRules(Fields f, ImproviseMode mode, FileIssues issues) {
  if (mode != ImproviseMode.inOut) {
    var ok = true;
    for (final key in const [
      'sections',
      'formula',
      'shift',
      'keys',
      'cycle',
      'key-start',
    ]) {
      if (f.has(key)) {
        ok = _refuse(f, issues, key, '`$key` só vale com `mode: in-out`.');
      }
    }
    return ok;
  }
  var ok = _keyRules(f, issues);
  if (f.has('sections') == f.has('formula')) {
    ok = _refuse(
      f,
      issues,
      'mode',
      '`mode: in-out` pede `sections` (os trechos) ou `formula`, um dos dois.',
    );
  }
  if (f.has('shift') && !f.has('sections')) {
    ok = _refuse(f, issues, 'shift', '`shift` só vale com `sections`.');
  }
  if (f.has('formula')) {
    if (!f.has('chart')) {
      ok = _refuse(
        f,
        issues,
        'formula',
        '`formula` pede `chart` (a progressão ii–V–I).',
      );
    }
    if (f.has('source')) {
      ok = _refuse(
        f,
        issues,
        'source',
        '`source` não vale com `formula`, que já diz as notas.',
      );
    }
  }
  final sections = f.get<List<Object>>('sections')?.cast<ImproviseSection>();
  // `sections` que não se lê já tem o erro dele.
  if (f.has('sections') && sections == null) ok = false;
  if (sections != null &&
      (sections.first.zone != ImproviseZone.inside ||
          sections.every((s) => s.zone == ImproviseZone.inside))) {
    ok = _refuse(
      f,
      issues,
      'sections',
      '`sections` começa com `notes: inside` e tem pelo menos um trecho '
          '`outside` ou `color`.',
    );
  }
  return ok;
}

/// `motif:` e a regra `{motif: N}` (JZ22).
bool _improviseMotifRules(Fields f, ImproviseMode mode, FileIssues issues) {
  final map = f.values['motif'] as Fields?;
  // Um `motif` que não se lê (ou com chave que não se lê) já tem o erro dele.
  var ok = !f.has('motif') || map != null;
  if (map != null && !map.has('score')) {
    if (_ownMotifBars(f) == null) {
      ok = _refuse(
        f,
        issues,
        'motif',
        'sem `score`, o `motif` diz em quantos compassos o aluno apresenta o '
            'motivo: `{bars: 1}` ou `{bars: 2}`.',
      );
    } else if (f.get<ImproviseRule>('rule') is! MotifRule) {
      ok = _refuse(
        f,
        issues,
        'motif',
        '`motif: {bars}` sem `score` só vale com `rule: {motif: …}`.',
      );
    }
  }
  if (f.has('motif') &&
      (mode == ImproviseMode.callResponse ||
          mode == ImproviseMode.varyMelody ||
          mode == ImproviseMode.inOut)) {
    ok = _refuse(
      f,
      issues,
      'motif',
      '`motif` não vale com `mode: ${mode.wire}`.',
    );
  }
  final pass = f.get<Fields>('pass');
  if (f.get<ImproviseRule>('rule') is MotifRule &&
      pass != null &&
      pass.has('rule')) {
    issues.error(
      pass.lineOf('rule'),
      'com a regra `motif`, a porcentagem é a dela (`{motif: 70}`): tire o '
      '`pass: {rule}`.',
    );
    ok = false;
  }
  return ok;
}

/// A escala de um nome de `scales:` (o leitor do campo já recusou o que não
/// existe).
ScaleKind _enumScale(String wire) =>
    ScaleKind.values.firstWhere((s) => s.wire == wire);

/// `scales`, `scale-bars` e `show-scale` (JZ21): só no `mode: scale`; com
/// `scales`, o `source` não vale.
bool _improviseShownScaleRules(
  Fields f,
  ImproviseMode mode,
  FileIssues issues,
) {
  var ok = true;
  for (final key in const ['scales', 'scale-bars', 'show-scale']) {
    final shown = key == 'show-scale' && mode == ImproviseMode.inOut;
    if (f.has(key) && mode != ImproviseMode.scale && !shown) {
      ok = _refuse(f, issues, key, '`$key` só vale com `mode: scale`.');
    }
  }
  if (f.has('scales') && f.has('source')) {
    ok = _refuse(
      f,
      issues,
      'source',
      '`source` e `scales` não valem juntos: os dois dizem a escala.',
    );
  }
  if (f.has('scale-bars') && !f.has('scales')) {
    ok = _refuse(f, issues, 'scale-bars', '`scale-bars` pede `scales`.');
  }
  return ok;
}

/// A chamada e resposta é em frases de dois compassos 4/4, como o `echo`.
bool _improviseCallRules(
  Fields f,
  ImproviseMode mode,
  String time,
  FileIssues issues,
) {
  if (mode != ImproviseMode.callResponse || time == '4/4' || time == 'C') {
    return true;
  }
  return _refuse(
    f,
    issues,
    'mode',
    '`mode: call-response` é em 4/4, e o exercício é em $time.',
  );
}

/// Dá o erro na linha de [key]; devolve `false`.
bool _refuse(Fields f, FileIssues issues, String key, String message) {
  issues.error(f.lineOf(key), message);
  return false;
}

/// O que cada modo aceita: uma regra por exercício (o `rule:` só onde o modo
/// não traz a sua, ou no lugar da do `scale`), e as chaves de um modo só.
bool _improviseModeRules(Fields f, ImproviseMode mode, FileIssues issues) {
  var ok = true;
  if (f.has('rule') &&
      mode != ImproviseMode.scale &&
      mode != ImproviseMode.free) {
    ok = _refuse(
      f,
      issues,
      'rule',
      '`rule` não vale com `mode: ${mode.wire}`, que já tem a sua regra: use '
          '`mode: free` ou `mode: scale`.',
    );
  }
  if (!_improviseSourceRules(f, mode, issues)) ok = false;
  if (!_improviseMelodyRules(f, mode, issues)) ok = false;
  if (!_improviseScaleRules(f, mode, issues)) ok = false;
  if (!_improviseShownScaleRules(f, mode, issues)) ok = false;
  final left = f.get<String>('left') ?? 'none';
  final rule = f.get<ImproviseRule>('rule');
  if (left != 'none' && (rule is RightHandOnlyRule || rule is BelowRule)) {
    ok = _refuse(
      f,
      issues,
      'left',
      '`left` não vale com a regra `${rule!.wire}`: deixe `left: none`.',
    );
  }
  return ok;
}

/// `notes` (do `fixed-notes`) e `source` (do `scale` e do `call-response`).
bool _improviseSourceRules(Fields f, ImproviseMode mode, FileIssues issues) {
  var ok = true;
  final fixed = mode == ImproviseMode.fixedNotes;
  if (fixed && !f.has('notes')) {
    ok = _refuse(
      f,
      issues,
      'mode',
      '`mode: fixed-notes` pede `notes` (as notas permitidas).',
    );
  }
  if (!fixed && f.has('notes')) {
    ok = _refuse(
      f,
      issues,
      'notes',
      '`notes` só vale com `mode: fixed-notes`.',
    );
  }
  if (f.has('source') &&
      mode != ImproviseMode.scale &&
      mode != ImproviseMode.inOut &&
      mode != ImproviseMode.callResponse) {
    ok = _refuse(
      f,
      issues,
      'source',
      '`source` só vale com `mode: scale`, `in-out` ou `call-response`.',
    );
  }
  return ok;
}

/// `melody`: obrigatória no `vary-melody` e na regra `same-melody` (só
/// `{file}`), e só nesses.
bool _improviseMelodyRules(Fields f, ImproviseMode mode, FileIssues issues) {
  final sameMelody = f.get<ImproviseRule>('rule') is SameMelodyRule;
  if (mode != ImproviseMode.varyMelody && !sameMelody) {
    if (!f.has('melody')) return true;
    return _refuse(
      f,
      issues,
      'melody',
      '`melody` só vale com `mode: vary-melody` ou `rule: same-melody`.',
    );
  }
  if (!f.has('melody')) {
    return _refuse(
      f,
      issues,
      sameMelody ? 'rule' : 'mode',
      sameMelody
          ? '`rule: same-melody` pede `melody: {file: …}`.'
          : '`mode: vary-melody` pede `melody: {file: …}`.',
    );
  }
  // `melody` que não é um mapa já tem o erro dele.
  final melody = f.values['melody'] as Fields?;
  if (melody == null) return false;
  final onlyFile =
      melody.has('file') && !melody.has('step') && !melody.has('key');
  if (onlyFile) return true;
  return _refuse(
    f,
    issues,
    'melody',
    '`melody` do `improvise` é só `{file: …}`.',
  );
}

/// `characteristic` e `avoid`: partes da regra do `scale`.
bool _improviseScaleRules(Fields f, ImproviseMode mode, FileIssues issues) {
  var ok = true;
  for (final key in const ['characteristic', 'avoid']) {
    if (f.has(key) && (mode != ImproviseMode.scale || f.has('rule'))) {
      ok = _refuse(
        f,
        issues,
        key,
        '`$key` é parte da regra do `mode: scale`: não vale com outro modo nem '
        'com `rule` (uma regra por exercício).',
      );
    }
  }
  final source = f.get<ImproviseSource>('source');
  if (f.get<bool>('characteristic') == true &&
      !f.has('scales') &&
      source != ImproviseSource.byChord &&
      source != ImproviseSource.blues) {
    ok = _refuse(
      f,
      issues,
      'characteristic',
      '`characteristic` pede `source: {scale: by-chord}` (ou `blues`): as '
          'outras escalas não têm nota característica.',
    );
  }
  return ok;
}

/// `pass.rule` pede uma regra (o `free` sem `rule:` não tem), e `accuracy` é
/// só da mão esquerda.
bool _improvisePassRules(Fields f, ImproviseMode mode, FileIssues issues) {
  final pass = f.get<Fields>('pass');
  if (pass == null) return true;
  var ok = true;
  if (pass.has('rule') && mode == ImproviseMode.free && !f.has('rule')) {
    issues.error(
      pass.lineOf('rule'),
      '`pass: {rule}` não vale com `mode: free` sem `rule:`: não há regra.',
    );
    ok = false;
  }
  if (pass.has('accuracy') && (f.get<String>('left') ?? 'none') == 'none') {
    issues.error(
      pass.lineOf('accuracy'),
      'no `improvise`, `accuracy` é só da mão esquerda (`left:`); a regra se '
      'cobra em `pass: {rule: …}`.',
    );
    ok = false;
  }
  return ok;
}

/// A faixa da mão direita (`register`, da mais grave à mais aguda). Ela não
/// pode começar abaixo do `split`. `null`, com o erro dado, se não vale.
NoteRange? _registerRange(Fields f, FileIssues issues) {
  final range = NoteRange.tryParse(f.get<String>('register') ?? 'C4-C6');
  if (range == null) {
    issues.error(
      f.lineOf('register'),
      '`register` é uma faixa de notas, da mais grave para a mais aguda '
      '(como C4-C6).',
    );
    return null;
  }
  final split = _splitOf(f);
  if (range.from.midi < split.midi) {
    issues.error(
      f.lineOf('register'),
      '`register` começa abaixo do `split` (${split.midi}): a mão direita '
      'começa nele, e a faixa da direita não pode descer até a esquerda.',
    );
    return null;
  }
  return range;
}

/// O número de `swing:`; `null` sem ele ou com `auto`.
int? _swingOf(Fields f) => switch (f.values['swing']) {
  final int percent => percent,
  _ => null,
};

bool _swingAutoOf(Fields f) => f.values['swing'] == 'auto';

/// O `split` (a nota que divide as mãos); padrão dó4.
Pitch _splitOf(Fields f) => f.get<Pitch>('split') ?? Pitch.parse('C4');

/// As regras de combinação do `target-notes` (EX18): o `source` (da chave e do
/// `pass`) só com `between: source` ou `free`, e o `half-bar` só em compasso de
/// tempo par (os tempos 1 e 3 são o meio do compasso). Falso se algo está errado.
bool _targetRules(
  Fields f,
  TargetBetween between,
  String time,
  FileIssues issues,
) {
  final pass = f.get<Fields>('pass');
  var ok = true;
  final fromFree =
      between == TargetBetween.source || between == TargetBetween.free;
  if (f.has('source') && !fromFree) {
    issues.error(
      f.lineOf('source'),
      '`source` só vale com `between: source` ou `free`: a fonte é das notas '
      'entre os alvos.',
    );
    ok = false;
  }
  if (pass != null && pass.has('source') && !fromFree) {
    issues.error(
      pass.lineOf('source'),
      '`source` no `pass` só vale com `between: source` ou `free`.',
    );
    ok = false;
  }
  if (f.get<String>('when') == 'half-bar' && _beatsOfTime(time).isOdd) {
    issues.error(
      f.lineOf('when'),
      '`when: half-bar` pede um compasso de tempo par (4/4, 2/4, 6/8, 12/8 '
      'ou C), e a grade é de $time.',
    );
    ok = false;
  }
  return ok;
}

/// Os tempos de um compasso de [time], pela conta do `ChordChart` (6/8 leva 2).
int _beatsOfTime(String time) {
  if (time == 'C') return 4;
  final parts = time.split('/');
  final top = int.parse(parts[0]);
  return parts[1] == '8' && top % 3 == 0 ? top ~/ 3 : top;
}

/// `follow-form` (EX20): a grade (como no `play-chart`), o modo e as chaves de
/// cada modo. `null` com erro (o erro já saiu).
FollowFormSpec? _followForm(Fields f, _Head head, FileIssues issues) {
  var ok = _keyRules(f, issues);
  final time = f.get<String>('time') ?? '4/4';
  final chart = _followChartOf(f, issues);
  if (chart == null) return null;
  if (!chart.ok) ok = false;
  final mode = _enumOf(FollowMode.values, f.get<String>('mode'));
  if (mode == null) return null;
  // Com `score`, os limites da grade se conferem no app ([scoreGradeProblem]).
  final grade = chart.score != null
      ? null
      : _gradeQuietly((
          text: chart.text,
          progression: chart.progression,
          progressionBars: chart.bars,
          key: chart.key,
          time: time,
        ));
  if (!_followModeRules(f, mode, issues)) ok = false;
  final enter = mode == FollowMode.enter
      ? _followEnter(f, time, grade, issues)
      : null;
  final cues = mode == FollowMode.cues ? _followCues(f, grade, issues) : null;
  final needsPattern = mode == FollowMode.cues || mode == FollowMode.introOutro;
  final pattern = needsPattern ? _cuesPattern(f, mode, time, issues) : null;
  if (mode == FollowMode.enter && enter == null) ok = false;
  if (mode == FollowMode.cues && cues == null) ok = false;
  if (needsPattern && pattern == null) ok = false;
  final backing = _backingOf(f, backingStyleNamed('swing')!, time, issues);
  if (f.has('backing') && backing == null) ok = false;
  if (mode == FollowMode.breakBars || mode == FollowMode.trading) {
    if (!_followPauseRules(f, mode, grade, backing, issues)) ok = false;
  }
  if (mode == FollowMode.introOutro) {
    if (!_followShowRules(f, chart.key, time, grade, issues)) ok = false;
  }
  if (mode == FollowMode.jump) {
    if (!_followJumpRules(f, grade, backing, issues)) ok = false;
  }
  if (!_followFormPassRules(f, mode, issues)) ok = false;
  if (!ok) return null;
  return _followSpec(f, head, (
    chart: chart,
    mode: mode,
    time: time,
    enter: enter,
    cues: cues,
    pattern: pattern,
    backing: backing,
  ));
}

/// O que `follow-form` já conferiu e o spec leva.
typedef _FollowParts = ({
  ({
    String? text,
    String? progression,
    String key,
    int? bars,
    String? score,
    bool ok,
  })
  chart,
  FollowMode mode,
  String time,
  FollowEnter? enter,
  List<FormSignal>? cues,
  CompingPattern? pattern,
  BackingSpec? backing,
});

FollowFormSpec _followSpec(Fields f, _Head head, _FollowParts p) {
  return FollowFormSpec(
    click: f.get<ClickPlan>('click'),
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    mode: p.mode,
    chartText: p.chart.text,
    progression: p.chart.progression,
    progressionBars: p.chart.bars,
    chartScore: p.chart.score,
    key: p.chart.key,
    time: p.time,
    bpm: f.get<int>('bpm') ?? 80,
    swing: _swingOf(f),
    swingAuto: _swingAutoOf(f),
    choruses: f.get<int>('choruses') ?? 2,
    split: _splitOf(f),
    questions: f.get<int>('questions') ?? 6,
    answerWindow: f.get<int>('answer-window') ?? 4,
    cues: p.cues ?? const [],
    enter: p.enter,
    pattern: p.pattern,
    breakBars: f.get<MeasureRange>('break-bars'),
    breakTask: _choice(f, 'break-task', BreakTask.values, BreakTask.silent),
    tradeBars: _tradeBarsOf(f),
    intros: _namesOf(f, 'intro', FormIntro.values),
    endings: _namesOf(f, 'ending', FormEnding.values),
    countInBy: _choice(f, 'count-in-by', CountInBy.values, CountInBy.app),
    keys: _keyChoice(f),
    cycle: _enumOf(KeyCycle.values, f.get<String>('cycle')),
    keyStart: _choice(f, 'key-start', KeyStart.values, KeyStart.written),
    backing: p.backing,
  );
}

/// A grade do `follow-form` (`chart:`, o texto ou a progressão da biblioteca):
/// o tom (dentro do `chart`, com a progressão; em texto, é o `key:`) e os
/// compassos. `null` se não há `chart:`; `ok` diz se ela se lê.
({
  String? text,
  String? progression,
  String key,
  int? bars,
  String? score,
  bool ok,
})?
_followChartOf(Fields f, FileIssues issues) {
  var ok = true;
  final time = f.get<String>('time') ?? '4/4';
  final chart = f.values['chart'];
  final map = chart is Fields ? chart : null;
  final score = map?.get<String>('score');
  // Com a progressão, o tom vai dentro do `chart`; em texto, é o `key:`.
  if (map != null && score == null && f.has('key')) {
    issues.error(
      f.lineOf('key'),
      '`key` fica dentro de `chart` quando a grade vem da biblioteca: '
      '`chart: {progression: …, key: …}`.',
    );
    ok = false;
  }
  final key = map != null
      ? map.get<String>('key') ?? 'C'
      : f.get<String>('key') ?? 'C';
  if (chart == null) return null;
  final text = map == null ? chart as String : null;
  final progression = map?.get<String>('progression');
  if (map != null && score != null) {
    if (!_scoreChartRules(f, map, issues)) ok = false;
  } else if (map != null && !_libraryChartRules(f, map, issues)) {
    ok = false;
  } else if (!_gradeOf(
    issues: issues,
    reading: (
      text: text,
      progression: progression,
      key: key,
      time: time,
      textLine: f.lineOf('chart'),
      progressionLine: map?.lineOf('progression') ?? f.lineOf('chart'),
    ),
  )) {
    ok = false;
  }
  return (
    text: text,
    progression: progression,
    key: key,
    bars: map?.get<int>('bars'),
    score: score,
    ok: ok,
  );
}

/// A grade de um `follow-form` sem erros de texto (para os limites dos modos):
/// `null` se ela não se lê, o que já saiu como erro.
ChordChart? _gradeQuietly(
  ({
    String? text,
    String? progression,
    int? progressionBars,
    String key,
    String time,
  })
  reading,
) {
  final text = reading.text;
  final progression = reading.progression;
  final progressionBars = reading.progressionBars;
  final key = reading.key;
  final time = reading.time;
  final parsedKey = KeySpec.parse(key);
  if (parsedKey == null || (text == null && progression == null)) return null;
  if (progression != null) {
    if (progressionNamed(progression) == null) return null;
    return ChordChart.fromProgression(
      progression,
      key: parsedKey,
      time: time,
      bars: progressionBars,
    );
  }
  return ChordChart.parse(text!, key: parsedKey, time: time);
}

/// As chaves que valem só em alguns modos de `follow-form` (EX20). Cada uma
/// fora do seu modo é erro, com o modo que ela pede. Falso se algo está errado.
bool _followModeRules(Fields f, FollowMode mode, FileIssues issues) {
  const modeOf = {
    'questions': [FollowMode.where],
    'answer-window': [FollowMode.where],
    'enter': [FollowMode.enter],
    'cues': [FollowMode.cues],
    'pattern': [FollowMode.cues, FollowMode.introOutro],
    'intro': [FollowMode.introOutro],
    'ending': [FollowMode.introOutro],
    'count-in-by': [FollowMode.introOutro],
    'break-bars': [FollowMode.breakBars],
    'break-task': [FollowMode.breakBars],
    'trade-bars': [FollowMode.trading],
  };
  var ok = true;
  for (final entry in modeOf.entries) {
    if (f.has(entry.key) && !entry.value.contains(mode)) {
      final modes = [for (final m in entry.value) '`mode: ${m.wire}`'];
      issues.error(
        f.lineOf(entry.key),
        '`${entry.key}` só vale com ${modes.join(' ou ')}, e este '
        'exercício é `mode: ${mode.wire}`.',
      );
      ok = false;
    }
  }
  if (f.has('choruses') && mode == FollowMode.cues) {
    issues.error(
      f.lineOf('choruses'),
      '`choruses` não vale com `mode: cues`: a forma é a que os sinais pedem.',
    );
    ok = false;
  }
  if (f.has('choruses') && mode == FollowMode.introOutro) {
    issues.error(
      f.lineOf('choruses'),
      '`choruses` não vale com `mode: intro-outro`: a apresentação é a '
      'introdução, um chorus e o final.',
    );
    ok = false;
  }
  return ok;
}

/// Os nomes de `intro:` ou `ending:`: um, uma lista, ou `random` (todos).
List<T> _namesOf<T extends WireEnum>(Fields f, String key, List<T> values) {
  final raw = f.values[key];
  if (raw == null) return const [];
  final names = raw is String ? [raw] : [for (final v in raw as List) '$v'];
  if (names.contains('random')) return values;
  return [for (final name in names) _enumOf(values, name)!];
}

/// As regras do `intro-outro` (JZ18): pelo menos uma das duas partes; as
/// introduções e os finais são escritos em tom maior e 4/4; `last-8` pede oito
/// compassos; e o medidor de voltas não tem o que medir. Falso se algo está
/// errado.
bool _followShowRules(
  Fields f,
  String key,
  String time,
  ChordChart? grade,
  FileIssues issues,
) {
  var ok = true;
  void refuse(int line, String message) {
    issues.error(line, message);
    ok = false;
  }

  if (!f.has('intro') && !f.has('ending')) {
    refuse(
      f.lineOf('mode'),
      '`mode: intro-outro` pede `intro`, `ending` ou os dois (como '
      '`intro: turnaround-4`).',
    );
  }
  if (time != '4/4') {
    refuse(f.lineOf('time'), '`mode: intro-outro` só vale em 4/4.');
  }
  final choice = _keyChoice(f);
  final tones = [key, if (choice is FixedKeys) ...choice.keys];
  if (tones.any((tone) => tone.endsWith('m'))) {
    refuse(
      f.lineOf(f.has('keys') ? 'keys' : 'mode'),
      '`mode: intro-outro` só vale em tom maior: as introduções e os finais '
      'são escritos em maior.',
    );
  }
  final pass = f.get<Fields>('pass');
  if (pass != null && pass.has('choruses')) {
    refuse(
      pass.lineOf('choruses'),
      '`choruses` não vale com `mode: intro-outro`: a apresentação toca o tema '
      'uma vez.',
    );
  }
  final intros = _namesOf(f, 'intro', FormIntro.values);
  final bars = grade?.expand().length;
  if (intros.contains(FormIntro.last8) && bars != null && bars < 8) {
    refuse(
      f.lineOf('intro'),
      '`intro: last-8` são os últimos oito compassos do tema, e a grade tem '
      'só $bars.',
    );
  }
  return ok;
}

int _tradeBarsOf(Fields f) => int.parse(f.get<String>('trade-bars') ?? '4');

/// As regras do `break` e do `trading` (JZ17): a pausa cabe na execução e deixa
/// um compasso para voltar; as trocas pedem a bateria e uma vez dela; e o que
/// esses modos não medem nem usam não passa (`split`, os medidores). Falso se
/// algo está errado.
bool _followPauseRules(
  Fields f,
  FollowMode mode,
  ChordChart? grade,
  BackingSpec? backing,
  FileIssues issues,
) {
  var ok = true;
  void refuse(int line, String message) {
    issues.error(line, message);
    ok = false;
  }

  if (f.has('split')) {
    refuse(
      f.lineOf('split'),
      '`split` não vale com `mode: ${mode.wire}`: as duas mãos contam juntas '
      '(tire `split`).',
    );
  }
  final pass = f.get<Fields>('pass');
  for (final key in const ['steadiness', 'swing', 'choruses']) {
    if (pass != null && pass.has(key)) {
      refuse(
        pass.lineOf(key),
        '`$key` não vale com `mode: ${mode.wire}`: a rodada mede a volta, por '
        '`accuracy`.',
      );
    }
  }
  final bars = grade?.expand().length;
  if (bars == null) return ok;
  final total = bars * (f.get<int>('choruses') ?? 2);
  if (mode == FollowMode.trading) {
    final trade = _tradeBarsOf(f);
    // O `backing` com erro já saiu; aqui só o que falta ou não tem bateria.
    if (!f.has('backing') || (backing != null && !backing.drums)) {
      refuse(
        f.lineOf(f.has('backing') ? 'backing' : 'mode'),
        '`mode: trading` pede a bateria: escreva `backing: drums` (ou um mapa '
        'com a bateria ligada).',
      );
    }
    if (total <= trade) {
      refuse(
        f.lineOf(f.has('trade-bars') ? 'trade-bars' : 'mode'),
        'a forma tem $total compassos e a troca é de $trade: não sobra vez '
        'para a bateria (aumente `choruses`).',
      );
    }
    return ok;
  }
  final range = f.get<MeasureRange>('break-bars');
  if (f.has('break-bars')) {
    if (range != null && range.to >= total) {
      refuse(
        f.lineOf('break-bars'),
        '`break-bars: $range` não cabe: a execução tem $total compassos '
        '($bars por volta) e precisa sobrar um depois da pausa para voltar '
        '(aumente `choruses`).',
      );
    }
  } else if (total == bars || bars < 3) {
    refuse(
      f.lineOf('mode'),
      'sem `break-bars`, a pausa são os dois últimos compassos de cada volta '
      'menos a última: pede `choruses: 2` ou mais e uma grade de 3 compassos '
      'ou mais.',
    );
  }
  return ok;
}

/// `pass.form` (JZ19) só mede onde o aluno toca a forma toda: `cues` e
/// `intro-outro`. Falso se algo está errado.
bool _followFormPassRules(Fields f, FollowMode mode, FileIssues issues) {
  final pass = f.get<Fields>('pass');
  if (pass == null || !pass.has('form')) return true;
  if (mode == FollowMode.cues || mode == FollowMode.introOutro) return true;
  issues.error(
    pass.lineOf('form'),
    '`form` não vale com `mode: ${mode.wire}`: a saída da forma só se mede onde '
    'o aluno toca a forma toda (`mode: cues` ou `mode: intro-outro`, e no '
    '`play-chart`).',
  );
  return false;
}

/// As regras do `jump` (JZ19): pede a base com o baixo (é por ele que se ouve o
/// salto), uma grade de 4 compassos ou mais com acordes diferentes, e nada do
/// que o modo não mede. Falso se algo está errado.
bool _followJumpRules(
  Fields f,
  ChordChart? grade,
  BackingSpec? backing,
  FileIssues issues,
) {
  var ok = true;
  void refuse(int line, String message) {
    issues.error(line, message);
    ok = false;
  }

  if (f.has('split')) {
    refuse(
      f.lineOf('split'),
      '`split` não vale com `mode: jump`: as duas mãos contam juntas (tire '
      '`split`).',
    );
  }
  // O `backing` com erro já saiu; aqui só o que falta ou não tem baixo.
  if (!f.has('backing') ||
      (backing != null && backing.bass == BackingBass.none)) {
    refuse(
      f.lineOf(f.has('backing') ? 'backing' : 'mode'),
      '`mode: jump` pede a base com o baixo (como `backing: {style: swing, '
      'bass: walking}`): é por ele que o aluno ouve o salto.',
    );
  }
  final pass = f.get<Fields>('pass');
  for (final key in const ['steadiness', 'swing', 'choruses']) {
    if (pass != null && pass.has(key)) {
      refuse(
        pass.lineOf(key),
        '`$key` não vale com `mode: jump`: a rodada mede a volta, por '
        '`accuracy`.',
      );
    }
  }
  final problem = grade == null ? null : _jumpGradeProblem(grade);
  if (problem != null) refuse(f.lineOf(problem.key), problem.message);
  return ok;
}

/// O que falta à grade para o `jump`, e em que chave apontar; `null` se serve.
({String key, String message})? _jumpGradeProblem(ChordChart grade) {
  final chords = [
    for (final bar in grade.expand())
      grade.bars[bar.writtenBar].chords.first.chord,
  ];
  if (chords.length < 4) {
    return (
      key: 'mode',
      message: '`mode: jump` pede uma grade de 4 compassos ou mais.',
    );
  }
  final change = chords.indexWhere((chord) => chord != chords.first);
  if (change < 0) {
    return (
      key: 'chart',
      message:
          '`mode: jump` pede uma grade com mais de um acorde: com um só, não '
          'há como ouvir onde se está.',
    );
  }
  if (change > chords.length - 3) {
    return (
      key: 'chart',
      message:
          '`mode: jump` pede que o acorde mude logo depois do 1 (até o '
          'antepenúltimo compasso da volta): é a troca que mostra quem achou '
          'o lugar.',
    );
  }
  return null;
}

/// O `enter:` do modo `enter`: os compassos (`bars`, contando do 1) ou a seção,
/// e o molde do que se toca ali. `null` com erro.
FollowEnter? _followEnter(
  Fields f,
  String time,
  ChordChart? grade,
  FileIssues issues,
) {
  final raw = f.values['enter'];
  if (raw is! Fields) {
    issues.error(
      f.lineOf('enter'),
      '`mode: enter` pede `enter`, com `bars` (ou `section`) e `pattern`.',
    );
    return null;
  }
  final bars = raw.get<MeasureRange>('bars');
  final section = raw.get<String>('section');
  if ((bars == null) == (section == null)) {
    issues.error(
      raw.lineOf('bars'),
      '`enter` pede `bars` ou `section`, um dos dois.',
    );
    return null;
  }
  final patternName = raw.get<String>('pattern')!;
  final pattern = compingPatternNamed(patternName);
  if (pattern == null) {
    final hint = suggestFor(patternName, compingPatternNames);
    issues.error(
      raw.lineOf('pattern'),
      'não há o padrão `$patternName` na biblioteca'
      '${hint != null ? ' — você quis dizer `$hint`?' : ''}.',
    );
    return null;
  }
  if (pattern.time != null && pattern.time != time) {
    issues.error(
      raw.lineOf('pattern'),
      'o molde `${pattern.name}` é de ${pattern.time}, e a grade é de $time.',
    );
    return null;
  }
  if (grade != null) {
    final problem = _enterProblem(grade, bars, section);
    if (problem != null) {
      issues.error(raw.lineOf(bars == null ? 'section' : 'bars'), problem);
      return null;
    }
  }
  return FollowEnter(pattern: pattern, bars: bars, section: section);
}

/// Por que `bars` ou `section` do `enter` não cabem na grade, ou `null`.
String? _enterProblem(ChordChart grade, MeasureRange? bars, String? section) {
  if (bars != null) {
    if (bars.to > grade.bars.length) {
      return 'o `enter` pede os compassos $bars, e a grade tem '
          '${grade.bars.length}.';
    }
    return null;
  }
  if (!grade.sections.any((s) => s.label == section)) {
    return 'não há a seção `$section` na grade.';
  }
  return null;
}

/// O `pattern:` do `cues`: o molde da biblioteca, como no `play-chart`. Sem a
/// chave, é erro (o `cues` precisa do que o aluno toca). `null` com erro.
CompingPattern? _cuesPattern(
  Fields f,
  FollowMode mode,
  String time,
  FileIssues issues,
) {
  if (!f.has('pattern')) {
    issues.error(
      f.lineOf('mode'),
      '`mode: ${mode.wire}` pede `pattern`, o molde que o aluno segue (como '
      '`pattern: straight-beat`).',
    );
    return null;
  }
  final pattern = _patternOf(f, issues);
  if (pattern != null && pattern.time != null && pattern.time != time) {
    issues.error(
      f.lineOf('pattern'),
      'o molde `${pattern.name}` é de ${pattern.time}, e a grade é de $time.',
    );
    return null;
  }
  return pattern;
}

/// Os sinais do `cues`, em ordem; o padrão são `again`, `next` e `end`. Confere
/// o que cada um pede da grade: `bridge` a seção `B`, `next`, `back-to-A` e
/// `bridge` mais de uma seção, e `tag` quatro compassos. Sem `end` nem `tag`, a
/// forma não acabaria. `null` com erro.
List<FormSignal>? _followCues(Fields f, ChordChart? grade, FileIssues issues) {
  final raw = f.values['cues'];
  if (raw == null) {
    return const [FormSignal.again, FormSignal.next, FormSignal.end];
  }
  final names = raw is String ? [raw] : [for (final v in raw as List) '$v'];
  final signals = [for (final name in names) _enumOf(FormSignal.values, name)!];
  if (!signals.contains(FormSignal.end) && !signals.contains(FormSignal.tag)) {
    issues.error(
      f.lineOf('cues'),
      '`cues` precisa de `end` ou `tag`, para a forma acabar.',
    );
    return null;
  }
  if (grade == null) return signals;
  var ok = true;
  final sections = grade.sections.length;
  for (final signal in signals) {
    final problem = switch (signal) {
      FormSignal.bridge when !grade.sections.any((s) => s.label == 'B') =>
        '`bridge` vai para a seção `B:`, e a grade não tem.',
      FormSignal.next || FormSignal.backToA || FormSignal.bridge
          when sections < 2 =>
        '`${signal.wire}` pede uma grade com mais de uma seção (`A:`, `B:`).',
      FormSignal.tag when grade.bars.length < 4 =>
        '`tag` volta quatro compassos antes do fim, e a grade tem menos.',
      _ => null,
    };
    if (problem != null) {
      issues.error(f.lineOf('cues'), problem);
      ok = false;
    }
  }
  return ok ? signals : null;
}

/// `backing:` do `play-chart` (EX12) e do `target-notes` (EX18): `drums` (só a
/// bateria, sem baixo) ou o mapa `{style, drums, bass, volume, intro}`. Sem
/// `style:`, é [defaultStyle] (o do molde, no `play-chart`). `null` sem
/// `backing:` ou com erro (o erro já saiu).
BackingSpec? _backingOf(
  Fields f,
  BackingStyle defaultStyle,
  String? time,
  FileIssues issues,
) {
  final raw = f.values['backing'];
  if (raw == null) return null;
  final map = raw is Fields ? raw : null;
  final style = _backingStyleOf(map, defaultStyle, issues);
  if (style == null) return null;
  if (time != null && style.time != time) {
    issues.error(
      f.lineOf('backing'),
      'o estilo `${style.name}` é de ${style.time}, e a grade é de $time.',
    );
    return null;
  }
  // Só com o texto `drums` o baixo é desligado; com o mapa, é a 5ª.
  final bass = BackingBass.values.firstWhere(
    (b) =>
        b.wire ==
        (map?.get<String>('bass') ?? (map == null ? 'none' : 'root-fifth')),
  );
  if (bass == BackingBass.walking && time == '3/4') {
    issues.warning(
      map?.lineOf('bass') ?? f.lineOf('backing'),
      'walking em 3/4 soa estranho; use `root`.',
    );
  }
  return BackingSpec(
    style: style,
    drums: map?.get<bool>('drums') ?? true,
    bass: bass,
    volume: map?.get<int>('volume') ?? 70,
    intro: map?.get<int>('intro') ?? 1,
  );
}

/// O estilo da base: o `style:` do mapa (um nome da tabela), ou o padrão do
/// compasso. `null`, com o erro dado, se o nome não está na tabela.
BackingStyle? _backingStyleOf(
  Fields? map,
  BackingStyle defaultStyle,
  FileIssues issues,
) {
  final name = map?.get<String>('style');
  if (name == null) return defaultStyle;
  final named = backingStyleNamed(name);
  if (named != null) return named;
  final hint = suggestFor(name, backingStyleNames);
  issues.error(
    map!.lineOf('style'),
    'não há o estilo `$name` na tabela de estilos'
    '${hint != null ? ' — você quis dizer `$hint`?' : ''}.',
  );
  return null;
}

/// O `pattern:` do `play-chart`: o nome de um padrão da biblioteca, ou o molde
/// escrito. `null` se algo está errado (o erro já saiu).
CompingPattern? _patternOf(Fields f, FileIssues issues) {
  final raw = f.values['pattern'];
  if (raw == 'any') return kAnyCompingPattern;
  if (raw is String) {
    final pattern = compingPatternNamed(raw);
    if (pattern != null) return pattern;
    final hint = suggestFor(raw, compingPatternNames);
    issues.error(
      f.lineOf('pattern'),
      'não há o padrão `$raw` na biblioteca'
      '${hint != null ? ' — você quis dizer `$hint`?' : ''}.',
    );
    return null;
  }
  final map = raw as Fields?;
  if (map == null) return null;
  return _writtenPattern(map, issues);
}

/// O molde escrito (`grid`, `left`, `right`): as duas mãos com o mesmo número
/// de compassos.
CompingPattern? _writtenPattern(Fields map, FileIssues issues) {
  final grid = map.get<int>('grid');
  if (grid == null) return null;
  if (!const {2, 3, 4, 6, 8, 12, 16}.contains(grid)) {
    issues.error(
      map.lineOf('grid'),
      '`grid` aceita 2, 3, 4, 6, 8, 12 ou 16 partes por compasso (recebi '
      '$grid).',
    );
    return null;
  }
  if (!map.has('left') && !map.has('right')) {
    issues.error(map.blockLine, 'o molde precisa de `left` ou de `right`.');
    return null;
  }
  final rests = List.filled(grid, '.').join(' ');
  final left = map.get<String>('left') ?? rests;
  final right = map.get<String>('right') ?? rests;
  final leftBars = parseCompingLine(
    left,
    grid: grid,
    error: (m) => issues.error(map.lineOf('left'), '`left`: $m.'),
  );
  final rightBars = parseCompingLine(
    right,
    grid: grid,
    error: (m) => issues.error(map.lineOf('right'), '`right`: $m.'),
  );
  if (leftBars == null || rightBars == null) return null;
  if (leftBars.length != rightBars.length) {
    issues.error(
      map.lineOf('right'),
      '`left` tem ${leftBars.length} compasso(s) e `right` tem '
      '${rightBars.length}: as duas mãos têm de ter o mesmo.',
    );
    return null;
  }
  return CompingPattern(
    name: 'molde',
    grid: grid,
    left: left,
    right: right,
    time: null,
  );
}

/// `listen-chord` (EX04): a qualidade (com `qualities`, `roots`, `inversion` e
/// `play`) ou casa ou tensão (com `answer: function`, `key` e `degrees`). Cada
/// chave que não vale na forma escolhida é erro, com a linha dela.
ListenChordSpec? _listenChord(Fields f, _Head head, FileIssues issues) {
  final answer =
      _enumOf(ChordAnswerKind.values, f.get<String>('answer')) ??
      ChordAnswerKind.quality;
  final isFunction = answer == ChordAnswerKind.function;
  var ok = _checkNotHere(f, issues, answer, isFunction);
  final count = f.get<int>('count') ?? 10;

  var qualities = <String>[];
  NotesSpec? roots;
  if (!isFunction) {
    final read = _qualitiesOf(f, issues, head.line);
    qualities = read.qualities;
    if (!read.ok) ok = false;
    final rootRead = _rootsOf(f, issues, count);
    roots = rootRead.roots;
    if (!rootRead.ok) ok = false;
  }

  var degrees = <String>[];
  if (isFunction) {
    final read = _degreesOf(f, issues);
    degrees = read.degrees;
    if (!read.ok) ok = false;
  }
  if (!ok) return null;
  return ListenChordSpec(
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    answer: answer,
    count: count,
    play: _enumOf(ChordPlay.values, f.get<String>('play')) ?? ChordPlay.block,
    inversion:
        _enumOf(ChordInversionChoice.values, f.get<String>('inversion')) ??
        ChordInversionChoice.root,
    key: f.get<String>('key') ?? 'C',
    qualities: qualities,
    roots: roots,
    degrees: degrees,
  );
}

/// As chaves que não valem com a [answer]: as de uma resposta por função (grau)
/// não valem com a de qualidade, e o contrário. `false` (com o erro) se alguma
/// está escrita.
bool _checkNotHere(
  Fields f,
  FileIssues issues,
  ChordAnswerKind answer,
  bool isFunction,
) {
  var ok = true;
  final notHere = isFunction
      ? const ['qualities', 'roots', 'play', 'inversion']
      : const ['key', 'degrees'];
  for (final name in notHere) {
    if (f.has(name)) {
      issues.error(
        f.lineOf(name),
        '`$name` não vale com `answer: ${answer.wire}`.',
      );
      ok = false;
    }
  }
  return ok;
}

/// As qualidades que os botões mostram (`qualities:`): obrigatórias na resposta
/// por qualidade, conhecidas e sem repetição. `ok` diz se presta.
({List<String> qualities, bool ok}) _qualitiesOf(
  Fields f,
  FileIssues issues,
  int line,
) {
  var ok = true;
  var qualities = <String>[];
  if (f.has('qualities')) {
    qualities = f.get<List<Object>>('qualities')!.cast<String>();
    for (final (i, quality) in qualities.indexed) {
      if (!kChordQualities.containsKey(quality)) {
        final hint = suggestFor(quality, kChordQualities.keys);
        issues.error(
          _itemLine(f, 'qualities', i),
          'qualidade `$quality` desconhecida'
          '${hint != null ? ' — você quis dizer `$hint`?' : ''} '
          '(use ${kChordQualities.keys.join(', ')}).',
        );
        ok = false;
      }
    }
    if (qualities.toSet().length != qualities.length) {
      issues.error(f.lineOf('qualities'), '`qualities` repete uma qualidade.');
      ok = false;
    }
  } else {
    issues.error(
      line,
      '`answer: quality` pede `qualities`: as qualidades que os botões mostram.',
    );
    ok = false;
  }
  return (qualities: qualities, ok: ok);
}

/// As raízes (`roots:`): uma lista de notas, ou o sorteio (com o [count] da
/// lição) quando não há `roots:`. `ok` diz se presta.
({NotesSpec? roots, bool ok}) _rootsOf(Fields f, FileIssues issues, int count) {
  if (!f.has('roots')) {
    return (
      roots: RandomNotes(
        range: NoteRange(Pitch.parse('C3'), Pitch.parse('G4')),
        count: count,
      ),
      ok: true,
    );
  }
  var ok = true;
  final raw = f.values['roots'];
  if (raw is Fields && raw.has('count')) {
    issues.error(
      raw.lineOf('count'),
      '`count` do sorteio de `roots` não vale: use o `count` da lição.',
    );
    ok = false;
  }
  if (raw is List && f.has('count')) {
    issues.error(
      f.lineOf('count'),
      '`count` não vale com `roots` em lista: uma pergunta por nota.',
    );
    ok = false;
  }
  final roots = _notes(
    f,
    issues,
    _NotesRule(defaultCount: count, key: 'roots'),
  );
  if (roots == null) ok = false;
  return (roots: roots, ok: ok);
}

/// Os graus (`degrees:`) de uma resposta por função: cada um tem que ser um
/// grau, e um grau de casa ou de tensão. `ok` diz se presta.
({List<String> degrees, bool ok}) _degreesOf(Fields f, FileIssues issues) {
  var ok = true;
  final degrees =
      f.get<List<Object>>('degrees')?.cast<String>() ??
      const ['I', 'IV', 'V', 'vi'];
  for (final (i, text) in degrees.indexed) {
    String? detail;
    final degree = ChordDegree.parse(text, error: (m) => detail = m);
    if (degree == null) {
      issues.error(
        _itemLine(f, 'degrees', i),
        '`$text` não é um grau: ${detail ?? 'não entendi'}.',
      );
      ok = false;
    } else if (degree.harmonicFunction == null) {
      issues.error(
        _itemLine(f, 'degrees', i),
        '`$text` não é casa nem tensão: use I, ii, iii, IV ou vi (casa), '
        'ou V, V7, vii° ou V7/x (tensão).',
      );
      ok = false;
    }
  }
  return (degrees: degrees, ok: ok);
}

/// As cifras de `chords:` já lidas e conferidas, com um [ChordSymbol] de
/// amostra por cifra (a do sorteio tem a raiz em dó), para as regras de
/// inversão e de molde.
typedef _Chords = ({ChordsSpec spec, List<ChordSymbol> samples});

/// `chords:` do `play-chord`: a lista fixa ou o sorteio. `null` se alguma
/// cifra, qualidade ou grau está errada (o erro já foi dado).
_Chords? _chords(Fields f, FileIssues issues) {
  final raw = f.values['chords'];
  if (raw is List) return _fixedChords(f, raw.cast<String>(), issues);
  return _chordsMap(raw as Fields, issues);
}

/// A lista fixa de cifras: cada uma tem de ler-se.
_Chords? _fixedChords(Fields f, List<String> symbols, FileIssues issues) {
  final samples = <ChordSymbol>[];
  var ok = true;
  for (final (i, text) in symbols.indexed) {
    String? detail;
    final symbol = ChordSymbol.parse(text, error: (m) => detail = m);
    if (symbol == null) {
      issues.error(
        _itemLine(f, 'chords', i),
        '`$text` não é uma cifra: ${detail ?? 'não entendi'}.',
      );
      ok = false;
    } else {
      samples.add(symbol);
    }
  }
  return ok ? (spec: FixedChords(symbols), samples: samples) : null;
}

/// O sorteio de `chords`: `qualities` (com `roots`) ou `degrees`, e não os dois.
_Chords? _chordsMap(Fields map, FileIssues issues) {
  final qualities = map.get<List<Object>>('qualities')?.cast<String>();
  final degrees = map.get<List<Object>>('degrees')?.cast<String>();
  if ((qualities == null) == (degrees == null)) {
    issues.error(
      map.lineOf('chords'),
      qualities == null
          ? 'falta `qualities` ou `degrees` em `chords`.'
          : 'use `qualities` **ou** `degrees`, não os dois.',
    );
    return null;
  }
  final qualitySamples = qualities == null
      ? const <ChordSymbol>[]
      : _qualitySamples(map, qualities, issues);
  final degreeSamples = degrees == null
      ? const <ChordSymbol>[]
      : _degreeSamples(map, degrees, issues);
  if (qualitySamples == null || degreeSamples == null) return null;
  final samples = [...qualitySamples, ...degreeSamples];

  final count = map.get<int>('count') ?? (qualities != null ? 10 : 1);
  final sequence = map.get<String>('sequence') ?? 'random';
  final key = map.get<String>('key') ?? 'C';
  if (qualities == null) {
    return (
      spec: DegreeChords(
        degrees: degrees!,
        count: count,
        sequence: sequence,
        key: key,
      ),
      samples: samples,
    );
  }
  return (
    spec: _randomChords(map, qualities, (
      count: count,
      sequence: sequence,
      key: key,
    )),
    samples: samples,
  );
}

/// O sorteio por qualidades; `roots` diz as raízes (`random`, `white` ou uma
/// lista de notas).
RandomChords _randomChords(
  Fields map,
  List<String> qualities,
  ({int count, String sequence, String key}) how,
) {
  final rawRoots = map.values['roots'];
  final roots = switch (rawRoots) {
    List() => rawRoots.cast<String>(),
    String() when rawRoots != 'random' && rawRoots != 'white' => [rawRoots],
    _ => null,
  };
  return RandomChords(
    qualities: qualities,
    count: how.count,
    sequence: how.sequence,
    roots: roots,
    whiteOnly: rawRoots == 'white',
    key: how.key,
  );
}

/// As cifras de exemplo das qualidades; `null` se alguma não existe.
List<ChordSymbol>? _qualitySamples(
  Fields map,
  List<String> qualities,
  FileIssues issues,
) {
  final samples = <ChordSymbol>[];
  var ok = true;
  for (final (i, quality) in qualities.indexed) {
    final suffix = kChordQualities[quality];
    if (suffix == null) {
      final hint = suggestFor(quality, kChordQualities.keys);
      issues.error(
        _itemLine(map, 'qualities', i),
        'qualidade `$quality` desconhecida'
        '${hint != null ? ' — você quis dizer `$hint`?' : ''} '
        '(use ${kChordQualities.keys.join(', ')}).',
      );
      ok = false;
    } else {
      samples.add(ChordSymbol.parse('C$suffix')!);
    }
  }
  return ok ? samples : null;
}

/// Os graus de exemplo (na tonalidade de dó); `null` se algum não se lê.
List<ChordSymbol>? _degreeSamples(
  Fields map,
  List<String> degrees,
  FileIssues issues,
) {
  const dOfC = KeySpec(tonic: 0, minor: false, spelling: 'C');
  final samples = <ChordSymbol>[];
  var ok = true;
  for (final (i, text) in degrees.indexed) {
    String? detail;
    final degree = ChordDegree.parse(text, error: (m) => detail = m);
    if (degree == null) {
      issues.error(
        _itemLine(map, 'degrees', i),
        '`$text` não é um grau: ${detail ?? 'não entendi'}.',
      );
      ok = false;
    } else {
      samples.add(degree.inKey(dOfC));
    }
  }
  return ok ? samples : null;
}

/// A linha do item [i] da lista [key] de [f], ou a da própria chave.
int _itemLine(Fields f, String key, int i) =>
    f.itemLines[key]?[i] ?? f.lineOf(key);

/// Um passo do treino de leitura, `1a` a `100d`: o nível e o subnível.
final _stepPattern = RegExp(r'^(100|[1-9][0-9]?)([a-d])$');

/// `rhythm` (EX13): o sorteio (`figures`), o ABC (`abc`), ou um groove ou
/// moldes escritos (`groove`, ou `right` com `left`), com uma mão ou duas
/// (`hands`, e a nota que as separa, `split`). Os erros que cruzam chaves saem
/// aqui, cada um com a linha da chave que está errada.
RhythmSpec? _rhythm(Fields f, _Head head, FileIssues issues) {
  final r = _RhythmReader(f, issues);
  r.checkSource();
  r.checkGrooveTime();
  final figures = r.figures;
  if (r.abc == null &&
      figures != null &&
      !_figuresFit(figures, r.effective, f, issues)) {
    r.ok = false;
  }
  final hands = r.checkHands();
  r.checkSplit(hands);
  r.checkMolds();
  final measures = r.checkMeasures();
  r.checkCells();
  if (!r.ok) return null;
  return RhythmSpec(
    click: f.get<ClickPlan>('click'),
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    time: r.effective,
    bpm: f.get<int>('bpm') ?? 80,
    note: f.get<Pitch>('note') ?? Pitch.parse('C4'),
    figures: figures,
    measures: measures,
    abc: r.abc,
    hands: hands,
    split: f.get<Pitch>('split') ?? Pitch.parse('C4'),
    groove: r.groove,
    right: r.right,
    left: r.left,
    cells: r.cells,
    count: f.get<int>('count') ?? 1,
    showName: f.get<String>('show') == 'name',
    swing: _swingOf(f),
    swingAuto: _swingAutoOf(f),
  );
}

/// A leitura de um exercício de ritmo, parte a parte: a fonte (o sorteio, o
/// `abc` escrito, o groove ou o molde), o compasso, as mãos, os moldes e os
/// compassos. Cada parte anota os erros (com a linha da chave) e marca [ok] se
/// algo não presta.
class _RhythmReader {
  _RhythmReader(this.f, this.issues)
    : abc = f.get<String>('abc'),
      time = f.get<String>('time'),
      groove = _grooveNamed(f),
      cells = f.get<String>('cells') {
    molde = groove != null || f.has('right') || cells != null;
    effective = time ?? groove?.time ?? '4/4';
    figures = molde ? null : f.get<List<Object>>('figures')?.cast<Figure>();
  }

  final Fields f;
  final FileIssues issues;
  final String? abc;
  final String? time;
  final RhythmGroove? groove;
  final String? cells;
  late final bool molde;

  /// O compasso do exercício: o do groove (que ele tem de repetir), ou 4/4.
  late final String effective;
  late final List<Figure>? figures;
  var ok = true;
  List<List<RhythmSymbol>>? right;
  List<List<RhythmSymbol>>? left;

  static RhythmGroove? _grooveNamed(Fields f) {
    final grooveName = f.get<String>('groove');
    return grooveName == null ? null : rhythmGrooveNamed(grooveName);
  }

  /// A fonte: o groove e o molde não valem com as chaves do sorteio nem com o
  /// `abc`; o `abc` não vale com as do sorteio; e sem nenhuma fonte, é erro.
  void checkSource() {
    if (f.has('groove') && (f.has('right') || f.has('left'))) {
      issues.error(
        f.lineOf('groove'),
        '`groove` não vale com `right` e `left`: o groove já traz os moldes.',
      );
      ok = false;
    }
    if (cells != null && (f.has('groove') || f.has('right') || f.has('left'))) {
      issues.error(
        f.lineOf('cells'),
        '`cells` não vale com `groove`, `right` ou `left`: as células já trazem '
        'o molde da mão direita.',
      );
      ok = false;
    }
    if (molde) {
      _checkMoldeSource();
    } else if (abc != null) {
      _checkAbcSource();
    } else if (!f.has('figures') && !f.has('left')) {
      issues.error(
        f.blockLine,
        'informe `figures` (ritmo sorteado), `abc` (ritmo escrito), `groove` ou '
        '`right` (molde).',
      );
      ok = false;
    }
  }

  void _checkMoldeSource() {
    for (final key in ['figures', 'abc']) {
      if (f.has(key)) {
        issues.error(
          f.lineOf(key),
          '`$key` não vale com `groove` ou `right`: o ritmo é o molde.',
        );
        ok = false;
      }
    }
    if (f.has('note')) {
      issues.error(
        f.lineOf('note'),
        '`note` só vale no sorteio, com `figures`.',
      );
      ok = false;
    }
  }

  void _checkAbcSource() {
    for (final key in ['figures', 'measures', 'note']) {
      if (f.has(key)) {
        issues.error(
          f.lineOf(key),
          '`$key` só vale no sorteio; com `abc` o ritmo é o que está escrito.',
        );
        ok = false;
      }
    }
    if (time != null && abcIsComplete(abc!)) {
      issues.error(
        f.lineOf('time'),
        'um `abc` com `X:` já traz o cabeçalho: tire `time`.',
      );
      ok = false;
    }
  }

  /// O compasso do groove tem que ser o que o exercício pede.
  void checkGrooveTime() {
    final groove = this.groove;
    if (groove != null && time != null && time != groove.time) {
      issues.error(
        f.lineOf('time'),
        'o groove `${groove.name}` é de ${groove.time}, e o exercício é de '
        '$time.',
      );
      ok = false;
    }
    if (cells != null && time != null && time != '4/4') {
      issues.error(
        f.lineOf('time'),
        'as células são de 4/4, e o exercício é de $time: tire `time`.',
      );
      ok = false;
    }
  }

  /// As mãos: o groove diz as que toca; sem groove, duas mãos são as que têm
  /// `left:`, e `hands: two` sem `left:` é erro. Devolve quantas são.
  int checkHands() {
    final handsName = f.get<String>('hands');
    final groove = this.groove;
    if (cells != null) {
      if (handsName == 'two') {
        issues.error(
          f.lineOf('hands'),
          '`cells` toca só a mão direita: tire `hands: two`.',
        );
        ok = false;
      }
      return 1;
    }
    if (groove != null) {
      if (handsName == 'one' && groove.hands == 2) {
        issues.error(
          f.lineOf('hands'),
          'o groove `${groove.name}` toca as duas mãos: tire `hands:`.',
        );
        ok = false;
      }
      if (handsName == 'two' && groove.hands == 1) {
        issues.error(
          f.lineOf('hands'),
          'o groove `${groove.name}` toca só a mão direita: tire `hands: two`.',
        );
        ok = false;
      }
      return groove.hands;
    }
    final twoHands = f.has('left');
    if (handsName == 'two' && !twoHands) {
      issues.error(
        f.lineOf('hands'),
        '`hands: two` pede `left:` ou um `groove` de duas mãos.',
      );
      ok = false;
    }
    if (handsName == 'one' && twoHands) {
      issues.error(f.lineOf('hands'), '`left:` não vale com `hands: one`.');
      ok = false;
    }
    return twoHands ? 2 : 1;
  }

  /// `split` só vale com duas mãos.
  void checkSplit(int hands) {
    if (f.has('split') && hands != 2) {
      issues.error(
        f.lineOf('split'),
        '`split` só vale com duas mãos (`hands: two`, ou um `groove` de duas '
        'mãos).',
      );
      ok = false;
    }
  }

  /// Os moldes: os do groove, ou os escritos (`right`, e `left` se tiver).
  void checkMolds() {
    final groove = this.groove;
    if (groove != null) {
      right = groove.rightBars;
      left = groove.left == null ? null : groove.leftBars;
    } else if (f.has('right')) {
      right = _moldeOf(f, 'right', effective, issues);
      if (f.has('left')) left = _moldeOf(f, 'left', effective, issues);
      if (right == null || (f.has('left') && left == null)) ok = false;
    } else if (f.has('left')) {
      issues.error(
        f.lineOf('left'),
        '`left` pede `right`: os dois moldes vêm juntos.',
      );
      ok = false;
    }
    final rightBars = right;
    final leftBars = left;
    if (rightBars != null &&
        leftBars != null &&
        rightBars.length != leftBars.length) {
      issues.error(
        f.lineOf('left'),
        '`left` tem ${leftBars.length} compasso(s) e `right` tem '
        '${rightBars.length}: as duas mãos têm de ter o mesmo número de '
        'compassos.',
      );
      ok = false;
    }
  }

  /// `measures` conta os compassos do exercício (4 por padrão), e o molde se
  /// repete até fechá-los: tem de ser múltiplo dos compassos do molde.
  int? checkMeasures() {
    var measures = figures == null ? null : (f.get<int>('measures') ?? 4);
    if (cells != null) {
      if (f.has('measures')) {
        issues.error(
          f.lineOf('measures'),
          '`measures` não vale com `cells`: use `count` (quantas células '
          'sorteadas; cada uma tem 2 compassos).',
        );
        ok = false;
      }
      return null;
    }
    final right = this.right;
    if (right != null) {
      final bars = right.length;
      final given = f.get<int>('measures');
      final count = given ?? 4;
      measures = count;
      if (count % bars != 0) {
        issues.error(
          given != null
              ? f.lineOf('measures')
              : (groove != null ? f.lineOf('groove') : f.lineOf('right')),
          given != null
              ? '`measures` precisa ser múltiplo de $bars, o número de compassos '
                    'do molde (recebi $count).'
              : 'o molde tem $bars compasso(s), e `measures` (padrão 4) não é '
                    'múltiplo disso: escreva `measures:`.',
        );
        ok = false;
      }
    }
    return measures;
  }

  /// As regras de `count` e `show: name` das células (JZ26).
  void checkCells() {
    if (f.has('count') && cells == null) {
      issues.error(
        f.lineOf('count'),
        '`count` só vale com `cells`: é quantas células são sorteadas.',
      );
      ok = false;
    }
    if (f.get<String>('show') == 'name' && cells == null) {
      issues.error(
        f.lineOf('show'),
        '`show: name` pede `cells`: o nome é o da célula sorteada.',
      );
      ok = false;
    }
  }
}

/// Lê o molde escrito na chave [key] (`right` ou `left`) no compasso [time].
/// O erro vai para a linha da chave, com o nome dela na frente.
List<List<RhythmSymbol>>? _moldeOf(
  Fields f,
  String key,
  String time,
  FileIssues issues,
) => parseRhythmMolde(
  f.get<String>(key)!,
  time: time,
  error: (message) => issues.error(f.lineOf(key), '`$key`: $message.'),
);

/// `listen-groove` (EX13): os grooves que os botões mostram (dois ou mais, com
/// os nomes do vocabulário; um nome que não existe tem sugestão) e as
/// perguntas.
ListenGrooveSpec? _listenGroove(Fields f, _Head head, FileIssues issues) {
  final id = head.id;
  final title = head.title;
  final line = head.line;
  final pass = head.pass;
  final names = f.get<List<Object>>('grooves')!.cast<String>();
  final wires = [for (final groove in ListenGroove.values) groove.wire];
  var ok = true;
  final grooves = <ListenGroove>[];
  for (final (i, name) in names.indexed) {
    final groove = ListenGroove.values.where((g) => g.wire == name).firstOrNull;
    if (groove == null) {
      final hint = suggestFor(name, wires);
      issues.error(
        _itemLine(f, 'grooves', i),
        'groove `$name` desconhecido'
        '${hint != null ? ' — você quis dizer `$hint`?' : ''} '
        '(use ${wires.join(', ')}).',
      );
      ok = false;
    } else {
      grooves.add(groove);
    }
  }
  if (grooves.toSet().length != grooves.length) {
    issues.error(f.lineOf('grooves'), '`grooves` repete um groove.');
    ok = false;
  }
  if (!ok) return null;
  return ListenGrooveSpec(
    id: id,
    title: title,
    pass: _pass(pass),
    line: line,
    grooves: grooves,
    count: f.get<int>('count') ?? 8,
  );
}

/// `listen-progression` (EX15): as progressões (um nome da biblioteca ou uma
/// grade escrita, de até 8 acordes, sem graus repetidos), a resposta, o tom, a
/// base e o andamento. Com `choice`, são duas ou mais. O nome da biblioteca sai
/// da grade dela, para o app ter só grades.
ListenProgressionSpec? _listenProgression(
  Fields f,
  _Head head,
  FileIssues issues,
) {
  final answer = _choice(
    f,
    'answer',
    ProgressionAnswer.values,
    ProgressionAnswer.choice,
  );
  final given = f.get<List<Object>>('progressions')!.cast<String>();
  final countOk = _progressionCountOk(f, answer, given.length, issues);
  final charts = _progressionCharts(f, given, issues);
  final style = _progressionStyle(f, issues);
  if (!countOk || charts == null || !style.ok) return null;
  return _progressionSpec(f, head, (
    answer: answer,
    charts: charts,
    style: style.style,
  ));
}

/// O que `listen-progression` já conferiu e o spec leva.
typedef _ProgressionParts = ({
  ProgressionAnswer answer,
  List<String> charts,
  BackingStyle? style,
});

ListenProgressionSpec _progressionSpec(
  Fields f,
  _Head head,
  _ProgressionParts p,
) {
  return ListenProgressionSpec(
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    answer: p.answer,
    progressions: p.charts,
    key: f.get<String>('key') ?? 'C',
    style: p.style,
    bpm: f.get<int>('bpm') ?? 90,
    count: f.get<int>('count') ?? 8,
  );
}

/// Com `answer: choice` são precisas duas ou mais progressões: os botões
/// escolhem entre elas.
bool _progressionCountOk(
  Fields f,
  ProgressionAnswer answer,
  int count,
  FileIssues issues,
) {
  if (answer != ProgressionAnswer.choice || count >= 2) return true;
  issues.error(
    f.lineOf('progressions'),
    '`answer: choice` pede duas ou mais progressões: os botões escolhem entre '
    'elas.',
  );
  return false;
}

/// As progressões escritas, na ordem; `null` se alguma não vale.
List<String>? _progressionCharts(
  Fields f,
  List<String> given,
  FileIssues issues,
) {
  final charts = <String>[];
  final spelled = <String>{};
  var ok = true;
  for (final (i, text) in given.indexed) {
    final chart = _progressionChart(
      text,
      _itemLine(f, 'progressions', i),
      spelled,
      issues,
    );
    if (chart == null) {
      ok = false;
    } else {
      charts.add(chart);
    }
  }
  return ok ? charts : null;
}

/// Uma progressão: a da biblioteca ou a grade escrita, com até 8 acordes e
/// sem os graus de uma anterior ([spelled]). `null`, com o erro, se não vale.
String? _progressionChart(
  String text,
  int line,
  Set<String> spelled,
  FileIssues issues,
) {
  final chart = progressionNamed(text)?.chart ?? text;
  String? detail;
  final bars = parseProgression(chart, error: (m) => detail = m);
  if (bars == null) {
    final hint = suggestFor(text, [for (final p in kProgressions) p.name]);
    issues.error(
      line,
      '`$text` não é uma progressão da biblioteca'
      '${hint != null ? ' — você quis dizer `$hint`?' : ''}, nem uma grade '
      'escrita${detail != null ? ' ($detail)' : ''}: escreva os graus '
      'separados por espaço e os compassos por `|`, como `I | vi | ii V | I`.',
    );
    return null;
  }
  final chords = bars.fold<int>(0, (sum, bar) => sum + bar.length);
  if (chords > 8) {
    issues.error(
      line,
      '`$text` tem $chords acordes: o máximo é 8 (é longo demais para o '
      'ouvido).',
    );
    return null;
  }
  final degrees = [
    for (final bar in bars)
      for (final degree in bar) degree.label,
  ].join(' ');
  if (!spelled.add(degrees)) {
    issues.error(
      line,
      '`$text` tem os mesmos graus de uma progressão anterior.',
    );
    return null;
  }
  return chart;
}

/// O estilo da base (`style`; `block` é só a melodia, sem base). Só vale em
/// 4/4: [ok] é falso se o estilo é de outro compasso.
({BackingStyle? style, bool ok}) _progressionStyle(
  Fields f,
  FileIssues issues,
) {
  final styleName = f.get<String>('style') ?? 'block';
  if (styleName == 'block') return (style: null, ok: true);
  final style = backingStyleNamed(styleName);
  if (style != null && style.time != '4/4') {
    issues.error(
      f.lineOf('style'),
      'o estilo `${style.name}` é de ${style.time}, e a progressão é em 4/4.',
    );
    return (style: style, ok: false);
  }
  return (style: style, ok: true);
}

/// `harmonize` (EX16): o modo, a melodia (`step` gerada ou `file` do autor), os
/// graus que o acorde pode ser, onde ele troca e o molde. O que depende da nota
/// (se um acorde cabe no compasso, a fórmula da melodia) é do app, que lê a
/// melodia. `null` com erro (o erro já saiu).
HarmonizeSpec? _harmonize(Fields f, _Head head, FileIssues issues) {
  final modeRead = _harmonizeMode(f, issues);
  var ok = modeRead.ok;
  final mode = modeRead.mode;
  // Sem `melody:` a leitura da chave já disse o que falta.
  final melodyRead = _harmonizeMelody(f, issues);
  if (melodyRead == null) return null;
  if (!melodyRead.ok) ok = false;
  final melody = melodyRead.melody;
  final chordRead = _harmonizeChords(f, issues);
  if (!chordRead.ok) ok = false;
  final changeRead = _harmonizeChange(f, issues, melody);
  if (!changeRead.ok) ok = false;
  final patternRead = _harmonizePatternOf(f, issues, mode);
  if (!patternRead.ok) ok = false;
  if (!ok) return null;
  return HarmonizeSpec(
    click: f.get<ClickPlan>('click'),
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    mode: mode,
    melody: melody,
    chords: chordRead.chords,
    change: changeRead.change,
    pattern: mode == HarmonizeMode.degrees ? null : patternRead.name,
    bpm: f.get<int>('bpm') ?? 70,
    split: f.get<Pitch>('split') ?? Pitch.parse('C4'),
    count: f.get<int>('count') ?? 1,
  );
}

/// O modo (`mode:`). A rearmonização (nível 6) está no formato, mas ainda não
/// roda; e o `technique` só vale com ela.
({HarmonizeMode mode, bool ok}) _harmonizeMode(Fields f, FileIssues issues) {
  var ok = true;
  final mode =
      _enumOf(HarmonizeMode.values, f.get<String>('mode')) ??
      HarmonizeMode.play;
  if (mode == HarmonizeMode.reharmonize) {
    issues.error(
      f.lineOf('mode'),
      '`mode: reharmonize` ainda não roda: a rearmonização (nível 6) fica '
      'para depois.',
    );
    ok = false;
  }
  if (f.has('technique')) {
    issues.error(
      f.lineOf('technique'),
      '`technique` só vale com `mode: reharmonize`, que ainda não roda.',
    );
    ok = false;
  }
  return (mode: mode, ok: ok);
}

/// A melodia (`melody:`): um passo gerado (com a chave), ou um arquivo. `null`
/// se não há `melody:` ou se ela tem as duas formas (ou nenhuma); `ok` diz se o
/// resto presta.
({MelodySource melody, bool ok})? _harmonizeMelody(
  Fields f,
  FileIssues issues,
) {
  final map = f.values['melody'] as Fields?;
  if (map == null) return null;
  final step = map.get<String>('step');
  final file = map.get<String>('file');
  if ((step == null) == (file == null)) {
    issues.error(
      f.lineOf('melody'),
      '`melody` pede uma das duas formas: `{step, key}` (uma melodia gerada) '
      'ou `{file}` (um `.musicxml` da pasta).',
    );
    return null;
  }
  var ok = true;
  final MelodySource melody;
  if (step != null) {
    if (!_stepPattern.hasMatch(step)) {
      issues.error(
        map.lineOf('step'),
        '`step` `$step` não é um passo da leitura: use `1a` a `100d`.',
      );
      ok = false;
    }
    melody = StepMelody(step: step, key: map.get<String>('key'));
  } else {
    if (map.has('key')) {
      issues.error(
        map.lineOf('key'),
        '`key` não vale com `file`: o tom vem da armadura do arquivo.',
      );
      ok = false;
    }
    melody = FileMelody(file!);
  }
  if (melody is FileMelody && f.has('count')) {
    issues.error(
      f.lineOf('count'),
      '`count` só vale com `step`: a melodia do arquivo é uma só.',
    );
    ok = false;
  }
  return (melody: melody, ok: ok);
}

/// As cifras (`chords:`, os graus romanos). `ok` diz se todas se leem.
({List<String> chords, bool ok}) _harmonizeChords(Fields f, FileIssues issues) {
  var ok = true;
  final chords =
      f.get<List<Object>>('chords')?.cast<String>() ?? const ['I', 'IV', 'V7'];
  for (final (i, text) in chords.indexed) {
    if (ChordDegree.parse(text) == null) {
      issues.error(
        _itemLine(f, 'chords', i),
        '`$text` não é um grau: use romanos, como `I`, `ii`, `V7` ou `V7/vi`.',
      );
      ok = false;
    }
  }
  return (chords: chords, ok: ok);
}

/// A troca de cifra (`change:`): a `marked` pede uma melodia do autor (com as
/// marcas), e a gerada não as tem.
({HarmonizeChange change, bool ok}) _harmonizeChange(
  Fields f,
  FileIssues issues,
  MelodySource melody,
) {
  final change =
      _enumOf(HarmonizeChange.values, f.get<String>('change')) ??
      HarmonizeChange.bar;
  if (change == HarmonizeChange.marked && melody is StepMelody) {
    issues.error(
      f.lineOf('change'),
      '`change: marked` pede uma melodia do autor (`file`): a melodia gerada '
      'não tem marcas de troca.',
    );
    return (change: change, ok: false);
  }
  return (change: change, ok: true);
}

/// O molde (`pattern:`): só vale com `play` e `by-ear` (com `degrees` não há).
/// `block` é o acorde na esquerda nos tempos 1 e 3 (a direita é a melodia; ver
/// o EX16); os outros são os do EX11.
({String name, bool ok}) _harmonizePatternOf(
  Fields f,
  FileIssues issues,
  HarmonizeMode mode,
) {
  var ok = true;
  final pattern = f.get<String>('pattern');
  if (mode == HarmonizeMode.degrees && pattern != null) {
    issues.error(
      f.lineOf('pattern'),
      '`pattern` não vale com `mode: degrees`: o trecho só pede o grau.',
    );
    ok = false;
  }
  final name = pattern ?? 'block';
  if (mode != HarmonizeMode.degrees && !_harmonizePattern(name)) {
    final hint = suggestFor(name, ['block', 'any', ...compingPatternNames]);
    issues.error(
      f.lineOf('pattern'),
      'não há o molde `$name`'
      '${hint != null ? ' — você quis dizer `$hint`?' : ''}.',
    );
    ok = false;
  }
  return (name: name, ok: ok);
}

/// Os moldes que o `harmonize` aceita: `block` (o dele), `any` e os do EX11.
bool _harmonizePattern(String name) =>
    name == 'block' || name == 'any' || compingPatternNamed(name) != null;

/// `play-lead-sheet` (EX17, JZ28): a melodia do `file` (com as cifras), o molde
/// ou o estilo, o que a melodia confere (`melody`), o andamento, o tom da mão, o
/// tom por rodada (`keys`, `cycle`), a base (`backing`) e a ajuda de
/// antecipação. O que depende da partitura (se as cifras se leem, se o estilo
/// cabe nos compassos) é do app. Recusa o que ainda não roda: `abc` e os estilos
/// fora de [LeadStyle.implemented]. `null` com erro (o erro já saiu).
PlayLeadSheetSpec? _playLeadSheet(Fields f, _Head head, FileIssues issues) {
  final sourceOk = _leadSourceRules(f, issues);
  final styleOk = _leadStyleRules(f, issues);
  final keyOk = _keyRules(f, issues);
  final backing = _backingOf(f, backingStyleNamed('swing')!, null, issues);
  final backingOk = !f.has('backing') || backing != null;
  final passOk = _leadPassRules(f, issues);
  if (!sourceOk || !styleOk || !keyOk || !backingOk || !passOk) return null;
  return _leadSheetSpec(f, head, backing: backing);
}

/// A fonte da cifra: o `play-lead-sheet` lê o `.musicxml` (`file`); o `abc`
/// ainda dá erro.
bool _leadSourceRules(Fields f, FileIssues issues) {
  var ok = true;
  if (!f.has('file') && !f.has('abc')) {
    issues.error(
      f.lineOf('file'),
      'o `play-lead-sheet` precisa de `file`: o `.musicxml` com a melodia e as '
      'cifras (`<harmony>`).',
    );
    ok = false;
  }
  if (f.has('abc')) {
    issues.error(
      f.lineOf('abc'),
      '`abc` ainda não roda no `play-lead-sheet`: o zywny só lê as cifras de '
      'um `.musicxml` (use `file`).',
    );
    ok = false;
  }
  return ok;
}

/// `pass: {anticipations: N}` (JZ28): só com `melody: ordered`, que é onde a
/// antecipação tem sentido (a nota que caiu na colcheia anterior ao tempo).
bool _leadPassRules(Fields f, FileIssues issues) {
  final pass = f.get<Fields>('pass');
  if (pass == null || !pass.has('anticipations')) return true;
  if (_choice(f, 'melody', LeadMelody.values, LeadMelody.check) ==
      LeadMelody.ordered) {
    return true;
  }
  issues.error(
    pass.lineOf('anticipations'),
    '`anticipations` no `play-lead-sheet` pede `melody: ordered`: sem a '
    'melodia em ordem não há antecipação a contar.',
  );
  return false;
}

/// O estilo e o molde da mão esquerda: o estilo tem de rodar, e `pattern` não
/// vale com ele.
bool _leadStyleRules(Fields f, FileIssues issues) {
  var ok = true;
  final styleName = f.get<String>('style');
  final style = _enumOf(LeadStyle.values, styleName);
  if (style != null && !LeadStyle.implemented.contains(style)) {
    issues.error(
      f.lineOf('style'),
      '`style: $styleName` ainda não roda: o estilo espera o passo que o traz '
      '(use um molde de `pattern`, ou um dos estilos que rodam: '
      '${[for (final s in LeadStyle.implemented) s.wire].join(', ')}).',
    );
    ok = false;
  }
  if (style != null && f.has('pattern')) {
    issues.error(
      f.lineOf('pattern'),
      '`pattern` não vale com `style`: o estilo é o que a mão esquerda faz.',
    );
    ok = false;
  }
  if (style != null &&
      LeadStyle.blockStyles.contains(style) &&
      f.get<String>('melody') == 'free') {
    issues.error(
      f.lineOf('melody'),
      '`melody: free` não vale com `style: $styleName`: os estilos de bloco '
      'precisam da melodia escrita para pôr o bloco em cada nota. Use '
      '`melody: check` (ou um estilo sem blocos).',
    );
    ok = false;
  }
  final name = f.get<String>('pattern') ?? 'block';
  if (style == null && !_harmonizePattern(name)) {
    final hint = suggestFor(name, ['block', 'any', ...compingPatternNames]);
    issues.error(
      f.lineOf('pattern'),
      'não há o molde `$name`'
      '${hint != null ? ' — você quis dizer `$hint`?' : ''}.',
    );
    ok = false;
  }
  return ok;
}

PlayLeadSheetSpec _leadSheetSpec(Fields f, _Head head, {BackingSpec? backing}) {
  return PlayLeadSheetSpec(
    click: f.get<ClickPlan>('click'),
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    file: f.get<String>('file') ?? '',
    pattern: f.get<String>('pattern') ?? 'block',
    style: _enumOf(LeadStyle.values, f.get<String>('style')),
    melody: _choice(f, 'melody', LeadMelody.values, LeadMelody.check),
    bpm: f.get<int>('bpm') ?? 80,
    swing: _swingOf(f),
    swingAuto: _swingAutoOf(f),
    split: _splitOf(f),
    keys: _keyChoice(f),
    cycle: _enumOf(KeyCycle.values, f.get<String>('cycle')),
    keyStart: _choice(f, 'key-start', KeyStart.values, KeyStart.written),
    backing: backing,
    anticipate: _choice(
      f,
      'anticipate',
      LeadAnticipate.values,
      LeadAnticipate.free,
    ),
  );
}

/// `echo` (EX14): a fonte das notas (`source:`, uma das três formas), a faixa, o
/// tamanho e o andamento das frases, e a conferência (`octave`, `rhythm`, a mão).
/// `null` com erro (o erro já saiu).
EchoSpec? _echo(Fields f, _Head head, FileIssues issues) {
  final src = _echoSourceOf(f, issues);
  if (src == null) return null;
  final mineOk = _echoMineRules(f, src.source, issues);
  final chart = _echoChartOf(f, issues, chordTones: src.chordTones);
  final backing = _echoBacking(f, issues);
  final figures =
      f.get<List<Object>>('figures')?.cast<Figure>() ?? [Figure.quarter];
  final figuresOk = _echoFigures(f, figures, issues);
  final ok =
      src.ok &&
      mineOk &&
      chart.ok &&
      figuresOk &&
      !(f.has('backing') && backing == null);
  final range = src.range;
  if (!ok || range == null) return null;
  return EchoSpec(
    click: f.get<ClickPlan>('click'),
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    source: src.source,
    range: range,
    notes: f.get<int>('notes') ?? 4,
    figures: figures,
    measures: f.get<int>('measures') ?? 1,
    leaps: f.get<int>('leaps') ?? 3,
    start: _choice(f, 'start', EchoStart.values, EchoStart.tonic),
    bpm: f.get<int>('bpm') ?? 80,
    swing: _swingOf(f) ?? 50,
    swingAuto: _swingAutoOf(f),
    count: f.get<int>('count') ?? 8,
    octave: _choice(f, 'octave', EchoOctave.values, EchoOctave.any),
    transpose: _choice(
      f,
      'transpose',
      EchoTranspose.values,
      EchoTranspose.none,
    ),
    rhythm: _choice(f, 'rhythm', EchoRhythm.values, EchoRhythm.loose),
    split: _splitOf(f),
    hand: f.get<String>('hand') == 'left' ? HandChoice.left : HandChoice.right,
    backing: backing,
    chartText: chart.chartText,
    progression: chart.progression,
    progressionBars: chart.progressionBars,
    chartKey: chart.chartKey,
    chartScore: chart.chartScore,
    countFromScore: src.source is EchoScoreSource && !f.has('count'),
    recordOver: f.get<String>('record-over'),
  );
}

/// `source: {mine: true}` e `record-over:` (JZ24): a frase gravada pelo aluno
/// pede a harmonia onde gravar; nas outras fontes `record-over` não vale, e na
/// fonte `mine` a grade escrita, as chaves que sorteiam a frase e `measures`
/// não fazem efeito.
bool _echoMineRules(Fields f, EchoSource source, FileIssues issues) {
  var ok = true;
  if (source is! EchoMineSource) {
    if (f.has('record-over')) {
      issues.error(
        f.lineOf('record-over'),
        '`record-over` só vale com `source: {mine: true}`: nas outras fontes a '
        'frase já vem pronta.',
      );
      ok = false;
    }
    return ok;
  }
  if (!f.has('record-over')) {
    issues.error(
      f.lineOf('source'),
      '`source: {mine: true}` pede `record-over:` (a harmonia sobre a qual a '
      'frase é gravada, como `ii-V-I`).',
    );
    ok = false;
  } else {
    final value = f.get<String>('record-over')!;
    final parseKey = KeySpec.parse(source.key)!;
    if (progressionNamed(value) == null &&
        ChordChart.parse(value, key: parseKey, time: '4/4') == null) {
      final hint = suggestFor(value, [
        for (final progression in kProgressions) progression.name,
      ]);
      issues.error(
        f.lineOf('record-over'),
        'não há a progressão `$value` na biblioteca'
        '${hint != null ? ' — você quis dizer `$hint`?' : ''}, e também não é '
        'uma grade escrita (como `| Dm7 | G7 | Cmaj7 |`).',
      );
      ok = false;
    }
  }
  for (final key in const [
    'chart',
    'notes',
    'figures',
    'leaps',
    'start',
    'measures',
  ]) {
    if (f.has(key)) {
      issues.error(
        f.lineOf(key),
        '`$key` não vale com `source: {mine: true}`: a frase é a que o aluno '
        'grava, sobre a harmonia de `record-over`.',
      );
      ok = false;
    }
  }
  return ok;
}

/// O `echo` não sorteia a semicolcheia nem a tercina.
bool _echoFigures(Fields f, List<Figure> figures, FileIssues issues) {
  final wrong = figures.where((x) => x.isSubdivision).firstOrNull;
  if (wrong == null) return true;
  issues.error(
    f.lineOf('figures'),
    'a figura `${wrong.wire}` só vale no `rhythm` e no `count-beats`.',
  );
  return false;
}

/// O `source:` do `echo`: a fonte (escala, acordes ou frases), a faixa e o que
/// não vale com ela. `null` (o erro já saiu) se não há exatamente uma das três
/// formas; o [ok] diz se o resto presta.
({EchoSource source, NoteRange? range, bool chordTones, bool ok})?
_echoSourceOf(Fields f, FileIssues issues) {
  // Sem `source:` a leitura do campo obrigatório já disse o que falta.
  final map = f.values['source'] as Fields?;
  if (map == null) return null;
  var ok = true;
  final scale = map.get<String>('scale');
  final chordTones = map.get<bool>('chord-tones') ?? false;
  final licks = map.get<String>('licks');
  final score = map.get<String>('score');
  final mine = map.get<bool>('mine') ?? false;
  final forms = [
    scale,
    if (chordTones) 'chord-tones',
    licks,
    score,
    if (mine) 'mine',
  ].nonNulls.length;
  if (forms != 1) {
    issues.error(
      f.lineOf('source'),
      '`source` pede uma das cinco formas: `{scale, key, range}`, '
      '`{chord-tones: true}`, `{licks: <biblioteca>}`, '
      '`{score: <arquivo>, every: 2}` ou `{mine: true}`.',
    );
    return null;
  }
  // Com a partitura e com a frase do aluno, a mão esquerda responde no registro
  // dela, e a direita tem três oitavas: uma frase escrita passa de uma e meia,
  // e em alguns tons não caberia em duas.
  final left = f.get<String>('hand') == 'left';
  final wide = left ? 'A1-B3' : 'C4-C7';
  final rangeText =
      map.get<String>('range') ?? (score == null && !mine ? 'C4-C6' : wide);
  final range = NoteRange.tryParse(rangeText);
  if (range == null) {
    issues.error(
      map.lineOf('range'),
      '`range`: `$rangeText` não é uma faixa de notas, como C4-G5.',
    );
    ok = false;
  }
  if (!_echoScoreKeys(f, map, score, issues)) ok = false;
  // Sem `scale`, o tom é o da grade (ou dó): um `key:` na fonte não faria efeito.
  final EchoSource source;
  if (score != null) {
    final bars = map.get<MeasureRange>('bars');
    final every = map.get<int>('every');
    // Sem uma das duas (ou com as duas) o erro já saiu, e nada se monta.
    if ((bars == null) == (every == null)) return null;
    source = EchoScoreSource(score, bars: bars, every: every);
  } else if (mine) {
    final key = map.get<String>('key') ?? 'C';
    if (KeySpec.parse(key) == null) {
      issues.error(map.lineOf('key'), '`key`: `$key` não é um tom.');
      ok = false;
    }
    source = EchoMineSource(key: key);
  } else if (scale != null) {
    source = EchoScaleSource(
      scale: ScaleKind.values.firstWhere((s) => s.wire == scale),
      key: map.get<String>('key') ?? 'C',
    );
  } else if (chordTones) {
    source = const EchoChordSource();
  } else {
    source = EchoLickSource(licks!);
  }

  if (scale == null && score == null && !mine && map.has('key')) {
    issues.error(
      map.lineOf('key'),
      '`key` só vale com `scale` ou `mine`: com `licks` ou `chord-tones`, o '
      'tom é o da grade (ou dó).',
    );
    ok = false;
  }
  // Com `licks`, a frase vem da biblioteca: estas chaves não fazem efeito.
  if (licks != null && !_lickKeysFit(f, issues)) ok = false;
  return (source: source, range: range, chordTones: chordTones, ok: ok);
}

/// As chaves do `source: {score}` (JZ23): um de `bars` (até quatro compassos) ou
/// `every`, e nada do que sorteia a frase nem da grade escrita (a harmonia é a
/// da partitura). Sem `score`, `bars` e `every` não valem. `false`, com o erro
/// dado.
bool _echoScoreKeys(Fields f, Fields map, String? score, FileIssues issues) {
  var ok = true;
  void refuse(int line, String message) {
    issues.error(line, message);
    ok = false;
  }

  if (score == null) {
    for (final key in const ['bars', 'every']) {
      if (map.has(key)) {
        refuse(map.lineOf(key), '`$key` só vale com `score`.');
      }
    }
    return ok;
  }
  if (map.has('bars') == map.has('every')) {
    refuse(
      f.lineOf('source'),
      '`source: {score}` pede um de `bars` (um trecho, como `1-2`) ou `every` '
      '(uma frase a cada tantos compassos).',
    );
  }
  final bars = map.get<MeasureRange>('bars');
  if (bars != null && bars.to - bars.from >= 4) {
    refuse(
      map.lineOf('bars'),
      '`bars: $bars` tem mais de quatro compassos, o máximo de uma frase.',
    );
  }
  if (map.has('key')) {
    refuse(map.lineOf('key'), '`key` não vale com `score`: o tom é o dela.');
  }
  for (final key in const [
    'notes',
    'figures',
    'leaps',
    'start',
    'measures',
    'chart',
  ]) {
    if (f.has(key)) {
      refuse(
        f.lineOf(key),
        '`$key` não vale com `source: {score}`: a frase e a cifra são as da '
        'partitura.',
      );
    }
  }
  return ok;
}

/// Com `licks`, as chaves da frase (`notes`, `figures`, `leaps`, `start`) não
/// valem: a frase vem da biblioteca. `false` (com o erro) se alguma está escrita.
bool _lickKeysFit(Fields f, FileIssues issues) {
  var ok = true;
  for (final key in ['notes', 'figures', 'leaps', 'start']) {
    if (!f.has(key)) continue;
    issues.error(
      f.lineOf(key),
      '`$key` não vale com `licks`: a frase vem da biblioteca.',
    );
    ok = false;
  }
  return ok;
}

/// A grade do `echo` (`chart:`, o acorde de cada compasso): o texto, ou a
/// progressão da biblioteca, e o tom. `chord-tones` pede a grade.
({
  String? chartText,
  String? progression,
  String chartKey,
  int? progressionBars,
  String? chartScore,
  bool ok,
})
_echoChartOf(Fields f, FileIssues issues, {required bool chordTones}) {
  var ok = true;
  final chart = f.values['chart'];
  final chartMap = chart is Fields ? chart : null;
  final chartText = chartMap == null ? chart as String? : null;
  final progression = chartMap?.get<String>('progression');
  final chartKey = chartMap?.get<String>('key') ?? 'C';
  final chartScore = chartMap?.get<String>('score');
  if (chordTones && chart == null) {
    issues.error(
      f.lineOf('source'),
      '`chord-tones` pede a grade: escreva `chart:` (o acorde de cada compasso).',
    );
    ok = false;
  }
  if (chartMap != null && chartScore != null) {
    if (!_scoreChartRules(f, chartMap, issues)) ok = false;
  } else if (chartMap != null && !_libraryChartRules(f, chartMap, issues)) {
    ok = false;
  } else if (chart != null &&
      !_gradeOf(
        issues: issues,
        reading: (
          text: chartText,
          progression: progression,
          key: chartKey,
          time: '4/4',
          textLine: f.lineOf('chart'),
          progressionLine: chartMap?.lineOf('progression') ?? f.lineOf('chart'),
        ),
      )) {
    ok = false;
  }
  return (
    chartText: chartText,
    progression: progression,
    chartKey: chartKey,
    progressionBars: chartMap?.get<int>('bars'),
    chartScore: chartScore,
    ok: ok,
  );
}

/// O `backing:` do `echo` (EX14): o texto `drums` ou o mapa da base, como no
/// `play-chart`, mas sem molde: sem `style:`, é o `straight`. `null` sem
/// `backing:` ou com erro (o erro já saiu).
BackingSpec? _echoBacking(Fields f, FileIssues issues) {
  final raw = f.values['backing'];
  if (raw == null) return null;
  final map = raw is Fields ? raw : null;
  final name = map?.get<String>('style') ?? 'straight';
  final style = backingStyleNamed(name);
  if (style == null) {
    final hint = suggestFor(name, backingStyleNames);
    issues.error(
      map?.lineOf('style') ?? f.lineOf('backing'),
      'não há o estilo `$name` na tabela de estilos'
      '${hint != null ? ' — você quis dizer `$hint`?' : ''}.',
    );
    return null;
  }
  if (style.time != '4/4') {
    issues.error(
      f.lineOf('backing'),
      'o estilo `${style.name}` é de ${style.time}, e o echo é em 4/4.',
    );
    return null;
  }
  final bass = BackingBass.values.firstWhere(
    (b) =>
        b.wire ==
        (map?.get<String>('bass') ?? (map == null ? 'none' : 'root-fifth')),
  );
  return BackingSpec(
    style: style,
    drums: map?.get<bool>('drums') ?? true,
    bass: bass,
    volume: map?.get<int>('volume') ?? 70,
    intro: map?.get<int>('intro') ?? 1,
  );
}

/// `theory-quiz` (EX21): os tópicos (a rodada divide as perguntas entre eles),
/// os tons, o número de perguntas, a resposta e as qualidades dos acordes. Os
/// erros de combinação saem aqui: o tópico da forma (ainda não roda), o teclado
/// sem tópico de nota ou acorde, o `interval-build` com botões e a qualidade
/// sem tópico de acorde.
TheoryQuizSpec? _theoryQuiz(Fields f, _Head head, FileIssues issues) {
  final topics = _theoryTopics(f, issues);
  final keys = _theoryKeys(f, issues);
  if (topics == null || keys == null) return null;
  final answer = _choice(
    f,
    'answer',
    TheoryAnswer.values,
    TheoryAnswer.buttons,
  );
  final answerOk = _theoryAnswerOk(f, topics, answer, issues);
  final qualitiesOk = _theoryQualitiesOk(f, topics, issues);
  if (!answerOk || !qualitiesOk) return null;
  return TheoryQuizSpec(
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    topics: topics,
    keys: keys,
    count: f.get<int>('count') ?? 10,
    answer: answer,
    qualities: _stringsOf(f.get<Object>('qualities')) ?? const ['M', 'm'],
  );
}

/// `answer: keyboard` pede um tópico de nota ou acorde, e `interval-build` só se
/// responde no teclado.
bool _theoryAnswerOk(
  Fields f,
  List<TheoryTopic> topics,
  TheoryAnswer answer,
  FileIssues issues,
) {
  var ok = true;
  if (answer == TheoryAnswer.keyboard && !topics.any(_answersNote)) {
    issues.error(
      f.lineOf('answer'),
      '`answer: keyboard` pede um tópico de nota ou acorde: '
      '${[for (final topic in TheoryTopic.values)
        if (_answersNote(topic)) '`${topic.wire}`'].join(', ')}.',
    );
    ok = false;
  }
  for (final topic in const [
    TheoryTopic.intervalBuild,
    TheoryTopic.circleRun,
  ]) {
    if (!topics.contains(topic) || answer == TheoryAnswer.keyboard) continue;
    issues.error(
      f.lineOf('answer'),
      '`${topic.wire}` só se responde no teclado: use `answer: keyboard`.',
    );
    ok = false;
  }
  return ok;
}

/// `qualities` só vale com um tópico de acorde, e cada uma é qualidade do
/// formato.
bool _theoryQualitiesOk(Fields f, List<TheoryTopic> topics, FileIssues issues) {
  var ok = true;
  if (f.has('qualities') && !topics.any(_chordTopics)) {
    issues.error(
      f.lineOf('qualities'),
      '`qualities` só vale com `chord-tones` ou `chord-from-staff`.',
    );
    ok = false;
  }
  final qualities = _stringsOf(f.get<Object>('qualities')) ?? const ['M', 'm'];
  for (final quality in qualities) {
    if (kTheoryQualities.contains(quality)) continue;
    issues.error(
      f.lineOf('qualities'),
      '`$quality` não é uma qualidade de acorde do formato: use '
      '${kTheoryQualities.join(', ')}.',
    );
    ok = false;
  }
  return ok;
}

/// Os tópicos do `theory-quiz`, na ordem do autor. O da forma ainda não roda.
List<TheoryTopic>? _theoryTopics(Fields f, FileIssues issues) {
  final names = _stringsOf(f.get<Object>('topics'));
  if (names == null) return null;
  // O leitor do campo já recusou os nomes que não existem.
  final topics = [for (final name in names) _enumOf(TheoryTopic.values, name)!];
  if (topics.contains(TheoryTopic.formTemplate)) {
    issues.error(
      f.lineOf('topics'),
      '`form-template` ainda não roda: a forma e o modelo harmônico são texto '
      'das lições, fora do `theory-quiz`.',
    );
    return null;
  }
  return topics;
}

/// As tônicas do `theory-quiz`: `all` são os 12 tons; uma lista traz só a
/// tônica, sem `m` (o modo vem do tópico); o padrão é `[C, G, F]`.
List<String>? _theoryKeys(Fields f, FileIssues issues) {
  final raw = f.get<Object>('keys');
  if (raw == null) return const ['C', 'G', 'F'];
  if (raw == 'all') return kTheoryAllKeys;
  if (raw is! List<Object>) {
    issues.error(
      f.lineOf('keys'),
      '`keys: random` não vale no `theory-quiz`: use `all` ou uma lista de tônicas.',
    );
    return null;
  }
  final names = raw.cast<String>();
  for (final name in names) {
    if (name.endsWith('m')) {
      issues.error(
        f.lineOf('keys'),
        '`$name` é um tom menor: escreva só a tônica (como `A` para Lá menor). '
        'O modo vem do tópico.',
      );
      return null;
    }
  }
  return names;
}

/// Um texto ou uma lista de textos, como lista; `null` se a chave não está.
List<String>? _stringsOf(Object? value) => switch (value) {
  null => null,
  final String text => [text],
  final List<Object> items => items.cast<String>(),
  _ => null,
};

/// Os tópicos que respondem com nota (o teclado vale neles).
bool _answersNote(TheoryTopic topic) => switch (topic) {
  TheoryTopic.scaleDegree ||
  TheoryTopic.intervalBuild ||
  TheoryTopic.chordTones ||
  TheoryTopic.blackKeyCount ||
  TheoryTopic.circleRun ||
  TheoryTopic.voicingNote ||
  TheoryTopic.melodicShortcut ||
  TheoryTopic.tritone ||
  TheoryTopic.secondaryDominant ||
  TheoryTopic.diminishedAsDominant ||
  TheoryTopic.upperTriad => true,
  _ => false,
};

/// Os tópicos que pedem uma qualidade de acorde (`qualities:`).
bool _chordTopics(TheoryTopic topic) =>
    topic == TheoryTopic.chordTones || topic == TheoryTopic.chordFromStaff;

/// `quiz` (EX23): as perguntas do autor. Os erros de combinação saem aqui: a
/// pergunta sem resposta ou com duas, a sem alternativas erradas de onde tirar, e
/// o `count` maior que a lista.
QuizSpec? _quiz(Fields f, _Head head, FileIssues issues) {
  final items = f.get<List<Object>>('questions')!.cast<Fields>();
  final questions = <QuizQuestion>[];
  for (final item in items) {
    final question = _quizQuestion(item, issues);
    if (question != null) questions.add(question);
  }
  if (questions.length < items.length) return null;
  if (!_quizHasWrong(questions, issues)) return null;
  final count = f.get<int>('count') ?? questions.length;
  if (count > questions.length) {
    issues.error(
      f.lineOf('count'),
      '`count: $count` passa das ${questions.length} perguntas da lista: a '
      'rodada não repete pergunta.',
    );
    return null;
  }
  return QuizSpec(
    id: head.id,
    title: head.title,
    pass: _pass(head.pass),
    line: head.line,
    questions: questions,
    count: count,
    choices: f.get<int>('choices') ?? 4,
  );
}

const _quizAnswers = ['answer', 'order', 'key'];

/// As chaves que só valem com `answer`.
const _quizChoiceOnly = ['wrong', 'group'];

QuizQuestion? _quizQuestion(Fields f, FileIssues issues) {
  final given = _quizAnswers.where(f.has).toList();
  if (given.length != 1) {
    issues.error(
      f.blockLine,
      given.isEmpty
          ? 'a pergunta precisa de uma resposta: `answer`, `order` ou `key`.'
          : 'use só uma resposta por pergunta: '
                '${given.map((k) => '`$k`').join(' ou ')}.',
    );
    return null;
  }
  if (f.has('abc') && f.has('file')) {
    issues.error(f.lineOf('file'), 'use só um: `abc` ou `file`.');
    return null;
  }
  if (!f.has('answer')) {
    for (final key in _quizChoiceOnly.where(f.has)) {
      issues.error(f.lineOf(key), '`$key` só vale com `answer`.');
      return null;
    }
  }
  return switch (given.single) {
    'answer' => _quizChoice(f, issues),
    'order' => _quizOrder(f, issues),
    _ => _quizKey(f, issues),
  };
}

ScoreSource? _quizScore(Fields f) =>
    switch ((f.get<String>('abc'), f.get<String>('file'))) {
      (final abc?, _) => AbcSource(abc),
      (_, final file?) => FileSource(file),
      _ => null,
    };

QuizChoice? _quizChoice(Fields f, FileIssues issues) {
  final ask = f.get<String>('ask');
  if (ask == null) {
    issues.error(f.blockLine, 'a pergunta com `answer` precisa de `ask`.');
    return null;
  }
  final answer = f.get<String>('answer')!;
  final wrong =
      f.get<List<Object>>('wrong')?.cast<String>() ?? const <String>[];
  if (wrong.contains(answer) || wrong.toSet().length != wrong.length) {
    issues.error(
      f.lineOf('wrong'),
      wrong.contains(answer)
          ? '`wrong` traz a resposta certa (`$answer`).'
          : '`wrong` repete uma alternativa.',
    );
    return null;
  }
  return QuizChoice(
    line: f.blockLine,
    ask: ask,
    answer: answer,
    wrong: wrong,
    group: f.get<String>('group'),
    why: f.get<String>('why'),
    image: f.get<String>('image'),
    score: _quizScore(f),
  );
}

QuizOrder? _quizOrder(Fields f, FileIssues issues) {
  final order = f.get<List<Object>>('order')!.cast<String>();
  if (order.toSet().length != order.length) {
    issues.error(f.lineOf('order'), '`order` repete um item.');
    return null;
  }
  if (order.length > 8) {
    issues.error(f.lineOf('order'), '`order` aceita até 8 itens.');
    return null;
  }
  return QuizOrder(
    line: f.blockLine,
    order: order,
    ask: f.get<String>('ask'),
    why: f.get<String>('why'),
    image: f.get<String>('image'),
    score: _quizScore(f),
  );
}

QuizKey? _quizKey(Fields f, FileIssues issues) {
  final score = _quizScore(f);
  if (score == null || f.has('image')) {
    issues.error(
      f.has('image') ? f.lineOf('image') : f.blockLine,
      'a pergunta com `key` mostra uma partitura: use `abc` ou `file`, sem '
      '`image`.',
    );
    return null;
  }
  return QuizKey(
    line: f.blockLine,
    key: f.get<String>('key')!,
    score: score,
    ask: f.get<String>('ask'),
    why: f.get<String>('why'),
  );
}

/// Toda pergunta de alternativas tem ao menos uma errada: a do autor, ou a
/// resposta de outra pergunta (do mesmo grupo).
bool _quizHasWrong(List<QuizQuestion> questions, FileIssues issues) {
  var ok = true;
  final choices = questions.whereType<QuizChoice>();
  for (final q in choices) {
    if (q.wrong.isNotEmpty) continue;
    if (choices.any((o) => o.group == q.group && o.answer != q.answer)) {
      continue;
    }
    issues.error(
      q.line,
      'a pergunta não tem alternativa errada: escreva `wrong`, ou outra '
      'pergunta${q.group == null ? '' : ' com `group: ${q.group}`'} de resposta '
      'diferente.',
    );
    ok = false;
  }
  return ok;
}
