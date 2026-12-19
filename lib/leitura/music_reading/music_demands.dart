// LP23.1: o que a música pede de quem a toca, e as dificuldades raras (o corte)
// (T18/LP23, "Os itens que uma música pede" e "As dificuldades raras"). Dart
// puro, sem Flutter. Lê a melodia que o `musicParts` dá (LM04, do Verovio): nada
// aqui lê o XML. Cada item diz em que compassos (índices de `MusicPiece.measures`)
// e com quais `xml:id` do Verovio ele aparece.
//
// Itens gerais (aprendidos uma vez, valem para toda música):
// - `formula`: a fórmula diferente de 4/4 (`kMusicBaselineMeter`);
// - `nota`: a nota escrita dentro da armadura (o passo, a oitava e a alteração
//   que soa, como o `StaffNote` do LP22);
// - `alterada`: a nota com alteração fora da armadura (o acidente, incluindo o
//   bequadro que contraria a armadura);
// - `figura`: a figura diferente da semínima sem ponto nem quiáltera; uma por
//   (valor, pontos, quiáltera). A da pausa conta também;
// - `ligadura`: a nota que abre uma ligadura de valor;
// - `pausa`: a pausa da melodia (a da pauta da melodia no mesmo instante).
// Itens da música (só valem nela): `troca` (a janela de cinco teclas anda) e
// `salto` (dois ataques seguidos a uma sexta ou mais).
// LP23.9a: o baixo (a camada 2) pede os mesmos itens gerais, na nota de baixo de
// cada compasso (`musicBassDemandsOf`), e só os saltos como pontos (sem troca de
// posição: uma nota por compasso).
//
// Decisões deste passo:
// - a alteração é comparada com a armadura do começo (`key.fifths`, o `musicKeyOf`):
//   uma música que muda de armadura ganha as alteradas que são da armadura nova
//   (o hino que modula, LP23). A armadura do menor não tem exceção: o sol♯ de lá
//   menor é alterado (é "fora da armadura"); o LM07 não o conta no acidente
//   do filtro 1, mas aqui o aluno o tem de aprender;
// - a janela de posição é de `kMusicHandWindow` graus (teclas brancas), gulosa ao
//   longo da melodia: a janela fica enquanto o grau cabe nela; se não cabe, anda o
//   mínimo (o grau novo vira a ponta de baixo, ou a de cima). A alteração não
//   tira a nota da janela (a tecla preta é vizinha da branca, a mão não sai do
//   lugar). Isso difere do `covers` do LM09, que só aceita a nota sem alteração
//   que soa: aqui a janela conta os graus, não as teclas;
// - o salto é entre dois ataques seguidos (uma pausa entre eles não o desfaz) com
//   `kMusicLeapDegrees` graus ou mais; o item é do segundo ataque;
// - a troca que vem junto com um salto (o salto entra no ataque da troca ou sai
//   dele) também vira treino. Treino de troca: as `kMusicPositionTrainCount`
//   maiores (distância em graus, empate: a primeira) mais essas. O salto é sempre
//   treino. A troca junto do salto aparece como troca e como salto, na mesma
//   passagem: quem monta o treino (LP23.5) junta os dois;
// - o corte: uma rara por categoria (a mudança de armadura e as notas alteradas
//   são uma só, o cromatismo); `musicOutOfReach` é "duas ou mais raras". As notas
//   alteradas diferentes contam o passo e a alteração, não a oitava (o fá♯4 e o
//   fá♯5 são uma): a conta do LP23, que bate com os 48 hinos da tabela. O item
//   `alterada` fica por nota (a oitava onde o aluno a acha no `Ache a nota`).
import 'music_filter1.dart';
import 'music_key.dart';
import 'music_limits.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_timemap.dart';

/// Os tipos de item: os gerais (aprendidos uma vez) e os da música.
enum MusicDemandKind {
  meter,
  note,
  alteredNote,
  figure,
  tie,
  rest,
  position,
  leap,
}

/// Um item que a música pede (ver o arquivo). Os ids do Verovio só valem na carga
/// em que a música foi lida (os ids mudam a cada `loadData`): o `MusicSummary`
/// guarda o item sem eles, então neles [ids] sai vazio.
class MusicDemand {
  const MusicDemand({
    required this.kind,
    required this.key,
    required this.label,
    this.measures = const [],
    this.ids = const [],
    this.train = false,
    this.distance = 0,
  });

  final MusicDemandKind kind;

  /// A chave do item, estável para a mesma música: `nota:1:4:0:0`, `troca:12`.
  final String key;

  /// O nome em português, como o app mostra: "fá♯4", "colcheia pontuada".
  final String label;

  /// Os compassos em que o item aparece (índices de `MusicPiece.measures`), em
  /// ordem e sem repetir.
  final List<int> measures;

  /// Os `xml:id` do Verovio das notas do item (vazio no que sai do resumo).
  final List<String> ids;

  /// O item vira treino (LP23): a troca maior ou junta a um salto, e o salto.
  final bool train;

  /// Na troca, quantos graus a janela andou; zero nos outros.
  final int distance;

  /// Um item geral: aprendido uma vez, vale para toda música.
  bool get general =>
      kind != MusicDemandKind.position && kind != MusicDemandKind.leap;

  /// O mesmo item sem os ids (o que o resumo guarda).
  MusicDemand withoutIds() => MusicDemand(
    kind: kind,
    key: key,
    label: label,
    measures: measures,
    train: train,
    distance: distance,
  );
}

/// As dificuldades raras (o corte, LP23): uma por categoria.
enum MusicRare { tuplet, chromatic, meter, range, speed }

/// Uma rara encontrada na música e o que a partitura tem, em português.
class MusicRareFound {
  const MusicRareFound(this.rare, this.detail);

  final MusicRare rare;

  /// O motivo, como a tela o diz: "quiáltera (compasso 3)", "troca de fórmula".
  final String detail;
}

/// Os nomes dos passos (0 = dó … 6 = si), com a grafia do app.
const List<String> _stepNames = ['dó', 'ré', 'mi', 'fá', 'sol', 'lá', 'si'];

/// Os nomes das figuras pelo `dur` do MEI; o resto sai como "figura de 1/N".
const Map<int, String> _figureNames = {
  0: 'breve',
  1: 'semibreve',
  2: 'mínima',
  4: 'semínima',
  8: 'colcheia',
  16: 'semicolcheia',
  32: 'fusa',
  64: 'semifusa',
};

/// Os nomes dos intervalos pelo número de graus + 1 (5 graus é a sexta).
const Map<int, String> _intervalNames = {
  6: 'sexta',
  7: 'sétima',
  8: 'oitava',
  9: 'nona',
  10: 'décima',
};

/// Os passos com sustenido e bemol na armadura, na ordem em que a armadura os põe
/// (como o `_sharpSteps` e o `_flatSteps` do LM07).
const List<int> _sharpSteps = [3, 0, 4, 1, 5, 2, 6];
const List<int> _flatSteps = [6, 2, 5, 1, 4, 0, 3];

/// Os itens que a melodia de [piece] pede, na armadura [key] (a do começo): os
/// gerais primeiro, na ordem em que aparecem, e depois os da música, na ordem
/// dos ataques.
List<MusicDemand> musicDemandsOf(
  MusicPiece piece,
  MusicParts parts,
  MusicKey key,
) {
  final attacks = _attacksOf(parts);
  final rests = _restsOf(piece, parts);
  final buckets = <String, _Bucket>{};
  _addMeters(piece, buckets);
  for (final note in attacks) {
    _addNote(note, key, buckets);
  }
  for (final rest in rests) {
    _bucket(buckets, MusicDemandKind.rest, 'pausa', 'pausa').add(rest);
    _addFigure(rest, buckets);
  }
  return [
    for (final bucket in buckets.values) bucket.build(),
    ..._musicItems(piece, attacks),
  ];
}

/// As raras da música (o corte, LP23), uma por categoria, na ordem do enum
/// [MusicRare]. Vazio = nenhuma rara.
List<MusicRareFound> musicRaresOf(
  MusicPiece piece,
  MusicParts parts,
  MusicKey key,
  MusicTimes times,
) {
  final attacks = _attacksOf(parts);
  final melodyNotes = [...attacks, ..._restsOf(piece, parts)];
  final rares = <MusicRareFound>[];
  final tuplet = _firstTupletOrFusa(piece, melodyNotes);
  if (tuplet != null) rares.add(tuplet);
  final chromatic = _chromaticDetail(piece, attacks, key);
  if (chromatic != null) {
    rares.add(MusicRareFound(MusicRare.chromatic, chromatic));
  }
  final meter = _meterDetail(piece);
  if (meter != null) rares.add(MusicRareFound(MusicRare.meter, meter));
  final range = musicMelodyRange(parts);
  if (range > kMusicRareRangeDegrees) {
    rares.add(MusicRareFound(MusicRare.range, 'extensão de $range graus'));
  }
  // A velocidade é a `notas_s` do CSV, com duas casas: 3,004 é 3,00, não é rara.
  final speed = double.parse(
    musicMelodySpeed(piece, parts, times).perSecond.toStringAsFixed(2),
  );
  if (speed > kMusicRareNotesPerSecond) {
    rares.add(
      MusicRareFound(MusicRare.speed, '${_decimal(speed)} notas por segundo'),
    );
  }
  return rares;
}

/// O corte (LP23): a música está fora de alcance com [kMusicRaresOutOfReach]
/// raras ou mais. [rares] é o que [musicRaresOf] achou.
bool musicOutOfReach(List<MusicRareFound> rares) =>
    rares.length >= kMusicRaresOutOfReach;

/// Os itens que o baixo de [piece] pede (LP23.9a), na armadura [key]: a nota de
/// baixo de cada compasso (a mais grave da pauta de fá, `parts.bass`), com as
/// figuras e as notas alteradas dela, e os saltos (sexta ou mais) entre dois
/// compassos seguidos. Sem troca de posição: uma nota por compasso. Os ids do
/// Verovio são os de [parts] (a carga em que a música foi lida).
List<MusicDemand> musicBassDemandsOf(
  MusicPiece piece,
  MusicParts parts,
  MusicKey key,
) {
  final attacks = _bassAttacksOf(parts);
  final buckets = <String, _Bucket>{};
  for (final note in attacks) {
    _addNote(note, key, buckets);
  }
  final degrees = [for (final note in attacks) note.diatonic!];
  return [
    for (final bucket in buckets.values) bucket.build(),
    for (final i in _leapsOf(degrees)) _leapDemand(attacks, degrees, i),
  ];
}

/// Os itens que a quinta de [piece] pede (LP23.9b), na armadura [key]: a nota de
/// quinta de cada compasso (a outra nota do acorde de baixo e quinta, LM16), com as
/// figuras e as notas alteradas dela, e os saltos da quinta que não são saltos do
/// baixo (no mesmo ataque). O que o baixo já pede com a mesma chave (a nota, a
/// figura, a alteração) não entra de novo: o aluno o aprende uma vez. Os ids são os
/// de [parts] (a carga do MEI derivado, com a quinta).
List<MusicDemand> musicFifthDemandsOf(
  MusicPiece piece,
  MusicParts parts,
  MusicKey key,
) {
  final pairs = _fifthPairsOf(piece, parts);
  final fifths = [for (final pair in pairs) pair.fifth];
  final buckets = <String, _Bucket>{};
  for (final fifth in fifths) {
    _addNote(fifth, key, buckets);
  }
  final bassKeys = {
    for (final demand in musicBassDemandsOf(piece, parts, key))
      if (demand.general) demand.key,
  };
  final degrees = [for (final fifth in fifths) fifth.diatonic!];
  final bassLeaps = _leapsOf([for (final pair in pairs) pair.bottom.diatonic!]);
  return [
    for (final bucket in buckets.values)
      if (!bassKeys.contains(bucket.key)) bucket.build(),
    for (final i in _leapsOf(degrees))
      if (!bassLeaps.contains(i)) _leapDemand(fifths, degrees, i),
  ];
}

/// Os pares (a nota de baixo, a quinta) de cada ataque do baixo que tem quinta
/// (LP23.9b): a quinta é a outra nota do acorde de LM16 (`musicChordMate`).
List<({MusicNote bottom, MusicNote fifth})> _fifthPairsOf(
  MusicPiece piece,
  MusicParts parts,
) => [
  for (final event in parts.bass)
    if (event.bottom case final bottom?
        when bottom.attack && bottom.diatonic != null)
      if (musicChordMate(piece, bottom) case final fifth?
          when fifth.diatonic != null)
        (bottom: bottom, fifth: fifth),
];

// --- os itens gerais ---

/// Um item em construção: as notas (ou compassos) que o formam.
class _Bucket {
  _Bucket(this.kind, this.key, this.label);

  final MusicDemandKind kind;
  final String key;
  final String label;
  final Set<int> measures = {};
  final List<String> ids = [];

  void add(MusicNote note) {
    measures.add(note.measure);
    ids.add(note.id);
  }

  void addMeasure(int index) => measures.add(index);

  MusicDemand build() => MusicDemand(
    kind: kind,
    key: key,
    label: label,
    measures: measures.toList()..sort(),
    ids: ids,
  );
}

_Bucket _bucket(
  Map<String, _Bucket> buckets,
  MusicDemandKind kind,
  String key,
  String label,
) => buckets.putIfAbsent(key, () => _Bucket(kind, key, label));

void _addMeters(MusicPiece piece, Map<String, _Bucket> buckets) {
  for (final meter in piece.meters) {
    if (meter == kMusicBaselineMeter) continue;
    final bucket = _bucket(
      buckets,
      MusicDemandKind.meter,
      'formula:$meter',
      'fórmula $meter',
    );
    for (var i = 0; i < piece.measures.length; i++) {
      if (piece.measures[i].meter == meter) bucket.addMeasure(i);
    }
  }
}

void _addNote(MusicNote note, MusicKey key, Map<String, _Bucket> buckets) {
  final step = note.step!;
  final octave = note.octave!;
  final spot = '${note.staff}:$octave:$step:${note.alter}';
  if (musicIsAltered(note, key)) {
    _bucket(
      buckets,
      MusicDemandKind.alteredNote,
      'alterada:$spot',
      _pitchLabel(note, natural: true),
    ).add(note);
  } else {
    _bucket(
      buckets,
      MusicDemandKind.note,
      'nota:$spot',
      _pitchLabel(note),
    ).add(note);
  }
  if (note.tieStart) {
    _bucket(
      buckets,
      MusicDemandKind.tie,
      'ligadura',
      'ligadura de valor',
    ).add(note);
  }
  _addFigure(note, buckets);
}

/// A figura da nota (ou pausa) que não é a semínima sem ponto nem quiáltera. A
/// pausa de compasso (`dur` 0) não tem figura: conta como pausa.
void _addFigure(MusicNote note, Map<String, _Bucket> buckets) {
  if (note.rest && note.dur == 0) return;
  if (note.dur == kMusicBaselineDur && note.dots == 0 && !note.tuplet) return;
  final key = 'figura:${note.dur}:${note.dots}:${note.tuplet ? 'q' : ''}';
  _bucket(buckets, MusicDemandKind.figure, key, _figureLabel(note)).add(note);
}

// --- os itens da música ---

/// Uma troca de janela: o ataque (índice em [attacks]) em que a mão anda, e
/// quantos graus.
class _Change {
  const _Change(this.index, this.distance);

  final int index;
  final int distance;
}

List<MusicDemand> _musicItems(MusicPiece piece, List<MusicNote> attacks) {
  final degrees = [for (final note in attacks) note.diatonic!];
  final changes = _positionChanges(degrees);
  final leaps = _leapsOf(degrees);
  final trained = _trainedChanges(changes, leaps);
  final items =
      <(int, MusicDemand)>[
        for (final change in changes)
          (
            change.index,
            MusicDemand(
              kind: MusicDemandKind.position,
              key: 'troca:${change.index}',
              label: 'troca de posição, ${_degreesText(change.distance)}',
              measures: _measuresOf([
                attacks[change.index - 1],
                attacks[change.index],
              ]),
              ids: [attacks[change.index - 1].id, attacks[change.index].id],
              train: trained.contains(change.index),
              distance: change.distance,
            ),
          ),
        for (final i in leaps) (i, _leapDemand(attacks, degrees, i)),
      ]..sort(
        (a, b) =>
            a.$1 != b.$1 ? a.$1 - b.$1 : a.$2.kind.index - b.$2.kind.index,
      );
  return [for (final item in items) item.$2];
}

/// Os índices dos ataques que pulam uma sexta ou mais em relação ao anterior (o
/// salto, ver o arquivo). [degrees] são os graus diatônicos dos ataques.
Set<int> _leapsOf(List<int> degrees) => {
  for (var i = 1; i < degrees.length; i++)
    if ((degrees[i] - degrees[i - 1]).abs() >= kMusicLeapDegrees) i,
};

/// O item do salto que chega no ataque [i] (de [attacks]), de [degrees].
MusicDemand _leapDemand(List<MusicNote> attacks, List<int> degrees, int i) =>
    MusicDemand(
      kind: MusicDemandKind.leap,
      key: 'salto:$i',
      label: 'salto de ${_leapName((degrees[i] - degrees[i - 1]).abs())}',
      measures: _measuresOf([attacks[i - 1], attacks[i]]),
      ids: [attacks[i - 1].id, attacks[i].id],
      train: true,
    );

/// A janela gulosa ao longo dos graus da melodia (ver o arquivo). Começa na
/// primeira nota, na ponta de baixo.
List<_Change> _positionChanges(List<int> degrees) {
  final changes = <_Change>[];
  if (degrees.isEmpty) return changes;
  const span = kMusicHandWindow - 1;
  var low = degrees.first;
  for (var i = 1; i < degrees.length; i++) {
    final degree = degrees[i];
    if (degree >= low && degree <= low + span) continue;
    final next = degree < low ? degree : degree - span;
    changes.add(_Change(i, (next - low).abs()));
    low = next;
  }
  return changes;
}

/// Quantos graus (no singular quando é um só).
String _degreesText(int n) => n == 1 ? '1 grau' : '$n graus';

/// As trocas que viram treino: as maiores (até [kMusicPositionTrainCount]) e as
/// que vêm junto de um salto (o salto no ataque da troca, ou no seguinte).
Set<int> _trainedChanges(List<_Change> changes, Set<int> leaps) {
  final biggest = [...changes]
    ..sort(
      (a, b) => b.distance != a.distance
          ? b.distance - a.distance
          : a.index - b.index,
    );
  return {
    for (final change in biggest.take(kMusicPositionTrainCount)) change.index,
    for (final change in changes)
      if (leaps.contains(change.index) || leaps.contains(change.index + 1))
        change.index,
  };
}

// --- as raras ---

/// A primeira figura de quiáltera (ou de fusa, como a melodia que a tem é rara)
/// no tempo da música; null se não há.
MusicRareFound? _firstTupletOrFusa(MusicPiece piece, List<MusicNote> notes) {
  final rare = notes.where(
    (note) => note.tuplet || note.dur >= kMusicRareFusaDur,
  );
  if (rare.isEmpty) return null;
  final first = rare.reduce((a, b) => a.onset <= b.onset ? a : b);
  final what = first.tuplet ? 'quiáltera' : 'fusa';
  return MusicRareFound(
    MusicRare.tuplet,
    '$what (compasso ${piece.measures[first.measure].label})',
  );
}

/// O motivo do cromatismo ou da modulação, ou null: a mudança de armadura, e as
/// notas alteradas diferentes acima de [kMusicRareAlteredNotes].
String? _chromaticDetail(
  MusicPiece piece,
  List<MusicNote> attacks,
  MusicKey key,
) {
  // Notas alteradas diferentes são passo e alteração (fá♯ em qualquer oitava é
  // um): é a conta do LP23 (33 hinos com mais de 3, 48 com cromatismo).
  final altered = {
    for (final note in attacks)
      if (musicIsAltered(note, key)) '${note.step}:${note.alter}',
  };
  final reasons = [
    if (piece.keyChanges > 0) 'muda de armadura',
    if (altered.length > kMusicRareAlteredNotes)
      '${altered.length} notas alteradas diferentes',
  ];
  return reasons.isEmpty ? null : reasons.join('; ');
}

/// O motivo da fórmula rara, ou null: a troca de fórmula, e a fórmula que não
/// está em [kMusicRareMeters].
String? _meterDetail(MusicPiece piece) {
  final reasons = [
    if (piece.meters.length > 1) 'troca de fórmula',
    for (final meter in piece.meters)
      if (!kMusicRareMeters.contains(meter)) 'compasso $meter',
  ];
  return reasons.isEmpty ? null : reasons.join('; ');
}

// --- a melodia, as notas e os nomes ---

/// Os ataques da melodia com altura, em ordem: a nota que ataca de cada evento.
List<MusicNote> _attacksOf(MusicParts parts) => [
  for (final event in parts.melody)
    for (final note in event.notes)
      if (note.attack && note.diatonic != null) note,
];

/// As notas de baixo com ataque e altura, em ordem: a mais grave de cada evento da
/// pauta de fá (o acorde de baixo e quinta, LM16, dá só a de baixo).
List<MusicNote> _bassAttacksOf(MusicParts parts) {
  final notes = <MusicNote>[];
  for (final event in parts.bass) {
    final note = event.bottom;
    if (note != null && note.attack && note.diatonic != null) notes.add(note);
  }
  return notes;
}

/// As pausas da melodia: as da pauta da melodia no instante de um evento de pausa.
List<MusicNote> _restsOf(MusicPiece piece, MusicParts parts) {
  final onsets = {
    for (final event in parts.melody)
      if (event.rest) event.onset,
  };
  if (onsets.isEmpty) return const [];
  final staff = parts.melodyFrom.staff;
  return [
    for (final note in piece.notes)
      if (note.rest &&
          !note.grace &&
          note.staff == staff &&
          onsets.contains(note.onset))
        note,
  ];
}

/// Se a nota tem alteração fora da armadura [key] (a do começo): o item `alterada`
/// (LP23.6), que a parte do aluno toca mas o "Ache a nota" pré-música não pede.
bool musicIsAltered(MusicNote note, MusicKey key) =>
    note.alter != _keyAlter(key.fifths, note.step!);

/// A alteração que a armadura de [fifths] dá ao passo [step]: +1 sustenido, −1
/// bemol, 0 natural. Igual à do LM07 (`music_filter1.dart`).
int _keyAlter(int fifths, int step) {
  if (fifths > 0 && _sharpSteps.take(fifths).contains(step)) return 1;
  if (fifths < 0 && _flatSteps.take(-fifths).contains(step)) return -1;
  return 0;
}

List<int> _measuresOf(List<MusicNote> notes) =>
    ({for (final note in notes) note.measure}.toList()..sort());

/// O nome de uma nota: "fá♯4"; com [natural], o bequadro (♮) aparece quando a
/// alteração é zero (o bequadro contra a armadura).
String _pitchLabel(MusicNote note, {bool natural = false}) {
  final sign = switch (note.alter) {
    0 => natural ? '♮' : '',
    1 => '♯',
    -1 => '♭',
    2 => '𝄪',
    -2 => '𝄫',
    _ => '',
  };
  return '${_stepNames[note.step!]}$sign${note.octave}';
}

String _figureLabel(MusicNote note) {
  final name = _figureNames[note.dur] ?? 'figura de 1/${note.dur}';
  final dots = switch (note.dots) {
    0 => '',
    1 => ' pontuada',
    2 => ' com dois pontos',
    _ => ' com ${note.dots} pontos',
  };
  return '$name$dots${note.tuplet ? ' em quiáltera' : ''}';
}

String _leapName(int degrees) {
  final interval = degrees + 1;
  return _intervalNames[interval] ?? '$interval\u00aa'; // 11ª, 12ª…
}

/// Um número com duas casas decimais e vírgula: "3,13".
String _decimal(double value) => value.toStringAsFixed(2).replaceAll('.', ',');
