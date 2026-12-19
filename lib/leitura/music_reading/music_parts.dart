// LM04: a melodia e o baixo de uma música (T18, decisão 16). Dart puro, sem
// Flutter. Entra o [MusicPiece] do LM02; os filtros leem os eventos daqui.
//
// Decisões deste passo:
// - a melodia é **a nota mais alta de cada momento** da pauta de sol (1): sem
//   `layer` escolhida, todas as vozes da pauta entram juntas (acorde ou duas
//   vozes não recusam a música), e cada evento da melodia guarda só a nota
//   mais aguda. Uma nota nova que fica **abaixo** de outra, mais aguda, que
//   ainda soa não é melodia (a voz de baixo que se mexe sob a nota segurada) e
//   o evento some; as notas que ficam de fora o app toca. Com `layer` escolhida
//   pelo aluno, só aquela voz (e dela, a nota mais alta);
// - o baixo é **a nota mais baixa de cada momento** da pauta de fá (2), pela
//   mesma conta (decidido em 09/11/2026): as vozes juntas, só a nota mais
//   grave por evento, e a nota nova mais **aguda** sob uma mais grave que ainda
//   soa não é baixo; a quinta e o resto o app toca. Com `layer` escolhida, só
//   aquela voz;
// - `melodyFrom` e `bassFrom` guardam a layer de maior (melodia) e de menor
//   (baixo) média de grau diatônico dos ataques (empate: a de número menor), e
//   são só informativas quando a linha junta as vozes;
// - pauta com uma layer só com ataque: é ela; pauta sem ataque nenhum: a layer
//   de número menor que tem notas (uma pausa, por exemplo); pauta sem nota
//   nenhuma: a layer 1, e a linha sai vazia;
// - uma layer escolhida pelo aluno (`MusicLineChoice.layer`) vale sem conferir
//   a média;
// - a apojatura (`grace`) não entra nos eventos; a nota de continuação de
//   ligadura (`tieEnd`) entra, mas sem ataque;
// - o `length` de um evento é o maior `length` das notas e pausas dele (a
//   pausa também conta, e é ela que dá o tamanho de um evento de pausa); cada
//   nota tem a sua figura, não a soma da ligadura;
// - o evento é agrupado pelo `onset`, com a tolerância de `kMusicTimeTolerance`.
import 'music_limits.dart';
import 'music_piece.dart';

/// A pauta de sol (a melodia, por convenção).
const int _trebleStaff = 1;

/// A pauta de fá (o baixo, por convenção).
const int _bassStaff = 2;

/// A layer usada quando a pauta não tem nenhuma nota.
const int _defaultLayer = 1;

/// A pauta e a voz (layer) de uma linha; `layer` null quer dizer pela convenção.
class MusicLineChoice {
  const MusicLineChoice(this.staff, [this.layer]);

  /// 1 = pauta de sol, 2 = pauta de fá.
  final int staff;

  /// O n da `<layer>` escolhida pelo aluno, ou null para a convenção.
  final int? layer;
}

/// A escolha guardada de uma música (decisão 16 do T18): a pauta e a voz da
/// melodia e do baixo.
class MusicPartChoice {
  const MusicPartChoice({
    this.melody = const MusicLineChoice(_trebleStaff),
    this.bass = const MusicLineChoice(_bassStaff),
  });

  final MusicLineChoice melody;
  final MusicLineChoice bass;
}

/// Um instante de uma linha: as notas que começam juntas nela (um acorde tem
/// várias; a pausa, nenhuma).
class MusicEvent {
  const MusicEvent(this.onset, this.length, this.measure, this.notes);

  /// Onde o evento começa, em semínimas.
  final double onset;

  /// Quanto dura, em semínimas (o maior das notas e pausas do evento).
  final double length;

  /// O índice do compasso da primeira nota (ou pausa) do evento.
  final int measure;

  /// As notas com altura do evento, da mais grave à mais aguda. Vazia na pausa.
  final List<MusicNote> notes;

  /// Pausa: o evento não tem nota com altura.
  bool get rest => notes.isEmpty;

  /// O evento tem ao menos uma nota que ataca (não é continuação de ligadura).
  bool get attack => notes.any((note) => note.attack);

  /// A nota mais aguda, ou null na pausa.
  MusicNote? get top => notes.isEmpty ? null : notes.last;

  /// A nota mais grave, ou null na pausa.
  MusicNote? get bottom => notes.isEmpty ? null : notes.first;

  /// Onde o evento acaba, em semínimas.
  double get end => onset + length;
}

/// A melodia e o baixo de uma música.
class MusicParts {
  const MusicParts({
    required this.melody,
    required this.bass,
    required this.layersWithNotes,
    required this.melodyFrom,
    required this.bassFrom,
  });

  /// Os eventos da melodia, em ordem de tempo.
  final List<MusicEvent> melody;

  /// Os eventos do baixo, em ordem de tempo. O que o aluno toca de um evento é
  /// só o [MusicEvent.bottom]; o resto fica com o app.
  final List<MusicEvent> bass;

  /// Quantas layers com ataque cada pauta tem (pauta → número).
  final Map<int, int> layersWithNotes;

  /// A pauta e a layer que viraram a melodia.
  final ({int staff, int layer}) melodyFrom;

  /// A pauta e a layer que viraram o baixo.
  final ({int staff, int layer}) bassFrom;
}

/// Separa a melodia e o baixo de [piece] pela convenção ou pela [choice].
MusicParts musicParts(
  MusicPiece piece, {
  MusicPartChoice choice = const MusicPartChoice(),
}) {
  final staves = piece.notes.map((note) => note.staff).toSet();
  final layersWithNotes = {
    for (final staff in staves) staff: _attacksByLayer(piece, staff).length,
  };
  final melodyFrom = _lineFrom(piece, choice.melody, highest: true);
  final bassFrom = _lineFrom(piece, choice.bass, highest: false);
  return MusicParts(
    melody: choice.melody.layer == null
        ? _lineOfStaff(piece, melodyFrom.staff, highest: true)
        : _extremeOnly(_events(piece, melodyFrom), highest: true),
    bass: choice.bass.layer == null
        ? _lineOfStaff(piece, bassFrom.staff, highest: false)
        : _extremeOnly(_events(piece, bassFrom), highest: false),
    layersWithNotes: layersWithNotes,
    melodyFrom: melodyFrom,
    bassFrom: bassFrom,
  );
}

/// A pauta e a layer de uma linha: a escolhida, ou a da convenção.
({int staff, int layer}) _lineFrom(
  MusicPiece piece,
  MusicLineChoice line, {
  required bool highest,
}) {
  final chosen = line.layer;
  if (chosen != null) return (staff: line.staff, layer: chosen);
  return (
    staff: line.staff,
    layer: _layerByConvention(piece, line.staff, highest: highest),
  );
}

/// A layer com ataque da pauta que tem a maior (ou a menor) média de grau
/// diatônico dos ataques; empate fica com a de número menor.
int _layerByConvention(MusicPiece piece, int staff, {required bool highest}) {
  final attacks = _attacksByLayer(piece, staff);
  if (attacks.isEmpty) {
    final layers = piece.onStaff(staff).map((note) => note.layer).toList()
      ..sort();
    return layers.isEmpty ? _defaultLayer : layers.first;
  }
  final layers = attacks.keys.toList()..sort();
  var best = layers.first;
  var bestMean = _meanDiatonic(attacks[best]!);
  for (final layer in layers.skip(1)) {
    final mean = _meanDiatonic(attacks[layer]!);
    final better = highest ? mean > bestMean : mean < bestMean;
    if (better) {
      best = layer;
      bestMean = mean;
    }
  }
  return best;
}

/// As layers da pauta que têm ataque (layer → as notas com ataque e altura).
Map<int, List<MusicNote>> _attacksByLayer(MusicPiece piece, int staff) {
  final byLayer = <int, List<MusicNote>>{};
  for (final note in piece.onStaff(staff)) {
    if (!note.attack || note.diatonic == null) continue;
    byLayer.putIfAbsent(note.layer, () => []).add(note);
  }
  return byLayer;
}

double _meanDiatonic(List<MusicNote> notes) {
  final total = notes.fold<int>(0, (sum, note) => sum + note.diatonic!);
  return total / notes.length;
}

/// Os eventos da linha (pauta e layer escolhidas), agrupados pelo `onset`.
List<MusicEvent> _events(MusicPiece piece, ({int staff, int layer}) from) =>
    _eventsOf(
      piece.notes.where(
        (note) =>
            note.staff == from.staff && note.layer == from.layer && !note.grace,
      ),
    );

/// Cada evento só com a nota mais aguda ([highest]) ou mais grave.
List<MusicEvent> _extremeOnly(
  List<MusicEvent> events, {
  required bool highest,
}) => [
  for (final event in events)
    MusicEvent(
      event.onset,
      event.length,
      event.measure,
      event.rest ? const [] : [highest ? event.top! : event.bottom!],
    ),
];

/// A linha da pauta: as vozes juntas, a nota mais alta ([highest], a melodia) ou
/// a mais baixa (o baixo) de cada momento. O evento em que só ataca uma nota
/// **menos extrema** que outra que ainda soa (ou em que só há pausa de uma voz
/// enquanto outra segura nota) não é da linha.
List<MusicEvent> _lineOfStaff(
  MusicPiece piece,
  int staff, {
  required bool highest,
}) {
  final all = _eventsOf(
    piece.notes.where((note) => note.staff == staff && !note.grace),
  );
  final notes = piece.notes
      .where(
        (note) =>
            note.staff == staff &&
            !note.grace &&
            !note.rest &&
            note.diatonic != null,
      )
      .toList();
  final events = <MusicEvent>[];
  for (final event in all) {
    final own = event.rest ? null : (highest ? event.top : event.bottom);
    int? held;
    for (final note in notes) {
      final started = note.onset < event.onset - kMusicTimeTolerance;
      final sounding = note.end > event.onset + kMusicTimeTolerance;
      if (!started || !sounding) continue;
      final diatonic = note.diatonic!;
      if (held == null || (highest ? diatonic > held : diatonic < held)) {
        held = diatonic;
      }
    }
    final ownDiatonic = own?.diatonic;
    final yields =
        held != null &&
        (ownDiatonic == null ||
            (highest ? ownDiatonic < held : ownDiatonic > held));
    if (yields) continue;
    events.add(
      MusicEvent(
        event.onset,
        event.length,
        event.measure,
        own == null ? const [] : [own],
      ),
    );
  }
  return events;
}

List<MusicEvent> _eventsOf(Iterable<MusicNote> notes) {
  final line = notes.toList()..sort((a, b) => a.onset.compareTo(b.onset));
  final groups = <List<MusicNote>>[];
  for (final note in line) {
    final current = groups.isEmpty ? null : groups.last;
    if (current != null &&
        (note.onset - current.first.onset).abs() <= kMusicTimeTolerance) {
      current.add(note);
    } else {
      groups.add([note]);
    }
  }
  return [for (final group in groups) _eventOf(group)];
}

MusicEvent _eventOf(List<MusicNote> items) {
  final sounding =
      items.where((note) => !note.rest && note.diatonic != null).toList()
        ..sort((a, b) => a.diatonic!.compareTo(b.diatonic!));
  final length = items
      .map((note) => note.length)
      .reduce((a, b) => a > b ? a : b);
  return MusicEvent(items.first.onset, length, items.first.measure, sounding);
}

/// A outra nota do acorde da nota de baixo [bottom] (LM16, o acorde de baixo e
/// quinta): a da mesma pauta que ataca junto com ela; null se o evento só tem a
/// nota de baixo. Com o acorde de duas notas do MEI derivado, é a quinta (LP23.9b).
MusicNote? musicChordMate(MusicPiece piece, MusicNote bottom) {
  MusicNote? found;
  for (final note in piece.onStaff(bottom.staff)) {
    if (note.rest || note.grace || note.id == bottom.id) continue;
    if ((note.onset - bottom.onset).abs() > kMusicTimeTolerance) continue;
    if (note.diatonic == null) continue;
    if (found == null || note.diatonic! < found.diatonic!) found = note;
  }
  return found;
}
