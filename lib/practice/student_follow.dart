// JZ13b: o aluno toca no tempo dele (o `rubato` do `play-score`). O casamento é
// só por ordem e altura, sem janela de tempo, em Dart puro: cada tecla tocada
// casa, no máximo, com uma nota escrita, e a ordem dos ataques escritos não
// volta. Nota errada, a mais e faltante continuam contando. Quem marca o tempo
// e acaba a rodada é a `PracticeCubit` (`followStudent`).

import 'package:flutter/foundation.dart';
import 'package:zywny_audio/performance_track.dart';

/// Pontos de uma nota casada e de uma nota escrita que ficou para trás. Uma
/// tecla sozinha pula no máximo uma nota escrita (10 − 6): quem pulou uma é
/// achado na hora, e um salto maior só vale quando as teclas seguintes o
/// confirmam. Assim uma errada que coincide com uma nota lá na frente não leva
/// o cursor nem engole o que o aluno ainda vai tocar.
const int _kMatchScore = 10;
const int _kSkipScore = 6;

/// Teto de notas diferentes num ataque (uma tecla por dedo): o estado do
/// casamento cresce com 2 elevado a isso.
const int _kMaxChordPitches = 10;

/// Um ataque escrito do aluno: as alturas que soam juntas.
class FollowGroup {
  FollowGroup({required this.onMs, required this.notes, this.free = const {}});

  /// Os ataques de [events] das pautas [staves], na ordem do escrito. O
  /// ornamento que não se cobra não vira alvo: a altura dele só é perdoada
  /// ([free]) no ataque mais perto.
  static List<FollowGroup> fromEvents(
    Iterable<SoundEvent> events, {
    required Set<int> staves,
  }) {
    final charged = [
      for (final e in events)
        if (staves.contains(e.staff) && !e.ornament && !e.byApp) e,
    ]..sort((a, b) => a.onMs.compareTo(b.onMs));
    final groups = <List<SoundEvent>>[];
    for (final e in charged) {
      if (groups.isNotEmpty && e.onMs - groups.last.first.onMs < 1) {
        groups.last.add(e);
      } else {
        groups.add([e]);
      }
    }
    final free = [for (final _ in groups) <int>{}];
    for (final e in events) {
      if (!e.ornament || !staves.contains(e.staff) || groups.isEmpty) continue;
      var near = 0;
      for (var g = 1; g < groups.length; g++) {
        if ((groups[g].first.onMs - e.onMs).abs() <
            (groups[near].first.onMs - e.onMs).abs()) {
          near = g;
        }
      }
      free[near].add(e.pitch);
    }
    return [
      for (var g = 0; g < groups.length; g++)
        FollowGroup(
          onMs: groups[g].first.onMs,
          notes: groups[g],
          free: free[g],
        ),
    ];
  }

  final double onMs;
  final List<SoundEvent> notes;

  /// Alturas perdoadas aqui (os ornamentos que não se cobram).
  final Set<int> free;

  late final List<int> pitches = [
    ...{for (final e in notes) e.pitch},
  ].take(_kMaxChordPitches).toList();
}

/// O que uma tecla tocada casou: o ataque e a altura.
typedef FollowMatch = ({int group, int pitch});

/// O casamento, nota a nota: [add] a cada tecla, [matches] a qualquer hora.
///
/// É o alinhamento de maior pontuação entre o tocado e o escrito. O estado é o
/// ataque em que a última tecla casada caiu e quais alturas dele já saíram, de
/// modo que o acorde arpejado (em qualquer ordem) casa inteiro.
class StudentFollower {
  StudentFollower(this.groups) {
    var offset = 0;
    var cum = 0;
    for (final group in groups) {
      _offset.add(offset);
      _cum.add(cum);
      offset += 1 << group.pitches.length;
      cum += group.pitches.length;
    }
    _states = offset + 1;
    _scores = List.filled(_states, _unreached);
    _scores[0] = 0;
  }

  final List<FollowGroup> groups;

  static const int _unreached = -0x40000000;

  /// Estado 0: nada casado. Os demais: `1 + _offset[g] + máscara`.
  late final int _states;
  final List<int> _offset = [];
  final List<int> _cum = [];
  late List<int> _scores;

  /// Por tecla, o estado anterior de cada estado; -1 é "a tecla não casou".
  final List<List<int>> _back = [];
  final List<int> _pitches = [];

  int _best = 0;

  int get played => _pitches.length;

  /// Toca [pitch]. Devolve o que ela casou no melhor alinhamento de agora, ou
  /// `null` (errada, a mais ou ornamento).
  FollowMatch? add(int pitch) {
    final next = List.of(_scores);
    final back = List.filled(_states, -1);
    // O melhor "antes do ataque g": o que sobrou sem tocar conta até ele.
    var prefix = _scores[0];
    var prefixState = 0;
    for (var g = 0; g < groups.length; g++) {
      final pitches = groups[g].pitches;
      final base = 1 + _offset[g];
      final bit = pitches.indexOf(pitch);
      if (bit >= 0) {
        final enter = prefix - _kSkipScore * _cum[g] + _kMatchScore;
        final first = base + (1 << bit);
        if (enter > next[first]) {
          next[first] = enter;
          back[first] = prefixState;
        }
        for (var mask = 1; mask < (1 << pitches.length); mask++) {
          if (mask & (1 << bit) != 0) continue;
          final score = _scores[base + mask] + _kMatchScore;
          final to = base + (mask | (1 << bit));
          if (score > next[to]) {
            next[to] = score;
            back[to] = base + mask;
          }
        }
      }
      for (var mask = 1; mask < (1 << pitches.length); mask++) {
        final score = _scores[base + mask];
        if (score <= _unreached) continue;
        final left = pitches.length - _bits(mask);
        final rest =
            score -
            _kSkipScore * left +
            _kSkipScore * (_cum[g] + pitches.length);
        if (rest > prefix) {
          prefix = rest;
          prefixState = base + mask;
        }
      }
    }
    _scores = next;
    _back.add(back);
    _pitches.add(pitch);
    _best = 0;
    for (var s = 1; s < _states; s++) {
      if (_scores[s] > _scores[_best]) _best = s;
    }
    if (back[_best] < 0) return null;
    return (group: _groupOf(_best), pitch: pitch);
  }

  /// O que cada tecla casou, na ordem em que foram tocadas, pelo melhor
  /// alinhamento de agora.
  List<FollowMatch?> get matches {
    final out = List<FollowMatch?>.filled(_pitches.length, null);
    var state = _best;
    for (var i = _pitches.length - 1; i >= 0; i--) {
      final from = _back[i][state];
      if (from < 0) continue;
      out[i] = (group: _groupOf(state), pitch: _pitches[i]);
      state = from;
    }
    return out;
  }

  /// O ataque que o aluno vai tocar agora: o da última tecla casada, se ainda
  /// falta nota dele, ou o seguinte. `groups.length` depois do último.
  int get cursor {
    if (_best == 0) return 0;
    final g = _groupOf(_best);
    final full = (1 << groups[g].pitches.length) - 1;
    return _best - 1 - _offset[g] == full ? g + 1 : g;
  }

  /// A última nota do último ataque já saiu.
  bool get complete => groups.isNotEmpty && cursor >= groups.length;

  /// Chegou ao fim sem deixar nota escrita para trás. Só assim o fim é certo:
  /// com nota pulada, o aluno ainda pode estar no meio.
  bool get completeWithoutSkips =>
      complete &&
      matches.nonNulls.length == _cum.last + groups.last.pitches.length;

  /// [pitch] é um ornamento perdoado perto do cursor.
  bool forgives(int pitch) {
    for (var g = cursor - 1; g <= cursor; g++) {
      if (g >= 0 && g < groups.length && groups[g].free.contains(pitch)) {
        return true;
      }
    }
    return false;
  }

  int _groupOf(int state) {
    var low = 0, high = groups.length - 1;
    while (low < high) {
      final mid = (low + high + 1) >> 1;
      if (1 + _offset[mid] <= state) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return low;
  }

  static int _bits(int mask) {
    var n = 0;
    for (var m = mask; m != 0; m &= m - 1) {
      n++;
    }
    return n;
  }
}

/// Uma tecla do aluno com o instante dela e o casamento: o que
/// [followStudent] devolve.
@immutable
class FollowResult {
  const FollowResult({required this.played, required this.missed});

  /// Na ordem tocada; `null` é errada ou a mais.
  final List<FollowMatch?> played;

  /// As notas escritas que ninguém tocou.
  final List<SoundEvent> missed;
}

/// O casamento inteiro de [pitches] (na ordem tocada) sobre [groups].
FollowResult followStudent(List<FollowGroup> groups, List<int> pitches) {
  final follower = StudentFollower(groups);
  for (final pitch in pitches) {
    follower.add(pitch);
  }
  final matches = follower.matches;
  final hit = {for (final m in matches) ?m};
  return FollowResult(
    played: matches,
    missed: [
      for (var g = 0; g < groups.length; g++)
        for (final e in groups[g].notes)
          if (!hit.contains((group: g, pitch: e.pitch))) e,
    ],
  );
}
