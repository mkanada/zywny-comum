// LM12: o medidor (T18, "O medidor: a partir de que nível uma música serve").
// Dart puro, sem Flutter. Junta os filtros 1, 2 e 3 numa função só: dada uma
// música já transposta (LM05), diz o filtro 1, os trechos e, para cada trecho, o
// primeiro nível (M1 a M5) em que ele serve.
//
// Decisões deste passo:
// - o filtro 2 não é chamado à parte: sai de dentro de `musicStudentRuns` (LM11),
//   que já o usa; a medida não guarda as candidatas;
// - `wholeLevel` é o menor nível em que todos os trechos servem, e null se algum
//   trecho nunca serve;
// - a música que o filtro 1 recusa fica com `sections` vazio e sem nível.
import 'music_filter1.dart';
import 'music_filter3.dart';
import 'music_hand.dart';
import 'music_key.dart';
import 'music_limits.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_runs.dart';
import 'music_sections.dart';
import 'music_timemap.dart';

/// Um trecho da música medido nos cinco níveis.
class MusicSectionMeasure {
  const MusicSectionMeasure(this.section, this.hands, this.byLevel);

  /// O trecho (índices de compasso).
  final MusicSection section;

  /// A posição das duas mãos no trecho (LM09).
  final ({MusicHand right, MusicHand left}) hands;

  /// O veredito do filtro 3 em cada nível, de 1 a [kMusicFreeLevel] (os M1 a M5 e
  /// o nível livre, LP23.2).
  final Map<int, MusicFilter3> byLevel;

  /// O primeiro nível M (1 a 5) em que o trecho serve; null se nenhum serve. O
  /// nível livre não entra: é a escada da tela, e a música já não é filtrada por
  /// ela (LP23.2).
  int? get firstLevel {
    for (var level = 1; level <= kMusicLevels; level++) {
      if (byLevel[level]?.passed ?? false) return level;
    }
    return null;
  }
}

/// A medida de uma música: o tom, o filtro 1 e, se ele passa, os trechos.
class MusicMeasurement {
  const MusicMeasurement({
    required this.key,
    required this.filter1,
    required this.sections,
  });

  /// O tom (LM05), já com o modo deduzido do fim.
  final MusicKey key;

  /// As recusas do filtro 1; vazio quando a música passa.
  final List<MusicRejection> filter1;

  /// Os trechos medidos; vazio quando o filtro 1 recusa.
  final List<MusicSectionMeasure> sections;

  /// A música passa no filtro 1.
  bool get passesFilter1 => filter1.isEmpty;

  /// O menor nível em que algum trecho serve (a música entra na trilha); null se
  /// nenhum serve.
  int? get firstLevel {
    int? best;
    for (final section in sections) {
      final level = section.firstLevel;
      if (level != null && (best == null || level < best)) best = level;
    }
    return best;
  }

  /// O menor nível M (1 a 5) em que todos os trechos servem (a música inteira);
  /// null se algum trecho nunca serve, ou se não há trecho.
  int? get wholeLevel {
    if (sections.isEmpty) return null;
    for (var level = 1; level <= kMusicLevels; level++) {
      final all = sections.every(
        (section) => section.byLevel[level]?.passed ?? false,
      );
      if (all) return level;
    }
    return null;
  }
}

/// Mede uma peça **já transposta** (LM05) para dó maior ou lá menor: o filtro 1,
/// e, se ele passa, os trechos e o primeiro nível em que cada um serve.
MusicMeasurement musicMeasure(
  MusicPiece piece,
  MusicTimes times, {
  MusicPartChoice choice = const MusicPartChoice(),
  Set<MusicRule> allowed = const {},
}) {
  final parts = musicParts(piece, choice: choice);
  final key = musicKeyOf(piece, parts);
  final rejections = musicFilter1(piece, parts, key, times);
  // As regras de [allowed] não recusam (a partitura de melodia e cifra não tem
  // baixo escrito); as outras, sim, e então a medida não tem trechos.
  if (rejections.any((rejection) => !allowed.contains(rejection.rule))) {
    return MusicMeasurement(key: key, filter1: rejections, sections: const []);
  }
  final sections = [
    for (final section in musicSections(piece, parts))
      _measureSection(piece, parts, section),
  ];
  return MusicMeasurement(key: key, filter1: const [], sections: sections);
}

/// Um trecho nos seis níveis (M1 a M5 e o livre): a posição das mãos e o filtro 3
/// de cada um.
MusicSectionMeasure _measureSection(
  MusicPiece piece,
  MusicParts parts,
  MusicSection section,
) => MusicSectionMeasure(section, musicHandsOf(piece, parts, section), {
  for (var level = 1; level <= kMusicFreeLevel; level++)
    level: musicFilter3(
      piece,
      parts,
      section,
      musicStudentRuns(piece, parts, section, level),
      level: level,
    ),
});
