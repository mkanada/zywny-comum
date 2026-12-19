// LM03: o tempo em milissegundos de cada nota, como o Verovio o dá (timemap).
// Dart puro, sem Flutter. Quem monta o [MusicTimes] é `readMusic`
// (music_verovio.dart), do mesmo retrato do Verovio que dá as notas: o tempo
// nunca vem de uma conta do app. Aqui o milissegundo de um instante qualquer da
// peça (em semínimas) sai por interpolação entre as notas.
//
// Decisões:
// - o tempo é o da peça **escrita uma vez**: o Verovio desdobra as repetições e
//   as casas no timemap, e `readMusic` o recompõe compasso a compasso na ordem
//   da partitura (a repetição não soma tempo, a casa 2 vem logo depois da 1);
// - entre duas notas da peça o tempo é linear; fora delas, segue a inclinação
//   do par mais perto (ou o andamento, se só há uma nota).
import 'music_limits.dart';
import 'music_piece.dart';

/// Milissegundos num minuto (o andamento é em semínimas por minuto).
const double _msPerMinute = 60000;

/// Quando cada nota começa e acaba, em milissegundos (a primeira passada).
class MusicTimes {
  MusicTimes({required this.startMs, required this.endMs, this.tempoBpm});

  /// id → quando a nota começa (o `tstamp` do primeiro `on`, na peça escrita
  /// uma vez).
  final Map<String, double> startMs;

  /// id → quando a nota acaba (o `tstamp` do primeiro `off` depois do `on`).
  final Map<String, double> endMs;

  /// O primeiro `tempo` do timemap (semínimas por minuto); null se não há.
  final double? tempoBpm;

  /// Os pontos (onset, ms) de cada peça, montados na primeira vez.
  final Expando<_TempoPoints> _pointsOf = Expando<_TempoPoints>();

  /// Os milissegundos no tempo [quarters] (em semínimas) da [piece]. Entre as
  /// notas da peça, interpola; depois da última, segue o último andamento.
  /// Só as diferenças importam: o zero é o do timemap.
  double msAt(MusicPiece piece, double quarters) {
    final points = _points(piece);
    final onsets = points.onsets;
    final ms = points.ms;
    final n = onsets.length;
    if (n >= 2) {
      final i = _segmentOf(onsets, quarters);
      final x0 = onsets[i];
      final x1 = onsets[i + 1];
      final y0 = ms[i];
      final slope = (ms[i + 1] - y0) / (x1 - x0);
      return y0 + slope * (quarters - x0);
    }
    // Uma nota (ou nenhuma): só há o andamento para medir.
    final bpm = tempoBpm ?? piece.tempoBpm;
    if (bpm == null) {
      throw StateError('sem andamento para medir o tempo da peça');
    }
    final perQuarter = _msPerMinute / bpm;
    if (n == 0) return quarters * perQuarter;
    return ms[0] + (quarters - onsets[0]) * perQuarter;
  }

  /// A posição (índice) do segmento [i, i + 1] que contém [x]; fora dos
  /// extremos, o primeiro ou o último segmento (para extrapolar).
  int _segmentOf(List<double> xs, double x) {
    if (x <= xs.first) return 0;
    if (x >= xs.last) return xs.length - 2;
    var lo = 0;
    var hi = xs.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) ~/ 2;
      if (xs[mid] <= x) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  _TempoPoints _points(MusicPiece piece) {
    final cached = _pointsOf[piece];
    if (cached != null) return cached;
    final onsets = <double>[];
    final ms = <double>[];
    for (final note in piece.notes) {
      if (!note.attack) continue;
      final start = startMs[note.id];
      if (start == null) continue;
      // Notas do mesmo instante (o acorde, as duas pautas): vale a primeira.
      if (onsets.isNotEmpty &&
          note.onset - onsets.last <= kMusicTimeTolerance) {
        continue;
      }
      onsets.add(note.onset);
      ms.add(start);
    }
    final points = _TempoPoints(onsets, ms);
    _pointsOf[piece] = points;
    return points;
  }
}

/// Os pontos (onset, ms) de uma peça, em ordem de onset.
class _TempoPoints {
  const _TempoPoints(this.onsets, this.ms);
  final List<double> onsets;
  final List<double> ms;
}
