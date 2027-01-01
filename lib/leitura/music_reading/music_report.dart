// LM13: a linha do CSV e o resumo do medidor (T18, `just medidor`). Dart puro,
// sem Flutter: a linha de comando (tool/music_meter.dart) e o teste usam o
// mesmo código.
//
// Decisões deste passo:
// - a linha recebe um [MusicReport] (a música original, a transposição, a
//   transposta, o tempo, a medida), e não os seis
//   argumentos do plano: o limite do linter (4 parâmetros) pede o agrupamento;
// - "nenhum" no primeiro nível conta também as músicas que o filtro 1 recusa,
//   para a soma dar o total medido;
// - recusas e faltas contam uma vez por música (uma música entra em cada regra
//   ou falta que a recusa ou a deixa de fora);
// - sem trecho (o filtro 1 recusa), as colunas dos níveis e da posição ficam
//   vazias.
import 'music_demands.dart';
import 'music_filter1.dart';
import 'music_filter3.dart';
import 'music_hand.dart';
import 'music_key.dart';
import 'music_limits.dart';
import 'music_meter.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_timemap.dart';

/// Casas decimais da velocidade (notas por segundo) na linha do CSV.
const int _speedDigits = 2;

/// Passos (graus diatônicos) numa oitava: dó4 é 28, como em `MusicNote.diatonic`.
const int _stepsPerOctave = 7;

/// Os nomes dos passos (0 = dó … 6 = si), com a grafia do app.
const List<String> _stepNames = ['dó', 'ré', 'mi', 'fá', 'sol', 'lá', 'si'];

/// Porcentagem: a fração de 0 a 1 vira "41%".
const int _percentScale = 100;

/// O cabeçalho do CSV, na ordem das colunas (LM13).
const List<String> kMusicCsvHeader = [
  'arquivo',
  'compassos',
  'intro',
  'formula',
  'tom',
  'semitons',
  'andamento',
  'notas_s',
  'acidentes',
  'extensao',
  'linhas',
  'filtro1',
  'recusas',
  'trechos',
  'mao_d',
  'mao_e',
  'posicoes',
  'fora',
  'nivel',
  'nivel_inteira',
  'M1',
  'M2',
  'M3',
  'M4',
  'M5',
  'faltas_M1',
  'faltas_M2',
  'faltas_M3',
  'faltas_M4',
  'faltas_M5',
  'nao_tocados',
  'raras',
  'itens_melodia',
];

/// Uma música medida, com o que a linha do CSV e o resumo precisam.
class MusicReport {
  const MusicReport({
    required this.file,
    required this.original,
    required this.transposition,
    required this.piece,
    required this.times,
    required this.measurement,
  });

  /// O nome do arquivo (como sai na coluna `arquivo`).
  final String file;

  /// A música como o Verovio a dá, sem transpor: o tom original sai daqui.
  final MusicPiece original;

  /// Quantos semitons a música foi transposta (LM05).
  final MusicTransposition transposition;

  /// A música transposta (a que o medidor mede).
  final MusicPiece piece;

  /// O tempo (timemap do Verovio) da música transposta (LM03).
  final MusicTimes times;

  /// A medida da música transposta (LM12).
  final MusicMeasurement measurement;
}

/// Uma linha do CSV: os campos na ordem de [kMusicCsvHeader].
List<String> musicCsvRow(MusicReport report) {
  final piece = report.piece;
  final parts = musicParts(piece);
  final measurement = report.measurement;
  final sections = measurement.sections;
  final speed = musicMelodySpeed(piece, parts, report.times);
  final first = sections.isEmpty ? null : sections.first.hands;
  final originalKey = musicKeyOf(report.original, musicParts(report.original));
  // A armadura da música transposta: a medida sem cifras (`_measure`, no
  // `tool/music_meter.dart`) guarda a do original, então não serve às raras.
  final pieceKey = musicKeyOf(piece, parts);
  return [
    report.file,
    '${piece.measures.length}',
    '${piece.introMeasures}',
    piece.meters.join(';'),
    _keyName(originalKey),
    '${report.transposition.semitones}',
    piece.tempoBpm == null ? '' : _number(piece.tempoBpm!),
    speed.perSecond.toStringAsFixed(_speedDigits),
    '${musicAccidentalCount(parts, measurement.key)}',
    '${musicMelodyRange(parts)}',
    '${musicMaxLedgerLines(parts)}',
    measurement.passesFilter1 ? 'sim' : 'não',
    _rejectionsText(measurement.filter1),
    '${sections.length}',
    first == null ? '' : _positionName(first.right.main),
    first == null ? '' : _positionName(first.left.main),
    first == null ? '' : '${first.right.positions}',
    first == null ? '' : '${first.right.outside}',
    _levelText(measurement.firstLevel),
    _levelText(measurement.wholeLevel),
    for (var level = 1; level <= kMusicLevels; level++)
      _levelCell(sections, level),
    for (var level = 1; level <= kMusicLevels; level++)
      _lacksCell(sections, level),
    '${piece.unplayedMeasures}',
    _raresText(musicRaresOf(piece, parts, pieceKey, report.times)),
    '${musicDemandsOf(piece, parts, pieceKey).length}',
  ];
}

/// As raras na coluna `raras` (LP23): o motivo de cada uma, separado por ` / `.
String _raresText(List<MusicRareFound> rares) =>
    rares.map((rare) => rare.detail).join(' / ');

/// As recusas do filtro 1 na coluna `recusas`: cada regra uma vez por música, na
/// ordem em que aparece, com os detalhes distintos dela juntos por `; `, e as
/// regras separadas por ` / `. A melodia e o baixo que acabam fora da tônica, ou
/// duas medidas com a mesma regra, não repetem a regra.
String _rejectionsText(List<MusicRejection> rejections) {
  final details = <MusicRule, List<String>>{};
  for (final rejection in rejections) {
    final list = details.putIfAbsent(rejection.rule, () => <String>[]);
    if (!list.contains(rejection.detail)) list.add(rejection.detail);
  }
  return details.entries
      .map((entry) => '${entry.key.name}: ${entry.value.join('; ')}')
      .join(' / ');
}

/// Uma linha do CSV como texto: campos separados por vírgula, com aspas quando
/// o campo tem vírgula, aspas ou quebra de linha (as aspas dentro dobram).
String musicCsvLine(List<String> fields) => fields.map(_csvField).join(',');

String _csvField(String text) {
  final plain = !text.contains(RegExp('[,"\r\n]'));
  if (plain) return text;
  return '"${text.replaceAll('"', '""')}"';
}

/// O resumo de várias medidas, em texto (português): quantas passam em cada
/// filtro, que regras recusam, quantas entram em cada nível e as faltas.
class MusicMeterSummary {
  final List<MusicMeasurement> _measures = [];
  final List<(String, String)> _errors = [];

  /// Uma música medida.
  void add(MusicMeasurement m) => _measures.add(m);

  /// Um arquivo que não se mediu (erro do Verovio ou do leitor).
  void addError(String file, String error) => _errors.add((file, error));

  /// O resumo inteiro, com uma linha por item.
  String render() {
    final passing = _measures.where((m) => m.passesFilter1).length;
    final refused = _measures.length - passing;
    final lines = <String>[
      'Medidas: ${_measures.length} (erros: ${_errors.length})',
      'Filtro 1: $passing passam, $refused recusam',
      '  recusas por regra: ${_rejectionTally()}'
          ' (uma música conta em cada regra que a recusa)',
      'Primeiro nível: ${_firstLevelTally()}',
      'Faltas por nível (nos trechos que não servem; uma música conta uma vez '
          'por falta):',
    ];
    for (var level = 1; level <= kMusicLevels; level++) {
      lines.add('  M$level: ${_lackTally(level)}');
    }
    if (_errors.isNotEmpty) {
      lines.add('Erros:');
      for (final (file, error) in _errors) {
        lines.add('  $file: $error');
      }
    }
    return '${lines.join('\n')}\n';
  }

  String _rejectionTally() {
    final counts = <MusicRule, int>{};
    for (final m in _measures) {
      for (final rule in {for (final r in m.filter1) r.rule}) {
        counts.update(rule, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return counts.isEmpty ? 'nenhuma' : _tally(counts);
  }

  String _firstLevelTally() {
    final counts = <int, int>{};
    var none = 0;
    for (final m in _measures) {
      final level = m.firstLevel;
      if (level == null) {
        none++;
      } else {
        counts.update(level, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final parts = [
      for (var level = 1; level <= kMusicLevels; level++)
        'M$level ${counts[level] ?? 0}',
      'nenhum $none',
    ];
    return parts.join(', ');
  }

  String _lackTally(int level) {
    final counts = <MusicLack, int>{};
    for (final m in _measures) {
      for (final lack in _lacksAt(m.sections, level)) {
        counts.update(lack, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return counts.isEmpty ? 'nenhuma' : _tally(counts);
  }
}

/// Os contadores por nome, do mais frequente para o menos (empate: a ordem do
/// enum).
String _tally<T extends Enum>(Map<T, int> counts) {
  final entries = counts.entries.toList()
    ..sort(
      (a, b) =>
          b.value != a.value ? b.value - a.value : a.key.index - b.key.index,
    );
  return entries.map((e) => '${e.key.name} ${e.value}').join(', ');
}

/// A célula de um nível: os trechos que servem, de quantos, e a média da fração
/// da melodia que é do aluno. Vazia sem trecho.
String _levelCell(List<MusicSectionMeasure> sections, int level) {
  final verdicts = _verdictsAt(sections, level);
  if (verdicts.isEmpty) return '';
  final served = verdicts.where((v) => v.passed).length;
  final share =
      verdicts.fold<double>(0, (sum, v) => sum + v.share) / verdicts.length;
  return '$served/${verdicts.length} ${(share * _percentScale).round()}%';
}

/// As faltas de um nível nos trechos que não servem, sem repetir, separadas por
/// `;`. Vazia se todos servem.
String _lacksCell(List<MusicSectionMeasure> sections, int level) =>
    _lacksAt(sections, level).map((lack) => lack.name).join(';');

Set<MusicLack> _lacksAt(List<MusicSectionMeasure> sections, int level) {
  final lacks = <MusicLack>{};
  for (final verdict in _verdictsAt(sections, level)) {
    if (verdict.passed) continue;
    for (final shortfall in verdict.shortfalls) {
      lacks.add(shortfall.lack);
    }
  }
  return lacks;
}

List<MusicFilter3> _verdictsAt(List<MusicSectionMeasure> sections, int level) =>
    [for (final section in sections) ?section.byLevel[level]];

/// O nível como texto da coluna: "M3", ou vazio se não há.
String _levelText(int? level) => level == null ? '' : 'M$level';

/// O nome de uma tônica: "ré maior", "mi menor".
String _keyName(MusicKey key) =>
    '${musicPcName(key.tonicPc)} ${key.minor ? 'menor' : 'maior'}';

/// O nome de uma altura pelo grau diatônico, com a oitava: dó4, sol4.
String _pitchName(int degree) =>
    '${_stepNames[degree % _stepsPerOctave]}${degree ~/ _stepsPerOctave}';

/// A posição de uma mão: a faixa de teclas, como "dó4–sol4".
String _positionName(MusicHandPosition position) =>
    '${_pitchName(position.low)}–${_pitchName(position.high)}';

/// Um número sem casas se é inteiro (100, não 100.0).
String _number(double value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';
