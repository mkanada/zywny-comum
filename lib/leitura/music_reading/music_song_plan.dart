// LP04: o plano da música (T18, trilha "Leitura pela música"). Dart puro, sem
// Flutter. De uma música medida (LM12), diz quem toca o quê: os ids do aluno e
// os ids que o app toca (todas as outras notas, a da introdução também), os
// compassos de cada trecho na numeração da rodada e os trechos que servem em
// cada nível.
//
// Decisões deste passo:
// - a numeração da rodada é a do `TrailPath` (anacruse colada, casas descartadas;
//   `lib/music_track/music_logical_measures.dart`), e quem a monta é quem tem o
//   documento renderizado. Aqui ela entra como um mapa id do compasso → número
//   (base 1); o compasso do trecho é o primeiro e o último da faixa, lidos desse
//   mapa, sem contar compassos aqui (o `exerciseRange` e o EX22 contam do mesmo
//   jeito);
// - o plano só existe se a numeração liga todos os compassos da peça: sem número
//   para um compasso (casa que o caminho descarta), ou com um salto de mais de um
//   número entre dois compassos vizinhos, `musicSongPlan` devolve `null`. Não se
//   inventa o compasso que falta;
// - o compasso de anacruse e o do começo dividem o número 1 (um só compasso
//   lógico), então o mapa pode repetir um número de um compasso para o seguinte.
import 'package:meta/meta.dart';

import 'music_filter1.dart';
import 'music_limits.dart';
import 'music_meter.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_runs.dart';
import 'music_verovio.dart';

/// Os compassos de uma rodada na numeração lógica: base 1, inclusivos
/// (é o que o `MeasureRange` da rodada espera).
typedef MusicBars = ({int from, int to});

/// As camadas da parte do aluno (LP23, decisão 5): a melodia, depois o baixo e a
/// quinta. Cada uma tem treino (a melodia, LP23.2 a LP23.8; o baixo, LP23.9a; a
/// quinta, LP23.9b).
enum MusicLayer { melody, bass, fifth }

/// O nível de filtro da camada [layer]: as três são o nível livre (toda figura, a
/// mão direita toda, e a nota de baixo ou a de quinta de cada compasso, LP23.9a e
/// LP23.9b).
int musicLayerLevel(MusicLayer layer) => kMusicFreeLevel;

/// O plano de uma música (ver o arquivo).
class MusicSongPlan {
  MusicSongPlan._(
    this.piece,
    this.parts,
    this.measurement,
    this.allNoteIds,
    this._logicalOf,
  );

  /// Para teste: monta o plano a partir de peças já prontas (sem o Verovio).
  @visibleForTesting
  MusicSongPlan.forTest(
    MusicPiece piece,
    MusicMeasurement measurement,
    Set<String> allNoteIds,
    Map<String, int> logicalOf,
  ) : this._(piece, musicParts(piece), measurement, allNoteIds, logicalOf);

  /// A peça já transposta, sem a introdução.
  final MusicPiece piece;

  final MusicParts parts;

  final MusicMeasurement measurement;

  /// Os ids de todas as notas da cena, a introdução incluída (`musicNoteIds`).
  final Set<String> allNoteIds;

  /// O número lógico de cada compasso da cena, pelo id dele.
  final Map<String, int> _logicalOf;

  /// Os trechos, na ordem da música.
  List<MusicSectionMeasure> get sections => measurement.sections;

  /// O número da rodada do compasso de índice [index] de [piece.measures].
  int _numberOf(int index) => _logicalOf[piece.measures[index].id]!;

  /// Os compassos do trecho [i] na numeração da rodada.
  MusicBars barsOf(int i) {
    final section = sections[i].section;
    return (from: _numberOf(section.first), to: _numberOf(section.last));
  }

  /// Os compassos da música inteira na numeração da rodada.
  MusicBars get wholeBars =>
      (from: _numberOf(0), to: _numberOf(piece.measures.length - 1));

  /// Os compassos de [first] a [last] (índices de [MusicPiece.measures],
  /// inclusivos) na numeração da rodada: o trecho de um treino (LP23.4).
  MusicBars barsOfMeasures(int first, int last) =>
      (from: _numberOf(first), to: _numberOf(last));

  /// Os índices dos trechos que servem no nível [level] (o filtro 3 passou).
  List<int> sectionsFor(int level) => [
    for (var i = 0; i < sections.length; i++)
      if (sections[i].byLevel[level]?.passed ?? false) i,
  ];

  /// Se há a etapa "a música inteira" no nível: mais de um trecho e todos
  /// servem nele (LP00, decisão 5). Confere o nível pedido, não o menor: o filtro
  /// 3 não é monotônico.
  bool hasWhole(int level) =>
      sections.length > 1 &&
      sections.every((section) => section.byLevel[level]?.passed ?? false);

  /// Os trechos do aluno do trecho [i] no nível (o 100%), na camada [layer]. A
  /// melodia é o que o nível dá; a camada do baixo (LP23.9a) põe, além dela, a
  /// nota de baixo de cada compasso do trecho, e a da quinta (LP23.9b), o baixo e a
  /// quinta (só no nível livre).
  List<MusicRun> runsOf(
    int i,
    int level, {
    MusicLayer layer = MusicLayer.melody,
  }) {
    final melody = sections[i].byLevel[level]?.runs ?? const <MusicRun>[];
    if (layer == MusicLayer.melody) return melody;
    assert(level == kMusicFreeLevel, 'a camada do baixo é só no nível livre');
    final section = sections[i].section;
    final accompaniment = layer == MusicLayer.fifth
        ? musicFifthRuns(piece, parts, section, measurement.key)
        : musicBassRuns(piece, parts, section, measurement.key);
    return [...melody, ...accompaniment]..sort(musicRunByStart);
  }

  /// Os ids do aluno no trecho [i] no nível, na camada [layer].
  Set<String> studentIdsOf(
    int i,
    int level, {
    MusicLayer layer = MusicLayer.melody,
  }) => layer == MusicLayer.melody
      ? sections[i].byLevel[level]?.studentIds ?? const {}
      : {
          for (final run in runsOf(i, level, layer: layer))
            for (final note in run.notes) note.id,
        };

  /// Os ids do aluno na música inteira na camada [layer]: a união dos trechos que
  /// servem.
  Set<String> wholeStudentIds(
    int level, {
    MusicLayer layer = MusicLayer.melody,
  }) => {
    for (final i in sectionsFor(level)) ...studentIdsOf(i, level, layer: layer),
  };

  /// Todas as notas do trecho [i] (LP24, as camadas `all` e `original`: o aluno
  /// toca tudo, o app nada), sem a divisão em trechos de mão: um trecho por
  /// pauta com nota, cada um com as notas dela na ordem da peça (o ataque, a
  /// continuação de ligadura e a apojatura; a pausa não é nota).
  List<MusicRun> everyNoteRunsOf(int i) {
    final section = sections[i].section;
    final byStaff = <int, List<MusicNote>>{};
    for (final note in piece.notes) {
      if (note.rest ||
          note.measure < section.first ||
          note.measure > section.last) {
        continue;
      }
      byStaff.putIfAbsent(note.staff, () => []).add(note);
    }
    final staves = byStaff.keys.toList()..sort();
    return [for (final staff in staves) MusicRun(staff, byStaff[staff]!)]
      ..sort(musicRunByStart);
  }

  /// Os ids de todas as notas do trecho [i] ([everyNoteRunsOf]).
  Set<String> everyNoteIdsOf(int i) => {
    for (final run in everyNoteRunsOf(i))
      for (final note in run.notes) note.id,
  };

  /// O que o app toca quando o aluno toca [student]: todas as outras notas.
  Set<String> appIdsFor(Set<String> student) => allNoteIds.difference(student);
}

/// Se a peça tem acompanhamento escrito: alguma nota na pauta de fá (LP24, as
/// camadas `all` e `original`). Vale para a peça lida do **arquivo original**
/// (o resumo a guarda, `MusicSummary.hasWrittenAccompaniment`) ou do plano dessas
/// camadas (o original, ou o MEI com os acordes gerados, LP24.4): no MEI do baixo
/// (LM16) a pauta de fá é o baixo gerado, e ela sempre tem nota.
bool musicHasWrittenAccompaniment(MusicPiece piece) =>
    piece.notes.any((note) => !note.rest && note.staff == 2);

/// O plano de uma música a partir do retrato do Verovio **transposto** (o
/// `ScoreMusicReader` com `transpose` e `xmlIdSeed: 1`) e da numeração da rodada
/// [logicalOf] (`logicalMeasureNumbers`). `null` se o filtro 1 recusa a música,
/// ou se a numeração não liga todos os compassos da peça (ver o arquivo).
///
/// [allowed] são as regras do filtro 1 que o plano não recusa (AC07: a partitura de
/// melodia e cifra não tem baixo escrito, então a regra `voices` não se aplica a
/// ela; o corte e as outras valem).
MusicSongPlan? musicSongPlan({
  required MusicVerovio source,
  required Map<String, int> logicalOf,
  MusicPartChoice choice = const MusicPartChoice(),
  Set<MusicRule> allowed = const {},
}) {
  final read = readMusic(source);
  final measurement = musicMeasure(
    read.piece,
    read.times,
    choice: choice,
    allowed: allowed,
  );
  if (!measurement.passesFilter1) return null;
  if (musicNumberingRefusal(read.piece, logicalOf) != null) return null;
  return MusicSongPlan._(
    read.piece,
    musicParts(read.piece, choice: choice),
    measurement,
    musicNoteIds(source),
    logicalOf,
  );
}

/// Por que a numeração da rodada não liga a peça (LP10, decisão do autor: a
/// música que não liga não entra na rodada, e o motivo vai ao resumo).
enum MusicNumberingRefusal {
  /// Algum compasso da peça não tem número: é a casa de 1.ª ou 2.ª passagem,
  /// que o caminho sem repetições descarta. A numeração dela fica para depois.
  casas,

  /// Os números não sobem de um em um (nem ficam, na anacruse): a numeração
  /// pulou ou voltou sem ser casa.
  salto,
}

/// A razão pela qual a numeração [logicalOf] não liga a peça, ou `null` se liga:
/// todos os compassos têm número, e de um para o seguinte o número sobe no máximo
/// um (ou fica, na anacruse).
MusicNumberingRefusal? musicNumberingRefusal(
  MusicPiece piece,
  Map<String, int> logicalOf,
) {
  int? previous;
  for (final measure in piece.measures) {
    final number = logicalOf[measure.id];
    if (number == null) return MusicNumberingRefusal.casas;
    if (previous != null && (number < previous || number > previous + 1)) {
      return MusicNumberingRefusal.salto;
    }
    previous = number;
  }
  return null;
}
