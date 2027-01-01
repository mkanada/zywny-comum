// JZ02 — a melodia do autor (um `.musicxml`), lida pelo Verovio: as notas, os
// compassos, a armadura e o modo, as cifras e as marcas `chg`, no modelo que o
// `harmonize` e o `play-lead-sheet` consomem. Dart puro: quem abre o arquivo no
// Verovio é quem chama (o app, `melodyReaderOf`; a linha de comando,
// `melodyReaderOfToolkit`).
//
// As notas e o tempo vêm do `readMusic`; as cifras, as fórmulas e a armadura,
// do `musicChordsOf`; o modo e as direções, do `music.json` que vem no retrato
// do bridge. Nada se lê do XML.
import 'dart:convert';

import 'package:zywny_music/melody.dart';

import 'package:zywny_comum/leitura/music_reading/music_reading.dart';
import 'package:zywny_comum/leitura/music_reading/music_verovio_port.dart';

/// O sufixo da cifra de cada tipo de acorde, na grafia da EX01, quando o
/// arquivo não escreve o dele (`<kind text>`). Os tipos que não estão aqui não
/// têm nome nessa grafia (a cifra fica `null`).
const _kindSuffix = {
  'major': '',
  'minor': 'm',
  'augmented': '+',
  'diminished': 'dim',
  'dominant': '7',
  'major-seventh': 'maj7',
  'minor-seventh': 'm7',
  'diminished-seventh': 'dim7',
  'half-diminished': 'm7b5',
  'major-sixth': '6',
  'minor-sixth': 'm6',
  'dominant-ninth': '9',
  'major-ninth': 'maj9',
  'minor-ninth': 'm9',
  'dominant-11th': '11',
  'dominant-13th': '13',
  'suspended-second': 'sus2',
  'suspended-fourth': 'sus4',
};

const _letters = 'CDEFGAB';

/// A melodia da partitura carregada em [verovio]. Lança [StateError] se o
/// Verovio não entrega a música ou se ela não tem nota de melodia.
MelodyScore melodyFromVerovio(MusicVerovio verovio) {
  final snapshot = musicSnapshotOf(verovio);
  final decoded = jsonDecode(snapshot.bridge());
  final music = decoded is Map ? decoded['music'] : null;
  if (music is! Map) {
    throw StateError(
      'este Verovio não entrega as cifras e a armadura da partitura '
      '(`music.json`); atualize o app ou a página',
    );
  }
  final sheet = musicChordsOf(snapshot.bridge());
  final MusicPiece piece;
  try {
    piece = readMusic(snapshot).piece.withMeters(sheet.meters);
  } on FormatException catch (e) {
    throw StateError(e.message);
  }
  final accents = music['accents'];
  final notes = _melodyOf(piece, {
    if (accents is List) ...accents.whereType<String>(),
  });
  if (notes.isEmpty) {
    throw StateError('a parte não tem nenhuma nota de melodia (voz 1)');
  }
  final byId = {for (final measure in piece.measures) measure.id: measure};
  final ids = _measureIdsOf(music['measures']);
  return MelodyScore(
    notes: notes,
    measures: [
      for (final measure in piece.measures)
        MelodyMeasure(
          start: measure.start,
          beats: _nominalBeats(measure.meter),
          time: measure.meter,
        ),
    ],
    changes: _changesOf(music['directions'], ids, byId),
    fifths: sheet.fifths[piece.measures.last.id] ?? piece.keyFifths,
    minor: _isMinor(music['measures'], piece.measures.last.id),
    harmonies: _harmoniesOf(sheet.chords, music['harmonies'], ids, byId),
    played: _playedOf((decoded as Map)['timemap'], piece.measures),
    polyphonic: _polyphonicOf(piece),
  );
}

/// A ordem em que o Verovio toca os compassos de [measures] (índices), pelo
/// `measureOn` do timemap: as voltas têm o id com `-rend<N>`.
List<int> _playedOf(Object? timemap, List<MusicMeasure> measures) {
  final index = {for (var m = 0; m < measures.length; m++) measures[m].id: m};
  return [
    if (timemap is List)
      for (final entry in timemap)
        if (entry is Map && entry['measureOn'] is String)
          ?index[(entry['measureOn'] as String).replaceFirst(_rend, '')],
  ];
}

final _rend = RegExp(r'-rend\d+$');

/// Os compassos com mais de uma voz na pauta da melodia: nota em outra camada,
/// ou duas notas no mesmo instante. As outras pautas (a mão esquerda) são
/// acompanhamento e não contam.
Set<int> _polyphonicOf(MusicPiece piece) {
  final found = <int>{};
  final onsets = <double>{};
  for (final note in piece.notes) {
    if (note.rest || note.grace || note.staff != 1) continue;
    if (note.layer != 1 || !onsets.add(note.onset)) found.add(note.measure);
  }
  // O acorde arpejado: o Verovio espalha os ataques, mas continua um acorde.
  final held = <(int, double), List<double>>{};
  for (final note in piece.notes) {
    if (note.rest || note.grace || note.staff != 1) continue;
    final end = ((note.onset + note.length) * 1000).round() / 1000;
    held.putIfAbsent((note.measure, end), () => []).add(note.onset);
  }
  for (final MapEntry(key: (measure, _), value: starts) in held.entries) {
    if (starts.length > 1 && !starts.every(_onGrid)) found.add(measure);
  }
  return found;
}

/// A melodia: a pauta 1, voz 1, sem apojatura; num acorde, a nota mais aguda; a
/// continuação de uma ligadura soma a duração à nota de mesma altura, colada.
List<MelodyNote> _melodyOf(MusicPiece piece, Set<String> accents) {
  final melody = <MelodyNote>[];
  for (final note in _writtenTop(piece)) {
    final last = melody.isEmpty ? null : melody.last;
    if (note.tieEnd &&
        last != null &&
        last.pitch == note.pitch &&
        (last.start + last.beats - note.start).abs() < 1e-9) {
      melody[melody.length - 1] = MelodyNote(
        pitch: last.pitch,
        start: last.start,
        beats: last.beats + note.beats,
        id: last.id,
        accent: last.accent,
      );
      continue;
    }
    melody.add(
      MelodyNote(
        pitch: note.pitch,
        start: note.start,
        beats: note.beats,
        id: note.id,
        accent: accents.contains(note.id),
      ),
    );
  }
  return melody;
}

/// Uma nota da voz da melodia no tempo escrito.
typedef _Written = ({
  int pitch,
  double start,
  double beats,
  bool tieEnd,
  String id,
});

/// Se [onset] é uma posição escrita (até a fusa e a tercina de semicolcheia): o
/// que o Verovio desloca para tocar (apojatura, arpejo) cai fora dela.
bool _onGrid(double onset) => (onset * 48 - (onset * 48).round()).abs() < 1e-3;

/// Se [next] é outra nota do acorde arpejado de [first]: começa logo depois,
/// fora da grade, e acaba junto.
bool _rolled(_Written first, _Written next) =>
    !_onGrid(next.start) &&
    next.start - first.start < 0.5 &&
    (first.start + first.beats - next.start - next.beats).abs() < 1e-3;

/// As notas da pauta 1, voz 1, sem as apojaturas, uma por instante (a mais
/// aguda). No timemap do Verovio, a apojatura toma o começo da nota seguinte:
/// aqui a nota volta ao instante da apojatura, que é o tempo escrito (o mesmo
/// das cifras), e dura até onde o Verovio a solta.
List<_Written> _writtenTop(MusicPiece piece) {
  final top = <_Written>[];
  // A apojatura à espera da sua nota, e o instante que ela deslocou.
  ({int measure, double onset})? grace;
  ({double onset, double written})? shifted;
  for (final note in piece.notes) {
    if (note.rest || note.staff != 1 || note.layer != 1) continue;
    if (note.grace) {
      if (grace == null || grace.measure != note.measure) {
        grace = (measure: note.measure, onset: note.onset);
      }
      continue;
    }
    if (grace != null && grace.measure == note.measure) {
      shifted = (onset: note.onset, written: grace.onset);
    }
    grace = null;
    // As notas do acorde dividem o instante deslocado. A apojatura tomada da
    // nota anterior soa antes do tempo, e a nota já está no lugar dela.
    final start =
        shifted != null &&
            (shifted.onset - note.onset).abs() < 1e-9 &&
            _onGrid(shifted.written)
        ? shifted.written
        : note.onset;
    final written = (
      pitch: note.midi!,
      start: start,
      beats: note.length + (note.onset - start),
      tieEnd: note.tieEnd,
      id: note.id,
    );
    final last = top.isEmpty ? null : top.last;
    if (last != null && (last.start - start).abs() < 1e-9) {
      if (written.pitch > last.pitch) top[top.length - 1] = written;
    } else if (last != null && _rolled(last, written)) {
      // Acorde arpejado: também vale a mais aguda, no instante do acorde.
      if (written.pitch > last.pitch) {
        top[top.length - 1] = (
          pitch: written.pitch,
          start: last.start,
          beats: last.beats,
          tieEnd: written.tieEnd,
          id: written.id,
        );
      }
    } else {
      top.add(written);
    }
  }
  return top;
}

/// As semínimas que a fórmula [meter] ("n/d") pede num compasso.
double _nominalBeats(String meter) {
  final parts = meter.split('/');
  return int.parse(parts.first) * 4 / int.parse(parts.last);
}

/// O id de cada compasso do `music.json`, pelo índice dele.
Map<Object?, String> _measureIdsOf(Object? measures) => {
  if (measures is List)
    for (final measure in measures)
      if (measure is Map && measure['id'] is String)
        measure['index']: measure['id'] as String,
};

/// A hora, em semínimas desde o começo da peça, do `tstamp` (o tempo dentro do
/// compasso, a partir de 1, na unidade da fórmula).
double _startOf(MusicMeasure measure, double tstamp) =>
    measure.start + (tstamp - 1) * 4 / int.parse(measure.meter.split('/').last);

/// As marcas `chg` (as direções com esse texto), em ordem.
List<double> _changesOf(
  Object? directions,
  Map<Object?, String> ids,
  Map<String, MusicMeasure> byId,
) => [
  if (directions is List)
    for (final direction in directions)
      if (direction is Map &&
          '${direction['text']}'.trim().toLowerCase() == 'chg')
        if (byId[ids[direction['measure']]] case final measure?)
          _startOf(measure, (direction['tstamp'] as num?)?.toDouble() ?? 1),
]..sort();

/// Se o modo escrito na armadura do compasso [measureId] é o menor.
bool _isMinor(Object? measures, String measureId) {
  if (measures is! List) return false;
  for (final measure in measures) {
    if (measure is Map && measure['id'] == measureId) {
      final key = measure['key'];
      return key is Map && key['mode'] == 'minor';
    }
  }
  return false;
}

/// As cifras, na ordem do documento. A sem fundamental mas com texto (`N.C.`,
/// que o [musicChordsOf] não traz) entra sem nome, para o `play-lead-sheet`
/// recusá-la em vez de esticar a anterior. A sem fundamental **e** sem texto o
/// Verovio deixa fora do `music.json`: essa não se vê daqui.
List<MelodyHarmony> _harmoniesOf(
  List<MusicChord> chords,
  Object? raw,
  Map<Object?, String> ids,
  Map<String, MusicMeasure> byId,
) => [
  for (final chord in chords)
    if (byId[chord.measureId] case final measure?)
      MelodyHarmony(
        start: _startOf(measure, chord.beat),
        symbol: _symbolOf(chord),
        kind: chord.kind ?? '',
      ),
  if (raw is List)
    for (final harmony in raw)
      if (harmony is Map && harmony['root'] == null)
        if (byId[ids[harmony['measure']]] case final measure?)
          MelodyHarmony(
            start: _startOf(
              measure,
              (harmony['tstamp'] as num?)?.toDouble() ?? 1,
            ),
            symbol: null,
            kind: '${harmony['kind'] ?? ''}',
          ),
];

/// A cifra na grafia da EX01: a fundamental, o sufixo (o que o arquivo escreveu
/// no `kind`; senão o do tipo) e o baixo. `null` num tipo sem nome.
String? _symbolOf(MusicChord chord) {
  final text = chord.kindText?.trim() ?? '';
  final suffix = text.isNotEmpty ? text : _kindSuffix[chord.kind];
  if (suffix == null) return null;
  final bass = chord.bassStep;
  return [
    _letters[chord.rootStep],
    _alterText(chord.rootAlter),
    suffix,
    if (bass != null) '/${_letters[bass]}${_alterText(chord.bassAlter)}',
  ].join();
}

/// O acidente na grafia da cifra (`#`, `b`), ou vazio.
String _alterText(int alter) => alter >= 0 ? '#' * alter : 'b' * -alter;
