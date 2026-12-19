// LM06/LM07: o filtro 1 (T18, "Filtro 1 — A música: o aluno consegue segui-la?").
// Dart puro, sem Flutter.
//
// LP23.2: o filtro 1 deixou de recusar pela leitura. Velocidade, figuras, fórmula,
// acidentes, extensão e fim não recusam mais a música: o aluno escolhe qualquer
// música da coleção, e o treino pede o que ela tem (LP23.1). O que o filtro 1 ainda
// recusa:
// - o arquivo que o Verovio não lê ou que não tem melodia nem baixo (`voices`);
// - a música fora de alcance (o corte, LP23: duas ou mais dificuldades raras, de
//   `music_demands.dart`), `reach`;
// - a apojatura e o ornamento não recusam (LP23, decisão B): a nota que leva o
//   trinado, o mordente ou o grupeto não se cobra na rodada (`freeNotes`); a
//   apojatura não é da parte do aluno (LM04), então o app a toca (`appIdsFor`);
// - falta de cifra não recusa (LP23.2c): a música sem baixo gerado serve a
//   melodia, e a camada do baixo fica fechada (`MusicSummary.bassBlock`).
//
// Decisões deste passo:
// - uma recusa por problema, com o primeiro compasso em que ele aparece;
// - a velocidade, os acidentes e a extensão continuam medidos (`musicMelodySpeed`,
//   `musicAccidentalCount`, `musicMelodyRange`): o corte e o relatório os usam;
// - um evento de acorde é um evento com mais de uma nota (ataque ou
//   continuação de ligadura); a conta do acorde é a das notas do evento;
// - acidente é o `alter` da nota diferente do que a armadura dá ao passo dela;
//   no menor, as classes do sexto e do sétimo graus elevados não contam (pela
//   classe de altura, como manda o LM00).
import 'dart:math';

import 'music_demands.dart';
import 'music_key.dart';
import 'music_limits.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_timemap.dart';

/// As regras do filtro 1 (LP23.2: só as que ainda recusam; LP23, decisão B: a
/// apojatura e o ornamento deixaram de recusar).
enum MusicRule {
  /// A pauta de sol ou a de fá não tem nota com ataque.
  voices,

  /// O corte: duas ou mais dificuldades raras (LP23, `musicOutOfReach`).
  reach,
}

/// Uma recusa: a regra e o que a partitura tem, em português, para o resumo e
/// para dizer ao aluno ("apojatura (compasso 3)").
class MusicRejection {
  const MusicRejection(this.rule, this.detail);

  final MusicRule rule;
  final String detail;
}

/// Os nomes das classes de altura (0 = dó … 11 = si), com a grafia do app.
const List<String> _pcNames = [
  'dó',
  'dó♯',
  'ré',
  'mi♭',
  'mi',
  'fá',
  'fá♯',
  'sol',
  'lá♭',
  'lá',
  'si♭',
  'si',
];

/// Semitons numa oitava (a classe de altura é `midi % 12`).
const int _semitonesPerOctave = 12;

/// O nome de uma classe de altura (0 = dó … 11 = si), com ♯ e ♭ como o app mostra.
String musicPcName(int pc) => _pcNames[pc % _pcNames.length];

/// As regras de notação do filtro 1 (LP23.2). Vazio = passa.
List<MusicRejection> musicFilter1Notation(MusicPiece piece, MusicParts parts) =>
    _voices(piece, parts);

// Vozes: a melodia é a nota mais alta da pauta de sol e o baixo, a mais baixa
// da pauta de fá (acorde e duas vozes não recusam: `musicParts`); só recusa
// pauta sem nota com ataque.
List<MusicRejection> _voices(MusicPiece piece, MusicParts parts) {
  final rejections = <MusicRejection>[];
  if (!parts.melody.any((event) => event.attack)) {
    rejections.add(const MusicRejection(MusicRule.voices, 'sem melodia'));
  }
  if (!parts.bass.any((event) => event.attack)) {
    rejections.add(const MusicRejection(MusicRule.voices, 'sem baixo'));
  }
  return rejections;
}

// --- LM07: a medida da leitura (velocidade, acidentes, extensão, linhas) ---

/// Milissegundos num segundo (o timemap é em ms).
const double _msPerSecond = 1000;

/// A pauta de sol (1) e a de fá (2), como o MEI numera.
const int _trebleStaff = 1;

/// Graus diatônicos (dó4 = 28) das linhas das pautas: a de sol vai do mi4 (30)
/// ao fá5 (38); a de fá, do sol2 (18) ao lá3 (26).
const int _trebleBottomLine = 30;
const int _trebleTopLine = 38;
const int _bassBottomLine = 18;
const int _bassTopLine = 26;

/// Duas posições de grau separam uma linha da outra (as linhas são as de grau
/// par, e os espaços, os ímpares).
const int _degreesPerLedgerLine = 2;

/// A ordem em que a armadura põe os sustenidos e os bemóis (passos: 0 = dó … 6
/// = si). Com n sustenidos, os n primeiros de [_sharpSteps] sobem um semitom.
const List<int> _sharpSteps = [3, 0, 4, 1, 5, 2, 6];
const List<int> _flatSteps = [6, 2, 5, 1, 4, 0, 3];

/// Distância, em semitons acima da tônica, do sexto e do sétimo graus elevados
/// do menor (fá♯ e sol♯ em lá menor).
const int _raisedSixthSemitones = 9;
const int _raisedSeventhSemitones = 11;

/// A maior densidade de ataques da melodia (por segundo, no andamento escrito)
/// numa janela de [kMusicSpeedWindowMeasures] compassos seguidos, e o índice do
/// primeiro compasso dessa janela. Sem compasso, zero.
({double perSecond, int measure}) musicMelodySpeed(
  MusicPiece piece,
  MusicParts parts,
  MusicTimes times,
) {
  final measures = piece.measures;
  if (measures.isEmpty) return (perSecond: 0.0, measure: 0);
  final width = min(kMusicSpeedWindowMeasures, measures.length);
  var best = (perSecond: 0.0, measure: 0);
  for (var first = 0; first + width <= measures.length; first++) {
    final from = measures[first].start;
    final to = measures[first + width - 1].end;
    final attacks = parts.melody
        .where(
          (event) =>
              event.attack &&
              event.onset >= from - kMusicTimeTolerance &&
              event.onset < to - kMusicTimeTolerance,
        )
        .length;
    final seconds =
        (times.msAt(piece, to) - times.msAt(piece, from)) / _msPerSecond;
    final rate = seconds > 0
        ? attacks / seconds
        : (attacks > 0 ? double.infinity : 0.0);
    if (rate > best.perSecond) best = (perSecond: rate, measure: first);
  }
  return best;
}

/// Quantos ataques da melodia têm acidente em relação à armadura de [key]. No
/// menor, as classes do sexto e do sétimo graus elevados não contam.
int musicAccidentalCount(MusicParts parts, MusicKey key) {
  var count = 0;
  for (final event in parts.melody) {
    for (final note in event.notes) {
      final step = note.step;
      final midi = note.midi;
      if (!note.attack || step == null || midi == null) continue;
      if (key.minor &&
          _raisedMinorPcs(key).contains(midi % _semitonesPerOctave)) {
        continue;
      }
      if (note.alter != _keyAlter(key.fifths, step)) count++;
    }
  }
  return count;
}

/// A extensão da melodia em graus diatônicos, do mais grave ao mais agudo
/// (dó4 a sol4 são 5). Zero sem nota.
int musicMelodyRange(MusicParts parts) {
  final degrees = _melodyNotes(parts)
      .map((note) => note.diatonic)
      .whereType<int>()
      .toList();
  if (degrees.isEmpty) return 0;
  return degrees.reduce(max) - degrees.reduce(min) + 1;
}

/// Linhas suplementares de uma nota de grau [diatonic] na pauta [staff] (1 = sol,
/// 2 = fá). Dentro da pauta, zero.
int musicLedgerLines(int diatonic, int staff) {
  final isTreble = staff == _trebleStaff;
  final bottom = isTreble ? _trebleBottomLine : _bassBottomLine;
  final top = isTreble ? _trebleTopLine : _bassTopLine;
  if (diatonic < bottom) return (bottom - diatonic) ~/ _degreesPerLedgerLine;
  if (diatonic > top) return (diatonic - top) ~/ _degreesPerLedgerLine;
  return 0;
}

/// O maior número de linhas suplementares entre as notas da melodia.
int musicMaxLedgerLines(MusicParts parts) {
  var most = 0;
  for (final note in _melodyNotes(parts)) {
    final diatonic = note.diatonic;
    if (diatonic == null) continue;
    most = max(most, musicLedgerLines(diatonic, note.staff));
  }
  return most;
}

/// O filtro 1 inteiro (LP23.2): as recusas de notação e o corte. Vazio = passa.
/// O corte usa as raras de `musicRaresOf` (LP23.1); a velocidade, os acidentes e
/// a extensão entram nelas.
List<MusicRejection> musicFilter1(
  MusicPiece piece,
  MusicParts parts,
  MusicKey key,
  MusicTimes times,
) => [
  ...musicFilter1Notation(piece, parts),
  ..._reach(musicRaresOf(piece, parts, key, times)),
];

/// O corte: a música com duas ou mais raras não entra (LP23, `musicOutOfReach`).
/// O detalhe são as raras, uma por categoria ("quiáltera (compasso 3) e fórmula
/// 5/8").
List<MusicRejection> _reach(List<MusicRareFound> rares) {
  if (!musicOutOfReach(rares)) return const [];
  return [
    MusicRejection(
      MusicRule.reach,
      rares.map((rare) => rare.detail).join(' e '),
    ),
  ];
}

/// As notas da melodia, na ordem dos eventos (só as com altura).
Iterable<MusicNote> _melodyNotes(MusicParts parts) =>
    parts.melody.expand((event) => event.notes);

/// A alteração que a armadura de [fifths] dá à nota de passo [step] (+1 sustenido,
/// −1 bemol, 0 natural).
int _keyAlter(int fifths, int step) {
  if (fifths > 0 && _sharpSteps.take(fifths).contains(step)) return 1;
  if (fifths < 0 && _flatSteps.take(-fifths).contains(step)) return -1;
  return 0;
}

/// As classes de altura do sexto e do sétimo graus elevados do menor.
List<int> _raisedMinorPcs(MusicKey key) => [
  (key.tonicPc + _raisedSixthSemitones) % _semitonesPerOctave,
  (key.tonicPc + _raisedSeventhSemitones) % _semitonesPerOctave,
];
