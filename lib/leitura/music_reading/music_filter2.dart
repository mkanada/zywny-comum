// LM10: o filtro 2 (T18, "Filtro 2 — Quais notas o aluno pode tocar"). Dart puro,
// sem Flutter. Olha cada nota sozinha: o que o aluno pode tocar num trecho e num
// nível. Juntar as notas em trechos seguidos (e soltar as isoladas) é o LM11.
//
// Decisões deste passo:
// - a candidata da melodia é a nota mais aguda do evento (`top`); a do baixo, a
//   mais grave (`bottom`). O resto do acorde é sempre do app;
// - a continuação de ligadura (`tieEnd`) não é ataque: segue a nota que a começa.
//   Entra se a nota anterior da mesma linha entrou e abria a ligadura. Ela não
//   passa de novo pela figura nem pela posição (é a mesma nota com o mesmo
//   tempo);
// - o trecho é sozinho (T18: "cada trecho passa pelos filtros 2 e 3 sozinho"):
//   a ligadura que vem de antes do trecho não entra nele;
// - a anacruse (o compasso 0 quando é mais curto que a fórmula) não tem
//   candidata, nem a continuação de uma nota dela, até o M5;
// - o nível livre (LP23, decisão A) é a melodia toda: toda nota com altura da
//   pauta de sol é candidata, a alterada e a da anacruse também, sem a janela da
//   mão (a janela é do treino de troca de posição, LP23.5);
// - a figura do nível (`musicFigureAllowed`) inclui o ponto e a ligadura de
//   valor, que são colunas da mesma tabela (LM10).
import 'music_hand.dart';
import 'music_limits.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_sections.dart';

/// As semínimas de um compasso da fórmula ("3/4" → 3, "6/8" → 3).
double musicMeterQuarters(String meter) {
  final slash = meter.indexOf('/');
  if (slash < 0) throw FormatException('fórmula sem "/": $meter');
  final count = int.parse(meter.substring(0, slash));
  final unit = int.parse(meter.substring(slash + 1));
  return count * kMusicQuarterDur / unit;
}

/// Se a figura da nota é do nível (a tabela do LM10): a figura, o ponto (só do
/// M5) e a ligadura de valor (só do M4 em diante). O nível livre (LP23.2) aceita
/// toda figura, qualquer número de pontos e a ligadura de valor.
bool musicFigureAllowed(MusicNote note, int level) {
  assert(
    level >= 1 && level <= kMusicFreeLevel,
    'nível de 1 a $kMusicFreeLevel',
  );
  if (level == kMusicFreeLevel) return true;
  if (!kMusicFiguresByLevel[level]!.contains(note.dur)) return false;
  final maxDots = level >= kMusicDotLevel ? kMusicMaxDots : 0;
  if (note.dots > maxDots) return false;
  if (note.tieStart && level < kMusicTieLevel) return false;
  return true;
}

/// Os ids que o aluno pode tocar no trecho, por mão (filtro 2).
class MusicCandidates {
  const MusicCandidates(this.right, this.left);

  /// As notas da melodia que o aluno pode tocar.
  final Set<String> right;

  /// As notas do baixo que o aluno pode tocar.
  final Set<String> left;
}

/// Uma linha (melodia ou baixo) do trecho e a regra da mão dela.
class _Line {
  const _Line(this.events, this.covers, {required this.highest});

  /// Os eventos da linha, em ordem de tempo.
  final List<MusicEvent> events;

  /// A posição da mão cobre a nota (sem acidente e dentro da janela).
  final bool Function(MusicNote note) covers;

  /// Melodia (true: a nota mais aguda do evento) ou baixo (a mais grave).
  final bool highest;

  /// A nota do evento que é do aluno nesta linha; null na pausa.
  MusicNote? playedOf(MusicEvent event) => highest ? event.top : event.bottom;
}

/// Os ids que o aluno pode tocar no trecho, por mão, no [level]. A posição da
/// mão sai de [musicHandsOf] (LM09), sobre o mesmo trecho: o parâmetro a mais
/// estouraria o limite de quatro do `dart_code_linter` (`just qualidade`).
MusicCandidates musicFilter2(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
  int level,
) {
  assert(
    level >= 1 && level <= kMusicFreeLevel,
    'nível de 1 a $kMusicFreeLevel',
  );
  final hands = musicHandsOf(piece, parts, section);
  final melody = _Line(
    parts.melody,
    level == kMusicFreeLevel ? _hasPitch : hands.right.main.covers,
    highest: true,
  );
  final bass = _Line(parts.bass, hands.left.main.covers, highest: false);
  return MusicCandidates(
    _lineIds(piece, section, level, melody),
    _lineIds(piece, section, level, bass),
  );
}

/// Anda pela linha no trecho e junta os ids que entram. Uma pausa, ou um evento
/// fora do trecho, corta a ligadura: a próxima continuação não entra.
Set<String> _lineIds(
  MusicPiece piece,
  MusicSection section,
  int level,
  _Line line,
) {
  final ids = <String>{};
  var carrying = false;
  for (final event in line.events) {
    final note = section.contains(piece, event.onset)
        ? line.playedOf(event)
        : null;
    if (note == null) {
      carrying = false;
      continue;
    }
    // A continuação segue a nota anterior; o ataque passa pelas regras.
    final entered = note.tieEnd
        ? carrying
        : _isAllowed(piece, line, level, note);
    if (entered) ids.add(note.id);
    carrying = entered && note.tieStart;
  }
  return ids;
}

/// No nível livre, toda nota da melodia tem altura e é candidata (LP23, decisão A).
bool _hasPitch(MusicNote note) => note.diatonic != null;

/// As regras de um ataque: fora da anacruse (até o M5), figura do nível e dentro
/// da mão.
bool _isAllowed(MusicPiece piece, _Line line, int level, MusicNote note) {
  if (level != kMusicFreeLevel && _inAnacrusis(piece, note.measure)) {
    return false;
  }
  if (!musicFigureAllowed(note, level)) return false;
  return line.covers(note);
}

/// Se o compasso de índice [index] é uma anacruse: o primeiro, e mais curto que
/// a fórmula dele.
bool _inAnacrusis(MusicPiece piece, int index) {
  if (index != 0) return false;
  final measure = piece.measures[index];
  return measure.length <
      musicMeterQuarters(measure.meter) - kMusicTimeTolerance;
}
