// LM09: a posição da mão de cada trecho (T18, "A posição da mão é da música").
// Dart puro, sem Flutter. A posição é uma janela de kMusicHandWindow graus
// diatônicos seguidos (5 teclas brancas); a medida "Mão" diz quanto dela cobre
// a música e quantas janelas a música inteira pediria.
//
// Decisões deste passo:
// - a nota com alteração (que soa) nunca está dentro da janela, mesmo com grau
//   dentro dela (`covers`);
// - a direita se mede pela nota mais aguda que ataca em cada evento de ataque
//   da melodia; a esquerda, pela mais grave que ataca no baixo. Uma nota ligada
//   que continua o evento (sem ataque) não conta: o aluno não a toca de novo;
// - um evento com dois ataques (um acorde) é uma nota só na medida: a mão toca
//   uma por vez na melodia e na esquerda;
// - a principal: a janela que cobre mais ataques; empate, a de centro (low + 2,
//   o terceiro dedo) mais perto da mediana dos graus; persistindo, a de `low`
//   menor (as janelas vêm em ordem crescente, e só uma melhora troca a escolhida);
// - `positions`: graus distintos em ordem; enquanto sobrar grau, abre uma janela
//   no menor que sobrou e risca os que ela cobre (alterados também, pelo grau).
import 'music_limits.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_sections.dart';

/// Uma posição de cinco dedos: os graus diatônicos de [low] a [high].
class MusicHandPosition {
  const MusicHandPosition(this.low);

  /// O grau diatônico mais grave da janela (dó4 = 28).
  final int low;

  /// O grau mais agudo da janela: `low + kMusicHandWindow - 1`.
  int get high => low + kMusicHandWindow - 1;

  /// Se a nota está debaixo de um dedo: tem grau dentro da janela e não tem
  /// alteração. Nota sem altura (pausa) nunca está.
  bool covers(MusicNote note) {
    final degree = note.diatonic;
    return note.alter == 0 && degree != null && degree >= low && degree <= high;
  }
}

/// A medida "Mão" de uma linha num trecho.
class MusicHand {
  const MusicHand(
    this.main, {
    required this.inside,
    required this.outside,
    required this.positions,
  });

  /// A posição do trecho (a que cobre mais ataques).
  final MusicHandPosition main;

  /// Quantos ataques a posição principal cobre.
  final int inside;

  /// Quantos ataques ficam fora dela (inclusive os alterados).
  final int outside;

  /// Quantas posições cobririam todos os ataques.
  final int positions;
}

/// A medida "Mão" sobre as notas que a mão tocaria: uma por ataque.
MusicHand musicHandOf(List<MusicNote> attacks) {
  final pitched = attacks.where((note) => note.diatonic != null).toList();
  if (pitched.isEmpty) {
    return const MusicHand(
      MusicHandPosition(kMusicHandEmptyLow),
      inside: 0,
      outside: 0,
      positions: 0,
    );
  }
  final degrees = [for (final note in pitched) note.diatonic!]..sort();
  final median = _median(degrees);
  // Candidatas: de (menor grau − (janela − 1)) até o maior grau, em ordem.
  final firstLow = degrees.first - (kMusicHandWindow - 1);
  var best = MusicHandPosition(firstLow);
  var bestInside = -1;
  var bestDistance = double.infinity;
  for (var low = firstLow; low <= degrees.last; low++) {
    final position = MusicHandPosition(low);
    final inside = pitched.where(position.covers).length;
    final centre = low + kMusicHandWindow ~/ 2;
    final distance = (centre - median).abs();
    if (inside > bestInside ||
        (inside == bestInside && distance < bestDistance)) {
      best = position;
      bestInside = inside;
      bestDistance = distance;
    }
  }
  return MusicHand(
    best,
    inside: bestInside,
    outside: pitched.length - bestInside,
    positions: _windowsNeeded(degrees),
  );
}

/// As duas mãos de um trecho: a direita sobre a nota mais aguda que ataca em
/// cada evento de ataque da melodia; a esquerda, sobre a mais grave do baixo.
({MusicHand right, MusicHand left}) musicHandsOf(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
) {
  return (
    right: musicHandOf(_attacksOf(piece, parts.melody, section, highest: true)),
    left: musicHandOf(_attacksOf(piece, parts.bass, section, highest: false)),
  );
}

/// Uma nota por evento de ataque do trecho: a mais aguda (ou a mais grave) das
/// que atacam nele.
List<MusicNote> _attacksOf(
  MusicPiece piece,
  List<MusicEvent> events,
  MusicSection section, {
  required bool highest,
}) {
  final attacks = <MusicNote>[];
  for (final event in events) {
    if (!section.contains(piece, event.onset)) continue;
    final attacking = event.notes.where((note) => note.attack).toList();
    if (attacking.isEmpty) continue;
    attacks.add(highest ? attacking.last : attacking.first);
  }
  return attacks;
}

/// A mediana de graus já ordenados; com número par, a média das duas do meio.
double _median(List<int> sorted) {
  final mid = sorted.length ~/ 2;
  if (sorted.length.isOdd) return sorted[mid].toDouble();
  return (sorted[mid - 1] + sorted[mid]) / 2;
}

/// Quantas janelas de [kMusicHandWindow] graus cobrem todos os graus [sorted]
/// (já ordenados, repetidos ou não).
int _windowsNeeded(List<int> sorted) {
  var windows = 0;
  var index = 0;
  while (index < sorted.length) {
    final start = sorted[index];
    windows++;
    while (index < sorted.length &&
        sorted[index] <= start + kMusicHandWindow - 1) {
      index++;
    }
  }
  return windows;
}
