// "Use este exercício" (issue 4): o texto que o professor cola na lição do
// curso para pôr o exercício que acabou de tocar no curso dele. Cada rodada
// vira um bloco `zywny-exercise` (o mesmo formato que a lição escreve à mão) e,
// quando o bloco cita uma partitura, o arquivo dela, para a pasta `media/`.
//
// Só sai o que o formato do curso sabe pedir: a partitura de uma rodada vira
// `play-score` com o arquivo. O que o formato não tem (a escuta antes da partitura,
// os compassos escondidos) fica de fora e a tela diz isso. Dart puro: sem Flutter.

import 'dart:typed_data';

import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_course_format/course_model.dart';

import 'score_round.dart';

/// O que o botão mostra: o bloco para colar, os arquivos que ele cita e, em
/// linhas à parte (não vão no bloco), o que não coube no formato.
class CourseUse {
  const CourseUse({
    required this.text,
    this.files = const [],
    this.notes = const [],
    this.shortText,
  });

  /// O bloco `zywny-exercise`, pronto para colar na lição. Copiar e Compartilhar
  /// levam sempre este, inteiro.
  final String text;

  /// Os arquivos que o bloco cita, com o caminho relativo à lição (`media/…`).
  final List<CourseUseFile> files;

  /// Avisos para o professor, mostrados ao lado do bloco.
  final List<String> notes;

  /// O mesmo bloco com a lista longa de ids da parte do aluno (`student:`) recolhida
  /// em uma linha ("student: [… 42 notas da parte do aluno]"), para a tela (UX16,
  /// N12). Não serve para colar. `null` quando o bloco não tem essa lista.
  final String? shortText;
}

/// Um arquivo que o bloco cita: [path] é o caminho na pasta da lição.
class CourseUseFile {
  const CourseUseFile(this.path, this.bytes);

  final String path;
  final Uint8List bytes;

  /// O nome do arquivo, sem a pasta.
  String get name => path.substring(path.lastIndexOf('/') + 1);

  /// O tipo que o compartilhamento leva ao arquivo: o MusicXML, ou o `.mxl`
  /// (o MusicXML compactado, LP19).
  String get mimeType =>
      name.toLowerCase().endsWith('.mxl') ? kMxlMime : kMusicXmlMime;
}

/// O tipo de MusicXML que o arquivo leva (para o compartilhamento).
const kMusicXmlMime = 'application/vnd.recordare.musicxml+xml';

/// O tipo do MusicXML compactado (`.mxl`), que o compartilhamento leva.
const kMxlMime = 'application/vnd.recordare.musicxml';

/// O bloco de uma rodada de partitura, ou `null` se a rodada não tem equivalente
/// no curso. [title] é o título do exercício; [accuracy], o acerto (%) de passagem.
CourseUse? courseUseOfRound(
  ExerciseRound round, {
  required String title,
  required int accuracy,
}) {
  return switch (round) {
    ScoreRound() => scoreCourseUse(round, title: title, accuracy: accuracy),
    _ => null,
  };
}

/// `play-score` com a partitura da rodada e o arquivo dela (MusicXML ou `.mxl`).
/// O nome do arquivo leva um resumo do conteúdo: duas rodadas diferentes do
/// mesmo passo não se sobrescrevem na pasta do curso, e a mesma rodada sempre
/// tem o mesmo nome.
///
/// Com `studentRuns` (a leitura pela música, LP19), o bloco leva a parte do
/// aluno (`student:`), o `transpose:` e o `measures:`; o curso toca o resto.
CourseUse? scoreCourseUse(
  ScoreRound round, {
  required String title,
  required int accuracy,
}) => scoreCourseUseWith(
  round,
  title: title,
  pass: (accuracy: accuracy, rounds: 1, speed: null),
);

/// O `pass` que o bloco do `play-score` leva: o acerto, as rodadas seguidas e o
/// andamento (% do escrito; só no tempo real, `null` sem ele).
typedef ScoreCoursePass = ({int accuracy, int rounds, int? speed});

/// Como [scoreCourseUse], com o `pass` inteiro ([pass]) e as linhas [extraNotes]
/// ao lado do bloco (o que a fonte sabe que não coube no formato). A etapa da
/// leitura pela música (LP24.5) o usa: as 2 seguidas viram `rounds: 2`, e o
/// andamento da etapa, `speed`.
CourseUse? scoreCourseUseWith(
  ScoreRound round, {
  required String title,
  required ScoreCoursePass pass,
  List<String> extraNotes = const [],
}) {
  final ext = _scoreExtensionOf(round.fileName);
  if (ext == null) return null;
  final stem = _slug(
    round.fileName.substring(0, round.fileName.length - ext.length),
  );
  final path = 'media/$stem-${_fingerprint(round.bytes)}$ext';
  final bpm = round.bpm;
  final student = round.studentRuns.isNotEmpty;
  final notes = <String>[];
  final transpose = student ? _transposeWire(round, notes) : null;
  final block = _block([
    'id: $stem',
    'type: play-score',
    'title: $title',
    'file: $path',
    'hand: ${_handWire(round.hand)}',
    'mode: ${round.mode.wire}',
    ?(bpm == null ? null : 'bpm: $bpm'),
    ?(transpose == null ? null : 'transpose: $transpose'),
    if (student) _studentLine(round.studentRuns),
    if (student && round.measures != null) 'measures: "${round.measures}"',
    if (round.curtain) 'curtain: true',
    'pass: ${_passWire(pass, round.mode)}',
  ]);
  return CourseUse(
    text: block,
    shortText: student ? _foldedBlock(block, round.studentRuns) : null,
    files: [CourseUseFile(path, round.bytes)],
    notes: [
      'Copie o arquivo $path para a pasta media/ da lição. Compartilhar '
          'manda o arquivo junto com o texto.',
      if (student)
        'O curso toca as outras notas e mostra a sua parte em azul, como '
            'aqui.${_speedNote(pass, round.mode)}',
      if (student && round.freeNotes.isNotEmpty)
        'No app, o trinado, o mordente e o grupeto não se cobram. No curso, a '
            'nota que os leva é cobrada como as outras da parte do aluno.',
      if (round.hiddenMeasures.isNotEmpty ||
          round.hiddenNotes.isNotEmpty ||
          (!student && round.appNotes.isNotEmpty) ||
          round.listenFirst)
        'O curso não esconde notas nem toca trechos para o aluno repetir: a '
            'partitura sai inteira, como está escrita.',
      ...notes,
      ...extraNotes,
    ],
  );
}

/// O `.musicxml` que o bloco `play-lead-sheet` cita: o título do exercício, o nome do
/// arquivo (a melodia com as cifras em `<harmony>`) e os bytes dele.
typedef LeadSheetSource = ({String title, String fileName, Uint8List bytes});

/// A mão esquerda do `play-lead-sheet`: o molde ([pattern]) ou o estilo ([style], no
/// lugar do molde; os dois não vão juntos), e o que a melodia confere ([melody]:
/// `check` ou `free`).
typedef LeadSheetHand = ({String? pattern, String? style, String melody});

/// O andamento do bloco ([bpm], em semínimas por minuto; `null` se a música não traz um)
/// e o `pass`.
typedef LeadSheetTiming = ({int? bpm, ScoreCoursePass pass});

/// `play-lead-sheet` (EX17) com o `.musicxml` de [source]: a mão esquerda ([hand]), o
/// andamento e o `pass` ([timing]). O curso só lê `.musicxml`: outro arquivo devolve
/// `null`, e quem chama usa o bloco de partitura. [extraNotes] são as linhas ao lado
/// do bloco.
CourseUse? leadSheetCourseUse({
  required LeadSheetSource source,
  required LeadSheetHand hand,
  required LeadSheetTiming timing,
  List<String> extraNotes = const [],
}) {
  const ext = '.musicxml';
  final fileName = source.fileName;
  if (!fileName.toLowerCase().endsWith(ext)) return null;
  final stem = _slug(fileName.substring(0, fileName.length - ext.length));
  final path = 'media/$stem-${_fingerprint(source.bytes)}$ext';
  final block = _block([
    'id: $stem',
    'type: play-lead-sheet',
    'title: ${source.title}',
    'file: $path',
    ?(hand.style == null ? null : 'style: ${hand.style}'),
    ?(hand.pattern == null ? null : 'pattern: ${hand.pattern}'),
    'melody: ${hand.melody}',
    ?(timing.bpm == null ? null : 'bpm: ${timing.bpm}'),
    'pass: {accuracy: ${timing.pass.accuracy}, rounds: ${timing.pass.rounds}}',
  ]);
  return CourseUse(
    text: block,
    files: [CourseUseFile(path, source.bytes)],
    notes: [
      'Copie o arquivo $path para a pasta media/ da lição. Compartilhar '
          'manda o arquivo junto com o texto.',
      ...extraNotes,
    ],
  );
}

/// O `pass` do bloco: `{accuracy: 100}`, e as rodadas e o andamento quando o
/// [pass] os pede (o andamento onde há tempo: tempo real e `hold`; o modo
/// espera não o aceita).
String _passWire(ScoreCoursePass pass, PlayMode mode) {
  final speed = mode.hasTempo ? pass.speed : null;
  return '{${['accuracy: ${pass.accuracy}', if (pass.rounds > 1) 'rounds: ${pass.rounds}', ?(speed == null ? null : 'speed: $speed')].join(', ')}}';
}

/// O que a nota da parte do aluno diz do andamento: o do `pass`, quando o bloco
/// o leva (no modo espera, que não há); sem ele, que fica com o aluno.
String _speedNote(ScoreCoursePass pass, PlayMode mode) {
  final speed = pass.speed;
  if (speed == null) {
    return ' O andamento da etapa (70% a 100%) fica com o aluno.';
  }
  return mode.hasTempo
      ? ' O andamento da etapa ($speed% do escrito) vai no `pass` (`speed`).'
      : ' O modo espera não tem andamento.';
}

/// A extensão que o `play-score` aceita para a partitura da rodada (MusicXML, o
/// compactado `.mxl` que a coleção também traz, ou o `.mei` do baixo gerado), ou `null` se não é uma delas.
String? _scoreExtensionOf(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.musicxml')) return '.musicxml';
  if (lower.endsWith('.mxl')) return '.mxl';
  if (lower.endsWith('.mei')) return '.mei';
  return null;
}

/// O nome do arquivo e o `id` do bloco: só minúsculas, dígitos e hífen, como o
/// formato pede (`^[a-z0-9-]{1,40}$`). Nome de arquivo da coleção do aluno ("Ode
/// à Alegria") vira "ode-alegria"; um nome que já é assim fica igual.
String _slug(String stem) {
  final folded = stem
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  if (folded.isEmpty) return 'partitura';
  final short = folded.length > 40 ? folded.substring(0, 40) : folded;
  return short.replaceAll(RegExp(r'-+$'), '');
}

/// O valor de `transpose:` do bloco: os semitons, se o `transpose` da rodada é um
/// número inteiro diferente de 0. Um intervalo (`-m3`) não cabe no formato: fica
/// fora do bloco, e a nota diz que o curso toca no tom escrito. `null` quando
/// não há o que escrever.
String? _transposeWire(ScoreRound round, List<String> notes) {
  final value = round.transpose;
  if (value == null) return null;
  final semitones = int.tryParse(value);
  if (semitones == null) {
    notes.add(
      'O tom da rodada não coube no bloco: o curso toca no tom escrito.',
    );
    return null;
  }
  return semitones == 0 ? null : '$semitones';
}

/// A parte do aluno no formato do bloco: cada trecho entre aspas, com os ids
/// separados por espaço (`"n1 n2", "n3"`).
String _studentWire(List<List<String>> runs) =>
    runs.map((run) => '"${run.join(' ')}"').join(', ');

/// A linha `student:` do bloco, com os ids da parte do aluno.
String _studentLine(List<List<String>> runs) =>
    'student: [${_studentWire(runs)}]';

/// O bloco com a linha `student:` recolhida, para a tela (UX16, N12): só essa linha muda.
String _foldedBlock(String block, List<List<String>> runs) =>
    block.replaceFirst(_studentLine(runs), _studentLineShort(runs));

/// A mesma linha recolhida: "student: [… 42 notas da parte do aluno]". Não serve para
/// colar.
String _studentLineShort(List<List<String>> runs) {
  final total = runs.fold<int>(0, (n, run) => n + run.length);
  final notas = total == 1 ? '1 nota' : '$total notas';
  return 'student: [… $notas da parte do aluno]';
}

String _handWire(Hand hand) => switch (hand) {
  Hand.direita => 'right',
  Hand.esquerda => 'left',
  Hand.ambas => 'both',
};

String _block(List<String> lines) =>
    '```zywny-exercise\n${lines.join('\n')}\n```';

/// Um resumo FNV-1a de 32 bits em hexadecimal: o mesmo conteúdo, o mesmo nome.
String _fingerprint(Uint8List bytes) {
  var hash = 0x811c9dc5;
  for (final byte in bytes) {
    hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}
