// LM11: os trechos do aluno (T18, "Filtro 3", parte A). Dart puro, sem Flutter.
// Junta as notas candidatas do filtro 2 (LM10) em trechos seguidos de uma mão;
// as notas soltas voltam para o app. No M1 e no M2 as mãos se alternam.
// No nível livre (LP23, decisão A) a melodia é toda do aluno: nenhuma nota com
// ataque volta para o app (`_wholeMelodyRuns`).
//
// Decisões deste passo:
// - a assinatura tem 4 parâmetros (o limite do linter): o filtro 2 e o tom saem
//   aqui dentro (`musicFilter2`, `musicKeyOf`), como o LM10 fez com a mão;
// - o trecho guarda só ataques e continuações de ligadura; a pausa do M4 em
//   diante fica entre as notas, sem ser nota;
// - a continuação de ligadura não corta o trecho; só o ataque corta na barra
//   (no M1 e no M2 não há ligadura candidata, então isso não muda nada);
// - a tônica final sai antes da regra da entrada no tempo: ela é sempre do
//   aluno, mesmo que caia fora do tempo;
// - a regra do tamanho conta os ataques da linha no compasso (os que o MusicXML
//   escreve na linha, candidatos ou não) para ver se o trecho tem o compasso
//   inteiro;
// - alternância: no mesmo início, fica a mão com menos ataques aceitos até ali;
//   empate, a direita. Os trechos da outra mão só se descartam entre si; o
//   trecho da tônica final não entra nessa conta.
import 'music_filter2.dart';
import 'music_key.dart';
import 'music_limits.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_sections.dart';

/// Semitons numa oitava (a classe de altura é `midi % 12`).
const int _semitonesPerOctave = 12;

/// Um trecho do aluno: notas seguidas de uma mão.
class MusicRun {
  const MusicRun(this.hand, this.notes, {this.finalTonic = false});

  /// 1 = direita (melodia), 2 = esquerda (baixo).
  final int hand;

  /// Os ataques e as continuações de ligadura, em ordem (a pausa não é nota).
  final List<MusicNote> notes;

  /// A tônica final da esquerda, que vira trecho próprio.
  final bool finalTonic;

  /// Quantos ataques o trecho tem.
  int get attacks => notes.where((note) => note.attack).length;

  /// Onde o trecho começa, em semínimas.
  double get start => notes.first.onset;

  /// Onde o trecho acaba, em semínimas.
  double get end => notes.last.end;
}

/// Uma linha do trecho: a melodia (o `top` de cada evento) ou o baixo (o
/// `bottom`), com as notas que o filtro 2 deixa o aluno tocar.
class _Line {
  const _Line(this.hand, this.events, this.candidates, {required this.highest});

  final int hand;

  /// Os eventos da linha no trecho, em ordem de tempo.
  final List<MusicEvent> events;

  /// Os ids que o aluno pode tocar nesta linha (filtro 2).
  final Set<String> candidates;

  /// Melodia (true: a nota mais aguda do evento) ou baixo (a mais grave).
  final bool highest;

  /// A nota do evento que é do aluno nesta linha; null na pausa.
  MusicNote? playedOf(MusicEvent event) => highest ? event.top : event.bottom;
}

/// Os trechos do aluno num trecho da música, no [level] (filtro 3, parte A), em
/// ordem de início.
///
/// A direita passa pelo filtro 2 e pelas regras dos trechos. A esquerda (LM16) é
/// o baixo gerado pelas cifras e não passa por elas: do M2 em diante cada nota de
/// baixo do trecho é do aluno (um trecho por compasso; do M3, o baixo e a quinta
/// juntos); no M1 a esquerda é toda do app.
List<MusicRun> musicStudentRuns(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
  int level,
) {
  assert(
    level >= 1 && level <= kMusicFreeLevel,
    'nível de 1 a $kMusicFreeLevel',
  );
  final candidates = musicFilter2(piece, parts, section, level);
  final key = musicKeyOf(piece, parts);
  final right = _Line(
    1,
    _inSection(piece, parts.melody, section),
    candidates.right,
    highest: true,
  );
  // O nível livre é a melodia toda (LP23, decisão A): os pedaços da linha, sem
  // a regra de entrada no tempo nem a do tamanho, para que nenhuma nota fique
  // com o app. Os M1 a M5 seguem a escada da tela.
  final regular = level == kMusicFreeLevel
      ? _wholeMelodyRuns(piece, right)
      : _regularRuns(piece, right, _pieces(piece, right, level));
  final accepted = level <= kMusicAlternateUntilLevel
      ? _alternate(regular)
      : regular;
  // O nível livre é só a melodia (LP23.2): a esquerda é do app até a camada do
  // baixo (LP23.9). Os M1 a M5 seguem a escada da tela, com a esquerda deles.
  final left = level >= kMusicLeftHandFromLevel && level <= kMusicLevels
      ? _generatedBassRuns(
          piece,
          _inSection(piece, parts.bass, section),
          key,
          withFifth: level >= kMusicFifthFromLevel,
        )
      : const <MusicRun>[];
  return [...accepted, ...left]..sort(musicRunByStart);
}

/// A melodia toda de uma linha, em pedaços seguidos (LP23, decisão A): os cortes
/// são os da linha (o salto maior que a terça, a nota que não é candidata), e um
/// pedaço só guarda os ataques e as continuações de ligadura a partir do primeiro
/// ataque. Nenhuma nota com ataque fica de fora.
List<MusicRun> _wholeMelodyRuns(MusicPiece piece, _Line line) => [
  for (final pedaco in _pieces(piece, line, kMusicFreeLevel))
    if (_firstAttack(pedaco) case final from?)
      MusicRun(line.hand, pedaco.sublist(from)),
];

/// O índice do primeiro ataque do pedaço; null se não há nenhum.
int? _firstAttack(List<MusicNote> pedaco) {
  for (var i = 0; i < pedaco.length; i++) {
    if (pedaco[i].attack) return i;
  }
  return null;
}

/// Os trechos da camada do baixo (LP23.9a) de [section]: um por nota de baixo do
/// trecho (o `bottom` de cada evento da pauta de fá), sem a quinta (a camada da
/// quinta é a LP23.9b). É a mesma conta da esquerda dos M2 em diante, sem o filtro
/// dos trechos do aluno: a camada inteira é dele.
List<MusicRun> musicBassRuns(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
  MusicKey key,
) => _generatedBassRuns(
  piece,
  _inSection(piece, parts.bass, section),
  key,
  withFifth: false,
);

/// Os trechos da camada da quinta (LP23.9b) de [section]: os do baixo, cada um com
/// a quinta que soa junto dele (`musicChordMate`, o acorde do MEI derivado). A
/// camada inteira é do aluno, como a do baixo.
List<MusicRun> musicFifthRuns(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
  MusicKey key,
) => _generatedBassRuns(
  piece,
  _inSection(piece, parts.bass, section),
  key,
  withFifth: true,
);

/// A ordem dos trechos: pelo começo; no mesmo começo, a direita antes.
int musicRunByStart(MusicRun a, MusicRun b) {
  final byStart = a.start.compareTo(b.start);
  return byStart != 0 ? byStart : a.hand.compareTo(b.hand);
}

/// Os trechos da esquerda: um por nota de baixo gerada (o `bottom` do evento),
/// com a quinta que soa junto quando [withFifth]. O último, se é a tônica do tom,
/// é a tônica final.
List<MusicRun> _generatedBassRuns(
  MusicPiece piece,
  List<MusicEvent> events,
  MusicKey key, {
  required bool withFifth,
}) {
  final runs = <MusicRun>[];
  for (final event in events) {
    final bottom = event.bottom;
    if (bottom == null || !bottom.attack) continue;
    final notes = <MusicNote>[bottom];
    if (withFifth) {
      final fifth = musicChordMate(piece, bottom);
      if (fifth != null) notes.add(fifth);
    }
    runs.add(MusicRun(2, notes));
  }
  if (runs.isEmpty) return runs;
  final last = runs.last;
  final midi = last.notes.first.midi;
  if (midi != null && midi % _semitonesPerOctave == key.tonicPc) {
    runs[runs.length - 1] = MusicRun(2, last.notes, finalTonic: true);
  }
  return runs;
}

/// Os eventos da linha que caem no trecho.
List<MusicEvent> _inSection(
  MusicPiece piece,
  List<MusicEvent> events,
  MusicSection section,
) => [
  for (final event in events)
    if (section.contains(piece, event.onset)) event,
];

/// As regras 1 e 2: os pedaços seguidos da linha (corte no ataque que não é
/// candidato, na pausa até o M3, no salto maior que a terça e, no M1 e no M2, na
/// barra de compasso).
List<List<MusicNote>> _pieces(MusicPiece piece, _Line line, int level) {
  final pieces = <List<MusicNote>>[];
  var current = <MusicNote>[];
  void cut() {
    if (current.isNotEmpty) pieces.add(current);
    current = <MusicNote>[];
  }

  for (final event in line.events) {
    final note = line.playedOf(event);
    if (note == null) {
      if (level <= kMusicRestCutUntilLevel) cut();
      continue;
    }
    if (!line.candidates.contains(note.id)) {
      cut();
      continue;
    }
    if (note.tieEnd) {
      // A continuação segue a nota que a começa, no mesmo pedaço.
      current.add(note);
      continue;
    }
    final degree = note.diatonic;
    if (degree == null) {
      cut();
      continue;
    }
    if (level <= kMusicAlternateUntilLevel &&
        current.isNotEmpty &&
        current.last.measure != note.measure) {
      cut();
    }
    final previousDegree = _lastAttack(current)?.diatonic;
    if (previousDegree != null &&
        (degree - previousDegree).abs() > kMusicRunMaxLeap) {
      cut();
    }
    current.add(note);
  }
  cut();
  return pieces;
}

/// O último ataque da lista (a continuação não conta); null se não há.
MusicNote? _lastAttack(List<MusicNote> notes) {
  for (final note in notes.reversed) {
    if (note.attack) return note;
  }
  return null;
}

/// Os trechos de uma linha, depois das regras 3 e 4 (entrada no tempo e tamanho).
List<MusicRun> _regularRuns(
  MusicPiece piece,
  _Line line,
  List<List<MusicNote>> pieces,
) {
  final perMeasure = _attacksPerMeasure(line);
  final runs = <MusicRun>[];
  for (final pedaco in pieces) {
    final notes = _fromBeat(piece, pedaco);
    if (notes.isNotEmpty && _worthRun(notes, perMeasure)) {
      runs.add(MusicRun(line.hand, notes));
    }
  }
  return runs;
}

/// A regra 3: tira do começo do pedaço as notas até o primeiro ataque que cai
/// numa batida (a continuação de uma nota tirada sai com ela).
List<MusicNote> _fromBeat(MusicPiece piece, List<MusicNote> pedaco) {
  var first = 0;
  while (first < pedaco.length &&
      !(pedaco[first].attack && _onBeat(piece, pedaco[first]))) {
    first++;
  }
  return pedaco.sublist(first);
}

/// Se a nota cai numa batida do compasso dela (o tempo é a semínima).
bool _onBeat(MusicPiece piece, MusicNote note) {
  final beats = (note.onset - piece.measures[note.measure].start) / kMusicBeat;
  return (beats - beats.roundToDouble()).abs() <= kMusicTimeTolerance;
}

/// A regra 4: pelo menos [kMusicRunMinNotes] ataques, ou todos os ataques da
/// linha num compasso só (e o trecho tem todos eles).
bool _worthRun(List<MusicNote> notes, Map<int, int> perMeasure) {
  final attacks = notes.where((note) => note.attack).toList();
  if (attacks.length >= kMusicRunMinNotes) return true;
  if (attacks.isEmpty) return false;
  final measure = attacks.first.measure;
  final oneMeasure = attacks.every((note) => note.measure == measure);
  return oneMeasure && perMeasure[measure] == attacks.length;
}

/// Quantos ataques a linha tem em cada compasso (o índice do compasso → número).
Map<int, int> _attacksPerMeasure(_Line line) {
  final counts = <int, int>{};
  for (final event in line.events) {
    final note = line.playedOf(event);
    if (note == null || !note.attack) continue;
    counts[note.measure] = (counts[note.measure] ?? 0) + 1;
  }
  return counts;
}

/// A regra 6 (M1 e M2): um trecho que se sobrepõe a um já aceito da outra mão
/// sai. Os que começam juntos são vistos pelo número de ataques aceitos até ali
/// (o da mão com menos fica); empate, a direita.
List<MusicRun> _alternate(List<MusicRun> runs) {
  final sorted = [...runs]..sort(musicRunByStart);
  final accepted = <MusicRun>[];
  final attacksSoFar = <int, int>{1: 0, 2: 0};
  var i = 0;
  while (i < sorted.length) {
    final start = sorted[i].start;
    final group = <MusicRun>[];
    while (i < sorted.length &&
        (sorted[i].start - start).abs() <= kMusicTimeTolerance) {
      group.add(sorted[i]);
      i++;
    }
    group.sort((a, b) {
      final byCount = attacksSoFar[a.hand]!.compareTo(attacksSoFar[b.hand]!);
      return byCount != 0 ? byCount : a.hand.compareTo(b.hand);
    });
    for (final run in group) {
      final clashes = accepted.any(
        (other) => other.hand != run.hand && _overlaps(other, run),
      );
      if (clashes) continue;
      accepted.add(run);
      attacksSoFar[run.hand] = attacksSoFar[run.hand]! + run.attacks;
    }
  }
  return accepted;
}

/// Se dois trechos se sobrepõem no tempo, `[início, fim)`.
bool _overlaps(MusicRun a, MusicRun b) =>
    a.start < b.end - kMusicTimeTolerance &&
    b.start < a.end - kMusicTimeTolerance;
