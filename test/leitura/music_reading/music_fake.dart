// LM08: o construtor de peças de teste (T18, LM08). Uma peça escrita numa linha,
// para os testes dos passos seguintes; não é código do app. Dart puro, sem
// Flutter.
//
// Decisões deste construtor:
// - a alteração que soa de uma nota sem acidente escrito é a da armadura (como
//   o Verovio a dá no `alt` do contexto de notação); o acidente escrito (`#`,
//   `b`) vale;
// - a melodia tem os ids `m0`, `m1`…, o baixo `b0`, `b1`…; a pausa também tem
//   id, mas o timemap não a traz (`fakeTimes`);
// - a figura de um compasso é o que a linha diz; o baixo tem de somar o mesmo
//   tempo em cada compasso que a melodia.
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_timemap.dart';

/// As letras dos passos (0 = dó … 6 = si).
const String _letters = 'cdefgab';

/// Os passos que a armadura altera com sustenido, na ordem em que entram (fá,
/// dó, sol, ré, lá, mi, si).
const List<int> _sharpOrder = [3, 0, 4, 1, 5, 2, 6];

/// Os passos que a armadura altera com bemol, na ordem em que entram (si, mi,
/// lá, ré, sol, dó, fá).
const List<int> _flatOrder = [6, 2, 5, 1, 4, 0, 3];

/// Uma altura escrita: o passo, a oitava e a alteração escrita (null se não há).
class _Pitch {
  const _Pitch(this.step, this.octave, this.written);
  final int step;
  final int octave;
  final int? written;
}

/// Uma figura do texto: as alturas (vazia na pausa), a figura escrita, os pontos
/// e se abre ligadura.
class _Token {
  const _Token(this.pitches, this.dur, this.dots, this.tie);
  final List<_Pitch> pitches;
  final int dur;
  final int dots;
  final bool tie;

  /// Quanto dura, em semínimas (a pontuada soma metade, a outra metade…).
  double get length {
    final base = 4 / dur;
    var total = base;
    var part = base;
    for (var i = 0; i < dots; i++) {
      part /= 2;
      total += part;
    }
    return total;
  }
}

/// Uma peça escrita numa linha, para os testes. Compassos separados por "|",
/// figuras por espaço: "e4/4" (mi4 semínima), "g4/2" (sol4 mínima), "c4/1",
/// "d4/8", "c4/4." (pontuada), "f#4/4" e "bb3/4" (alteração), "r/4" (pausa),
/// "e4/4~" (ligada à próxima). Acorde: "c3+g3/2".
MusicPiece fakePiece({
  required String melody,
  required String bass,
  String meter = '4/4',
  int keyFifths = 0,
  double bpm = 100,
}) {
  final melodyBars = _readBars(melody);
  final bassBars = _readBars(bass);
  if (melodyBars.length != bassBars.length) {
    throw ArgumentError(
      'a melodia tem ${melodyBars.length} compassos e o baixo, '
      '${bassBars.length}',
    );
  }
  final measures = <MusicMeasure>[];
  final notes = <MusicNote>[];
  var start = 0.0;
  for (var m = 0; m < melodyBars.length; m++) {
    final length = _barLength(melodyBars[m]);
    if ((_barLength(bassBars[m]) - length).abs() > 1e-9) {
      throw ArgumentError('o baixo do compasso ${m + 1} não soma o da melodia');
    }
    measures.add(
      MusicMeasure(
        label: '${m + 1}',
        id: 'c${m + 1}',
        start: start,
        length: length,
        meter: meter,
      ),
    );
    start += length;
  }
  final starts = [for (final measure in measures) measure.start];
  _layOut(
    melodyBars,
    staff: 1,
    prefix: 'm',
    starts: starts,
    keyFifths: keyFifths,
    into: notes,
  );
  _layOut(
    bassBars,
    staff: 2,
    prefix: 'b',
    starts: starts,
    keyFifths: keyFifths,
    into: notes,
  );
  notes.sort(_compareNotes);
  return MusicPiece(
    measures: measures,
    notes: notes,
    keyFifths: keyFifths,
    meters: [meter],
    tempoBpm: bpm,
  );
}

/// Os tempos (em milissegundos) de uma peça do [fakePiece], com andamento
/// constante: `startMs = onset × 60000 / bpm`. Só as notas com som (a pausa não
/// está no timemap).
MusicTimes fakeTimes(MusicPiece piece, {double bpm = 100}) {
  final startMs = <String, double>{};
  final endMs = <String, double>{};
  for (final note in piece.notes) {
    if (note.rest || note.id.isEmpty) continue;
    startMs[note.id] = note.onset * 60000 / bpm;
    endMs[note.id] = note.end * 60000 / bpm;
  }
  return MusicTimes(startMs: startMs, endMs: endMs, tempoBpm: bpm);
}

List<List<_Token>> _readBars(String text) => [
  for (final bar in text.split('|'))
    [
      for (final figure in bar.trim().split(RegExp(r'\s+')))
        if (figure.isNotEmpty) _parseToken(figure),
    ],
];

double _barLength(List<_Token> bar) =>
    bar.fold<double>(0, (sum, token) => sum + token.length);

_Token _parseToken(String text) {
  var body = text;
  final tie = body.endsWith('~');
  if (tie) body = body.substring(0, body.length - 1);
  final slash = body.indexOf('/');
  if (slash < 0) throw FormatException('figura sem "/": $text');
  final pitchText = body.substring(0, slash);
  final durText = body.substring(slash + 1);
  final dots = '.'.allMatches(durText).length;
  final dur = int.parse(durText.replaceAll('.', ''));
  final pitches = pitchText == 'r'
      ? <_Pitch>[]
      : [for (final pitch in pitchText.split('+')) _parsePitch(pitch)];
  return _Token(pitches, dur, dots, tie);
}

_Pitch _parsePitch(String text) {
  final step = _letters.indexOf(text[0]);
  if (step < 0) throw FormatException('altura inválida: $text');
  var pos = 1;
  int? written;
  if (text[pos] == '#') {
    written = 1;
    pos++;
  } else if (text[pos] == 'b' &&
      pos + 1 < text.length &&
      int.tryParse(text[pos + 1]) != null) {
    written = -1;
    pos++;
  }
  return _Pitch(step, int.parse(text.substring(pos)), written);
}

/// A alteração que a armadura dá ao passo (sustenidos ou bemóis).
int _keyAlter(int step, int keyFifths) {
  if (keyFifths > 0 && _sharpOrder.take(keyFifths).contains(step)) return 1;
  if (keyFifths < 0 && _flatOrder.take(-keyFifths).contains(step)) return -1;
  return 0;
}

/// Põe as notas de uma linha nos compassos [starts], com os ids `prefix` mais o
/// número, e a ligadura entre figuras vizinhas.
void _layOut(
  List<List<_Token>> bars, {
  required int staff,
  required String prefix,
  required List<double> starts,
  required int keyFifths,
  required List<MusicNote> into,
}) {
  var counter = 0;
  var tieIntoNext = false;
  for (var m = 0; m < bars.length; m++) {
    var cursor = starts[m];
    for (final token in bars[m]) {
      final tieEnd = tieIntoNext;
      tieIntoNext = token.tie;
      final firstId = '$prefix$counter';
      if (token.pitches.isEmpty) {
        into.add(
          _rest(
            id: firstId,
            measure: m,
            staff: staff,
            onset: cursor,
            token: token,
          ),
        );
        counter++;
      }
      for (final pitch in token.pitches) {
        into.add(
          _sounding(
            id: '$prefix$counter',
            measure: m,
            staff: staff,
            onset: cursor,
            token: token,
            pitch: pitch,
            keyFifths: keyFifths,
            tieEnd: tieEnd,
          ),
        );
        counter++;
      }
      cursor += token.length;
    }
  }
}

MusicNote _rest({
  required String id,
  required int measure,
  required int staff,
  required double onset,
  required _Token token,
}) => MusicNote(
  id: id,
  measure: measure,
  staff: staff,
  layer: 1,
  onset: onset,
  length: token.length,
  dur: token.dur,
  dots: token.dots,
  rest: true,
);

MusicNote _sounding({
  required String id,
  required int measure,
  required int staff,
  required double onset,
  required _Token token,
  required _Pitch pitch,
  required int keyFifths,
  required bool tieEnd,
}) => MusicNote(
  id: id,
  measure: measure,
  staff: staff,
  layer: 1,
  onset: onset,
  length: token.length,
  dur: token.dur,
  dots: token.dots,
  step: pitch.step,
  octave: pitch.octave,
  alter: pitch.written ?? _keyAlter(pitch.step, keyFifths),
  tieStart: token.tie,
  tieEnd: tieEnd,
);

/// A ordem de [MusicPiece.notes]: pelo onset, depois pauta, voz, a pausa antes da
/// nota e a altura mais baixa antes.
int _compareNotes(MusicNote a, MusicNote b) {
  final byOnset = a.onset.compareTo(b.onset);
  if (byOnset != 0) return byOnset;
  if (a.staff != b.staff) return a.staff.compareTo(b.staff);
  if (a.layer != b.layer) return a.layer.compareTo(b.layer);
  if (a.rest != b.rest) return a.rest ? -1 : 1;
  return (a.midi ?? 0).compareTo(b.midi ?? 0);
}
