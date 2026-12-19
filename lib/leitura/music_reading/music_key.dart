// LM05: o tom, o modo e a transposição de uma música (T18, item 2 de "A ideia").
// Dart puro, sem Flutter. Entram a [MusicPiece] do LM02 e as partes do LM04.
//
// Decisões deste passo:
// - o modo se deduz do fim: o último evento com ataque do baixo, pela classe de
//   altura da nota mais grave dele; se não é a tônica (maior ou menor), o último
//   evento com ataque da melodia, pela mais aguda; se nenhum decide, maior (o
//   filtro 1 recusa o final suspenso depois, aqui não se recusa nada);
// - a mediana da melodia é a das notas mais agudas (`top`) dos eventos da
//   melodia com ataque: é a linha que o aluno lê;
// - a alteração entra pelo `midi` (o LM02 já lê o `accid` escrito, o `<accid>`
//   filho e o `accid.ges`), então o sol♯ de lá menor do menor.t5 conta;
// - sem nenhum ataque na melodia não há mediana: a transposição é o `s`, sem
//   escolher oitava;
// - empate entre candidatos à mesma distância: o de menor |candidato|; se ainda
//   empatar (só com s = 0, os ±12), o mais grave (é o primeiro da conta).
import 'music_limits.dart';
import 'music_parts.dart';
import 'music_piece.dart';

/// Semitons numa oitava.
const int _semitonesPerOctave = 12;

/// Semitons de uma quinta justa: cada sustenido da armadura sobe 7 semitons
/// (o ciclo de quintas), e cada bemol desce 7.
const int _semitonesPerFifth = 7;

/// A tônica menor relativa fica 9 semitons acima da maior (lá menor está 9
/// acima de dó maior).
const int _relativeMinorSemitones = 9;

/// A classe de altura da tônica-alvo: dó (0) para o maior, lá (9) para o menor.
const int _majorTonicTarget = 0;
const int _minorTonicTarget = 9;

/// O tom da música: a armadura e o modo. [fifths] é a armadura (+ sustenidos,
/// − bemóis); [minor] diz se a tônica é a do modo menor.
class MusicKey {
  const MusicKey(this.fifths, {required this.minor});

  /// A armadura: + sustenidos, − bemóis.
  final int fifths;

  /// Modo menor (tônica na relativa menor da armadura).
  final bool minor;

  /// A classe de altura da tônica (0 = dó … 11 = si).
  int get tonicPc => minor
      ? (majorPc + _relativeMinorSemitones) % _semitonesPerOctave
      : majorPc;

  /// A classe de altura da tônica maior que a armadura dá (o resto é sempre
  /// positivo, então −2 bemóis dá 10, si♭).
  int get majorPc => (fifths * _semitonesPerFifth) % _semitonesPerOctave;
}

/// Quantos semitons transpor a música: o valor da opção `transpose` do Verovio.
class MusicTransposition {
  const MusicTransposition(this.semitones);

  /// Semitons (negativo desce); fica entre −6 e 5, salvo a escolha da oitava.
  final int semitones;

  /// O valor da opção `transpose` do Verovio.
  String get verovio => '$semitones';
}

/// O tom da música: a armadura do começo e o modo deduzido do fim.
MusicKey musicKeyOf(MusicPiece piece, MusicParts parts) {
  final majorPc = MusicKey(piece.keyFifths, minor: false).majorPc;
  final minorPc = (majorPc + _relativeMinorSemitones) % _semitonesPerOctave;
  final ends = [
    _lastPitchClass(parts.bass, lowest: true),
    _lastPitchClass(parts.melody, lowest: false),
  ];
  for (final pc in ends) {
    if (pc == null) continue;
    if (pc == minorPc) return MusicKey(piece.keyFifths, minor: true);
    if (pc == majorPc) return MusicKey(piece.keyFifths, minor: false);
  }
  return MusicKey(piece.keyFifths, minor: false);
}

/// A classe de altura da nota mais grave (ou mais aguda) do último evento com
/// ataque da linha; null se a linha não tem ataque com altura.
int? _lastPitchClass(List<MusicEvent> events, {required bool lowest}) {
  for (final event in events.reversed) {
    if (!event.attack) continue;
    final note = lowest ? event.bottom : event.top;
    final midi = note?.midi;
    if (midi != null) return midi % _semitonesPerOctave;
  }
  return null;
}

/// Quantos semitons levam a música a dó maior (ou lá menor), na oitava em que a
/// mediana da melodia fica mais perto de [kMusicMelodyCentreMidi].
MusicTransposition musicTranspositionOf(MusicKey key, MusicParts parts) {
  final target = key.minor ? _minorTonicTarget : _majorTonicTarget;
  var shift = (target - key.tonicPc) % _semitonesPerOctave;
  if (shift >= _semitonesPerOctave ~/ 2) shift -= _semitonesPerOctave;

  final median = _melodyMedian(parts.melody);
  if (median == null) return MusicTransposition(shift);

  var best = shift;
  var bestDistance = double.infinity;
  for (final candidate in [
    shift - _semitonesPerOctave,
    shift,
    shift + _semitonesPerOctave,
  ]) {
    final distance = (median + candidate - kMusicMelodyCentreMidi).abs();
    final closer = distance < bestDistance;
    final tieBySize = distance == bestDistance && candidate.abs() < best.abs();
    if (closer || tieBySize) {
      best = candidate;
      bestDistance = distance;
    }
  }
  return MusicTransposition(best);
}

/// A mediana das alturas (as mais agudas) dos eventos da melodia com ataque;
/// com número par de notas, a média das duas do meio. Null sem ataque.
double? _melodyMedian(List<MusicEvent> melody) {
  final pitches = <int>[];
  for (final event in melody) {
    if (!event.attack) continue;
    final midi = event.top?.midi;
    if (midi != null) pitches.add(midi);
  }
  if (pitches.isEmpty) return null;
  pitches.sort();
  final middle = pitches.length ~/ 2;
  if (pitches.length.isOdd) return pitches[middle].toDouble();
  return (pitches[middle - 1] + pitches[middle]) / 2;
}
