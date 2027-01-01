// LM16: o baixo gerado pelas cifras (T18, trilha "Leitura pela música"). Dart
// puro, sem Flutter. Da música que o Verovio leu (a `MusicPiece` do original) e
// das cifras que ele entrega (`music.json`, `harmonies`), escreve **outro MEI**:
// o mesmo que o Verovio exportou (`getMEI`), com a pauta de fá trocada por **uma
// nota de baixo por compasso** (e, do M3 em diante, a quinta do acorde junto).
//
// A informação musical vem do Verovio (a regra do projeto): as cifras do
// `music.json`, os compassos (id, tamanho) e as notas da pauta de fá original (a
// oitava) da `MusicPiece`. O MEI exportado só é **editado** (a pauta 2 dos
// compassos da peça é trocada); nada de nota ou altura se lê dele.
//
// Decisões deste passo (autor, 09/11/2026):
// - uma nota por compasso, do **primeiro acorde do compasso**; sem troca de
//   acorde por enquanto. Compasso sem cifra vale a cifra anterior (a última do
//   compasso anterior); antes da primeira cifra vale a primeira;
// - o baixo é a nota da cifra "como está escrita": `G/B` toca si; sem barra, a
//   fundamental. A quinta é a do acorde (justa; diminuta em `diminished` e
//   `half-diminished`, aumentada em `augmented`; uma alteração do 5.º grau em
//   `degrees` vale), na nota mais perto acima do baixo. Se a quinta cai na mesma
//   classe de altura do baixo (`C/G`), a segunda nota é a fundamental;
// - a oitava do baixo é a mais perto da nota mais grave da pauta de fá original
//   no compasso (sem nota, o dó3), dentro de dó2 a si3;
// - a nota dura o compasso inteiro (4, 3 ou 2 tempos). O compasso mais curto que
//   a fórmula (anacruse) fica com pausas, sem baixo; a introdução fica como está;
// - os ids das notas novas saem do id do compasso (`bass-<compasso>-r` e `-f`):
//   iguais nas duas variantes (só baixo / baixo e quinta) e a cada geração;
// - sem nenhuma cifra, não há baixo a gerar (`null`).
//
// LP24.4 (a camada de todas as notas, na música sem acompanhamento escrito): a
// mão esquerda em **acordes, um por troca de cifra** (`musicChordHandMei`), pelo
// mesmo caminho (o MEI exportado, editado na pauta 2). A música de uma pauta só
// (a folha de melodia e cifras) ganha a pauta de fá antes (`_addStaffTwo`); vale
// também para o baixo, que antes não tinha onde ser escrito nela.
import 'dart:convert';

import 'package:xml/xml.dart';

import 'music_filter2.dart' show musicMeterQuarters;
import 'music_limits.dart';
import 'music_piece.dart';
import 'music_verovio.dart';

/// O atributo `xml:id`.
final _xmlId = XmlName.qualified('xml:id');

/// A cifra de um instante, como o `music.json` do Verovio a entrega.
class MusicChord {
  const MusicChord({
    required this.measureId,
    required this.beat,
    required this.rootStep,
    required this.rootAlter,
    this.bassStep,
    this.bassAlter = 0,
    this.kind,
    this.kindText,
    this.fifthAlter = 0,
    this.degrees = const [],
    this.text,
  });

  /// O id do compasso (o mesmo do MEI e da cena do Verovio).
  final String measureId;

  /// O tempo dentro do compasso, a partir de 1 (o `tstamp` do MEI).
  final double beat;

  /// A fundamental: 0 = dó … 6 = si, e a alteração em semitons.
  final int rootStep;
  final int rootAlter;

  /// O baixo escrito depois da barra (`G/B`), ou null.
  final int? bassStep;
  final int bassAlter;

  /// O `kind` do MusicXML (`major`, `minor`, `diminished`…), ou null.
  final String? kind;

  /// O sufixo que a fonte escreveu no `kind` (`<kind text="7M">`), ou null.
  final String? kindText;

  /// A alteração da quinta em relação à justa: −1 diminuta, +1 aumentada.
  final int fifthAlter;

  /// Os graus acrescentados, alterados ou tirados (`<degree>` do MusicXML, como
  /// o `music.json` os entrega), na ordem da fonte.
  final List<MusicChordDegree> degrees;

  /// A cifra como o Verovio a escreve (`G7/B`), na transposição da carga; null se
  /// o `music.json` não a trouxe (AC02).
  final String? text;

  /// A classe de altura da fundamental (0 = dó … 11 = si), já transposta.
  int get rootPc => _pc(rootStep, rootAlter);

  /// A classe de altura do baixo da barra, ou null sem barra (já transposta).
  int? get bassPc {
    final step = bassStep;
    return step == null ? null : _pc(step, bassAlter);
  }

  /// A mesma cifra num compasso de outro id (AC03: a cifra de uma carga vai para o
  /// compasso de mesma posição de outra, a do MEI de melodia e cifra). Os campos
  /// são os mesmos.
  MusicChord onMeasure(String measureId) => MusicChord(
    measureId: measureId,
    beat: beat,
    rootStep: rootStep,
    rootAlter: rootAlter,
    bassStep: bassStep,
    bassAlter: bassAlter,
    kind: kind,
    kindText: kindText,
    fifthAlter: fifthAlter,
    degrees: degrees,
    text: text,
  );
}

/// Um `<degree>` da cifra: o grau (`value`, 1 a 13), a alteração em relação ao
/// acorde de dominante (terça maior, quinta justa, sétima menor, nona maior) e o
/// tipo (`add`, `alter` ou `subtract`).
typedef MusicChordDegree = ({int value, int alter, String type});

/// As cifras, a armadura e a fórmula de cada compasso, do `music.json`.
class MusicChordSheet {
  const MusicChordSheet(this.chords, this.fifths, {this.meters = const {}});

  /// As cifras, na ordem do documento.
  final List<MusicChord> chords;

  /// A armadura vigente em cada compasso (o id do compasso → quintas).
  final Map<String, int> fifths;

  /// A fórmula de cada compasso (o id do compasso → "n/d"), a do próprio compasso
  /// no `music.json` (AC08: o leitor da cena pode trocá-la pela do sistema seguinte,
  /// `MusicPiece.withMeters`).
  final Map<String, String> meters;
}

/// O que sai da geração: as duas variantes do MEI e quantos compassos têm baixo.
class MusicBassMei {
  const MusicBassMei(this.bassOnly, this.withFifth, this.bars);

  /// O MEI com só a nota de baixo (M1 e M2).
  final String bassOnly;

  /// O MEI com o baixo e a quinta (M3 em diante).
  final String withFifth;

  /// Quantos compassos ganharam baixo.
  final int bars;
}

const _stepOfLetter = {'C': 0, 'D': 1, 'E': 2, 'F': 3, 'G': 4, 'A': 5, 'B': 6};
const _letterOfStep = ['c', 'd', 'e', 'f', 'g', 'a', 'b'];
const _semitonesOfStep = [0, 2, 4, 5, 7, 9, 11];
const _sharpOrder = [3, 0, 4, 1, 5, 2, 6]; // fá dó sol ré lá mi si
const _flatOrder = [6, 2, 5, 1, 4, 0, 3]; // si mi lá ré sol dó fá

/// As cifras e a armadura do `music.json` (`renderToMusicJson`). Sem cifra (ou
/// sem o formato esperado), a lista de cifras sai vazia.
MusicChordSheet musicChordsOf(String musicJson) {
  final decoded = jsonDecode(musicJson);
  final music = decoded is Map ? (decoded['music'] ?? decoded) : null;
  if (music is! Map) return const MusicChordSheet([], {});
  final ids = <int, String>{};
  final fifths = <String, int>{};
  final meters = <String, String>{};
  for (final measure in _listOf(music['measures'])) {
    if (measure is! Map || measure['index'] is! int) continue;
    final id = measure['id'];
    if (id is! String) continue;
    ids[measure['index'] as int] = id;
    final key = measure['key'];
    if (key is Map && key['fifths'] is num) {
      fifths[id] = (key['fifths'] as num).toInt();
    }
    final meter = measure['meter'];
    if (meter is Map && meter['count'] is num && meter['unit'] is num) {
      meters[id] =
          '${(meter['count'] as num).toInt()}/${(meter['unit'] as num).toInt()}';
    }
  }
  return MusicChordSheet(
    [for (final raw in _listOf(music['harmonies'])) ?_chordOf(raw, ids)],
    fifths,
    meters: meters,
  );
}

List<Object?> _listOf(Object? value) => value is List ? value : const [];

/// Uma cifra do `music.json`, ou null se falta o compasso ou a fundamental.
MusicChord? _chordOf(Object? raw, Map<int, String> ids) {
  if (raw is! Map) return null;
  final id = ids[raw['measure']];
  final root = _stepOfLetter[raw['root']];
  if (id == null || root == null) return null;
  return MusicChord(
    measureId: id,
    beat: (raw['tstamp'] as num?)?.toDouble() ?? 1,
    rootStep: root,
    rootAlter: (raw['rootAlter'] as num?)?.toInt() ?? 0,
    bassStep: _stepOfLetter[raw['bass']],
    bassAlter: (raw['bassAlter'] as num?)?.toInt() ?? 0,
    kind: raw['kind'] as String?,
    kindText: raw['kindText'] is String ? raw['kindText'] as String : null,
    text: raw['text'] is String ? raw['text'] as String : null,
    fifthAlter: _fifthAlterOf(raw['kind'], raw['degrees']),
    degrees: [
      for (final degree in _listOf(raw['degrees']))
        if (degree is Map && degree['value'] is num)
          (
            value: (degree['value'] as num).toInt(),
            alter: (degree['alter'] as num?)?.toInt() ?? 0,
            type: degree['type'] is String ? degree['type'] as String : 'add',
          ),
    ],
  );
}

/// Quanto a quinta se afasta da justa, pelo `kind` e pelos `degrees`.
int _fifthAlterOf(Object? kind, Object? degrees) {
  if (degrees is List) {
    for (final degree in degrees) {
      if (degree is Map && degree['value'] == 5 && degree['alter'] is num) {
        return (degree['alter'] as num).toInt();
      }
    }
  }
  return switch (kind) {
    'diminished' || 'half-diminished' => -1,
    'augmented' => 1,
    _ => 0,
  };
}

/// O baixo de cada compasso da peça: o id do compasso → a cifra que vale nele
/// (a primeira do compasso, ou a anterior). Compassos antes da primeira cifra
/// ficam com a primeira. Vazio se não há cifra.
Map<String, MusicChord> musicBassChordsOf(
  MusicPiece piece,
  List<MusicChord> chords,
) {
  if (chords.isEmpty) return const {};
  final byMeasure = <String, List<MusicChord>>{};
  for (final chord in chords) {
    byMeasure.putIfAbsent(chord.measureId, () => []).add(chord);
  }
  final result = <String, MusicChord>{};
  var current = chords.first;
  for (final measure in piece.measures) {
    final here = byMeasure[measure.id];
    if (here != null && here.isNotEmpty) {
      final sorted = [...here]..sort((a, b) => a.beat.compareTo(b.beat));
      result[measure.id] = sorted.first;
      current = sorted.last;
    } else {
      result[measure.id] = current;
    }
  }
  return result;
}

/// Os compassos do MEI pelo `xml:id`, depois de dar a pauta de fá à música que
/// só tem a de sol ([_addStaffTwo]).
Map<String, XmlElement> _measuresOf(XmlDocument document) {
  _addStaffTwo(document);
  return {
    for (final element in document.findAllElements('measure'))
      if (element.getAttribute('xml:id') != null)
        element.getAttribute('xml:id')!: element,
  };
}

/// O MEI [mei] (o `getMEI` do Verovio) com o baixo gerado nas duas variantes, ou
/// `null` se [chords] está vazia, ou se não há compasso para pôr o baixo.
MusicBassMei? musicBassMei(
  String mei,
  MusicPiece piece,
  MusicChordSheet sheet,
) {
  final byMeasure = musicBassChordsOf(piece, sheet.chords);
  if (byMeasure.isEmpty) return null;
  final source = (
    mei: mei,
    piece: piece,
    byMeasure: byMeasure,
    fifths: sheet.fifths,
  );
  final only = _derive(source, withFifth: false);
  final both = _derive(source, withFifth: true);
  if (only.bars == 0) return null;
  return MusicBassMei(only.text, both.text, only.bars);
}

/// O que a geração lê: o MEI, a peça, a cifra de cada compasso e a armadura.
typedef _Source = ({
  String mei,
  MusicPiece piece,
  Map<String, MusicChord> byMeasure,
  Map<String, int> fifths,
});

({String text, int bars}) _derive(_Source source, {required bool withFifth}) {
  final (:mei, :piece, :byMeasure, :fifths) = source;
  final document = XmlDocument.parse(mei);
  final measures = _measuresOf(document);
  var bars = 0;
  for (final measure in piece.measures) {
    final element = measures[measure.id];
    if (element == null) continue;
    final staff = _staffTwo(element);
    if (staff == null) continue;
    final chord = byMeasure[measure.id];
    final full =
        measure.length >=
        musicMeterQuarters(measure.meter) - kMusicTimeTolerance;
    final content = full && chord != null
        ? _chordElement((
            measure: measure,
            chord: chord,
            fifths: fifths[measure.id] ?? piece.keyFifths,
            lowestMidi: _lowestMidi(piece, measure),
          ), withFifth: withFifth)
        : _restElements(measure);
    if (content == null) continue;
    _clearStaff(element, staff);
    staff.children.add(_layerOf('bass-${measure.id}-l', content));
    if (full && chord != null) bars++;
  }
  _introTempoToBody(document);
  _removeIntroMeasures(document);
  _removeChordSymbols(document);
  _prefixIds(document);
  return (text: document.toXmlString(), bars: bars);
}

/// Tira os compassos de introdução (`n` terminando em `i`) do MEI: o treino do app
/// nunca os inclui (a peça do medidor os pula), então a tela não os apresenta. O
/// zywny-musicas, que toca a música como está, não passa por aqui.
void _removeIntroMeasures(XmlDocument document) {
  final intros = [
    for (final measure in document.findAllElements('measure'))
      if ((measure.getAttribute('n') ?? '').endsWith('i')) measure,
  ];
  for (final measure in intros) {
    measure.parent?.children.remove(measure);
  }
}

/// Tira as cifras (`<harm>`) do MEI: a rodada não as desenha. Na pauta, o texto
/// da cifra se mistura com o "você" (a faixa do aluno) e atrapalha ver quem
/// toca o quê; o baixo já foi gerado pelas cifras, que não servem mais à tela.
void _removeChordSymbols(XmlDocument document) {
  final harms = document.findAllElements('harm').toList();
  for (final harm in harms) {
    harm.parent?.children.remove(harm);
  }
}

/// A pauta 2 do compasso, ou null.
XmlElement? _staffTwo(XmlElement measure) {
  for (final staff in measure.childElements) {
    if (staff.name.local == 'staff' && staff.getAttribute('n') == '2') {
      return staff;
    }
  }
  return null;
}

/// Tira o que há na pauta 2 e os elementos de controle que apontam para o que
/// saiu (ligadura de valor, de expressão, indicações da pauta 2).
void _clearStaff(XmlElement measure, XmlElement staff) {
  final removed = <String>{
    for (final node in staff.descendantElements)
      if (node.getAttribute('xml:id') != null) node.getAttribute('xml:id')!,
  };
  staff.children.clear();
  const controls = {
    'tie',
    'slur',
    'dir',
    'dynam',
    'hairpin',
    'fermata',
    'harm',
  };
  final doomed = <XmlElement>[];
  for (final other in measure.childElements) {
    if (!controls.contains(other.name.local)) continue;
    final staves = (other.getAttribute('staff') ?? '').split(' ');
    final refs = [
      other.getAttribute('startid'),
      other.getAttribute('endid'),
      ...(other.getAttribute('plist') ?? '').split(' '),
    ].whereType<String>().map((id) => id.replaceFirst('#', ''));
    final onTwo = staves.length == 1 && staves.first == '2';
    if (onTwo || refs.any(removed.contains)) doomed.add(other);
  }
  for (final element in doomed) {
    element.parent?.children.remove(element);
  }
}

XmlElement _layerOf(String id, List<XmlNode> content) => XmlElement(
  XmlName.parts('layer'),
  [XmlAttribute(_xmlId, id), XmlAttribute(XmlName.parts('n'), '1')],
  content,
);

/// As pausas que enchem o compasso mais curto (anacruse) ou sem cifra: sem baixo.
List<XmlNode>? _restElements(MusicMeasure measure) {
  final figures = _figuresOf(measure.length);
  if (figures == null) return null;
  return [
    for (var i = 0; i < figures.length; i++)
      XmlElement(XmlName.parts('rest'), [
        XmlAttribute(_xmlId, 'bass-${measure.id}-p$i'),
        XmlAttribute(XmlName.parts('dur'), '${figures[i].dur}'),
        if (figures[i].dots > 0)
          XmlAttribute(XmlName.parts('dots'), '${figures[i].dots}'),
      ]),
  ];
}

/// A figura (e os pontos) de uma duração de [quarters] semínimas, ou várias
/// figuras seguidas; null se não cabe em figuras simples.
List<({int dur, int dots})>? _figuresOf(double quarters) {
  const table = <(double, int, int)>[
    (4, 1, 0),
    (3, 2, 1),
    (2, 2, 0),
    (1.5, 4, 1),
    (1, 4, 0),
    (0.75, 8, 1),
    (0.5, 8, 0),
    (0.25, 16, 0),
  ];
  var left = quarters;
  final result = <({int dur, int dots})>[];
  while (left > kMusicTimeTolerance) {
    final fit = table.where((row) => row.$1 <= left + kMusicTimeTolerance);
    if (fit.isEmpty) return null;
    final row = fit.first;
    result.add((dur: row.$2, dots: row.$3));
    left -= row.$1;
    if (result.length > 4) return null;
  }
  return result;
}

/// A nota mais grave (MIDI) da pauta de fá original no compasso, ou null.
int? _lowestMidi(MusicPiece piece, MusicMeasure measure) {
  final index = piece.measures.indexOf(measure);
  int? lowest;
  for (final note in piece.onStaff(2)) {
    final midi = note.midi;
    if (note.measure != index || note.rest || midi == null) continue;
    if (lowest == null || midi < lowest) lowest = midi;
  }
  return lowest;
}

/// O compasso do baixo: o compasso, a cifra que vale nele, a armadura (quintas)
/// e a nota mais grave (MIDI) da pauta de fá original.
typedef _Bar = ({
  MusicMeasure measure,
  MusicChord chord,
  int fifths,
  int? lowestMidi,
});

/// Uma nota escrita: a letra (0 = dó … 6 = si), a alteração (em semitons) e o MIDI
/// do som. Quem escreve a pauta diz a grafia; o MIDI é o que soa.
typedef MusicSpelledPitch = ({int step, int alter, int midi});

/// O elemento do baixo (uma nota, ou o acorde do baixo e da quinta).
List<XmlNode>? _chordElement(_Bar bar, {required bool withFifth}) {
  final figures = _figuresOf(bar.measure.length);
  if (figures == null || figures.length != 1) return null;
  final (bass, second) = _bassPitches(bar);
  final notes = [
    _noteElement(bar, 'r', bass),
    if (withFifth) _noteElement(bar, 'f', second),
  ];
  final figure = figures.single;
  final duration = [
    XmlAttribute(XmlName.parts('dur'), '${figure.dur}'),
    if (figure.dots > 0) XmlAttribute(XmlName.parts('dots'), '${figure.dots}'),
  ];
  if (notes.length == 1) return [notes.single..attributes.addAll(duration)];
  return [
    XmlElement(XmlName.parts('chord'), [
      XmlAttribute(_xmlId, 'bass-${bar.measure.id}-c'),
      ...duration,
    ], notes),
  ];
}

/// O baixo (a nota escrita da cifra, na oitava mais perto da pauta de fá original)
/// e a segunda nota: a quinta do acorde acima dele, ou a fundamental se a quinta
/// cai na mesma classe de altura do baixo.
(MusicSpelledPitch, MusicSpelledPitch) _bassPitches(_Bar bar) {
  final chord = bar.chord;
  final root = chord.rootStep;
  final bassStep = chord.bassStep ?? root;
  final bassAlter = chord.bassStep == null ? chord.rootAlter : chord.bassAlter;
  final bassPc = _pc(bassStep, bassAlter);
  final bassMidi = _nearestMidi(bassPc, bar.lowestMidi ?? 48);

  final fifthStep = (root + 4) % 7;
  final fifthPc = (_pc(root, chord.rootAlter) + 7 + chord.fifthAlter) % 12;
  final secondIsRoot = fifthPc == bassPc;
  final secondStep = secondIsRoot ? root : fifthStep;
  final secondAlter = secondIsRoot
      ? chord.rootAlter
      : _alterOf(fifthStep, fifthPc);
  final up = (_pc(secondStep, secondAlter) - bassPc) % 12;
  return (
    (step: bassStep, alter: bassAlter, midi: bassMidi),
    (
      step: secondStep,
      alter: secondAlter,
      midi: bassMidi + (up == 0 ? 12 : up),
    ),
  );
}

/// A nota [pitch] do baixo, com o acidente que se vê só se a armadura não o dá.
XmlElement _noteElement(_Bar bar, String suffix, MusicSpelledPitch pitch) {
  final (:step, :alter, :midi) = pitch;
  final octave = ((midi - alter - _semitonesOfStep[step]) ~/ 12) - 1;
  final keyAlter = _keyAlter(step, bar.fifths);
  return XmlElement(XmlName.parts('note'), [
    XmlAttribute(_xmlId, 'bass-${bar.measure.id}-$suffix'),
    XmlAttribute(XmlName.parts('pname'), _letterOfStep[step]),
    XmlAttribute(XmlName.parts('oct'), '$octave'),
    if (alter != keyAlter) XmlAttribute(XmlName.parts('accid'), _accid(alter)),
    if (alter != 0 || keyAlter != 0)
      XmlAttribute(XmlName.parts('accid.ges'), _accid(alter)),
  ]);
}

int _pc(int step, int alter) => (_semitonesOfStep[step] + alter) % 12;

/// A alteração de [pc] escrita com a letra [step], entre −2 e 2.
int _alterOf(int step, int pc) {
  var alter = (pc - _semitonesOfStep[step]) % 12;
  if (alter > 6) alter -= 12;
  return alter;
}

/// O MIDI de classe de altura [pc] mais perto de [target], de dó2 (36) a si3 (59).
int _nearestMidi(int pc, int target) {
  var best = 36 + pc;
  for (var midi = 36; midi <= 59; midi++) {
    if (midi % 12 != pc) continue;
    if ((midi - target).abs() < (best - target).abs()) best = midi;
  }
  return best;
}

/// A alteração que a armadura de [fifths] dá à nota de passo [step].
int _keyAlter(int step, int fifths) {
  if (fifths > 0 && _sharpOrder.take(fifths).contains(step)) return 1;
  if (fifths < 0 && _flatOrder.take(-fifths).contains(step)) return -1;
  return 0;
}

String _accid(int alter) => switch (alter) {
  2 => 'x',
  1 => 's',
  0 => 'n',
  -1 => 'f',
  _ => 'ff',
};

/// O baixo gerado da leitura do original [original] (sem transpor), ou `null` se
/// o retrato não traz o MEI e o `music.json` (a leitura não pediu, ou é a Web), ou
/// se a música não tem cifra.
MusicBassMei? musicBassOf(SnapshotMusicVerovio original) {
  final mei = original.mei;
  final music = original.music;
  if (mei == null || music == null) return null;
  return musicBassMei(mei, readMusic(original).piece, musicChordsOf(music));
}

/// O nome do arquivo derivado: o do original com a extensão `.mei`.
String musicDerivedName(String name) {
  final dot = name.lastIndexOf('.');
  return '${dot <= 0 ? name : name.substring(0, dot)}.mei';
}

/// O prefixo de todos os ids do MEI derivado (`g-<id>`).
const _idPrefix = 'g-';

/// Põe [prefix] (o [_idPrefix] por padrão) em todo `xml:id` do documento e nas
/// referências a eles (`#id` nos atributos). O Verovio, ao carregar o MEI com
/// `xmlIdSeed`, dá aos objetos que cria por conta própria os ids da **mesma
/// sequência** que deu aos do primeiro carregamento (a semente é a mesma): sem o
/// prefixo os ids colidem e o `getElementAttr` acha o objeto errado. O hífen
/// garante que nenhum id gerado (uma letra e a base 36, sem hífen) bate com os
/// daqui.
void _prefixIds(XmlDocument document, [String prefix = _idPrefix]) {
  final ids = <String>{
    for (final element in document.descendantElements)
      if (element.getAttribute('xml:id') != null)
        element.getAttribute('xml:id')!,
  };
  for (final element in document.descendantElements) {
    for (final attribute in element.attributes) {
      final name = attribute.name.qualified;
      if (name == 'xml:id') {
        attribute.value = '$prefix${attribute.value}';
        continue;
      }
      final value = attribute.value;
      if (!value.contains('#')) continue;
      attribute.value = value
          .split(' ')
          .map(
            (token) => token.startsWith('#') && ids.contains(token.substring(1))
                ? '#$prefix${token.substring(1)}'
                : token,
          )
          .join(' ');
    }
  }
}

// --- LP24.4: a mão esquerda em acordes, um por troca de cifra ---------------

/// Dá a pauta de fá (`n="2"`) ao MEI da música que só tem a de sol (a folha de
/// melodia e cifras): um `staffDef` com a clave de fá, a armadura e a fórmula da
/// pauta 1, e em cada compasso uma pauta 2 com uma pausa de compasso. A música
/// que já tem a pauta 2 fica como está. Os ids novos saem dos da pauta 1
/// (`staff2-<id>`).
void _addStaffTwo(XmlDocument document) {
  final defs = [
    for (final def in document.findAllElements('staffDef'))
      if (def.getAttribute('n') == '1') def,
  ];
  final hasTwo = document
      .findAllElements('staffDef')
      .any((def) => def.getAttribute('n') == '2');
  if (defs.isEmpty || hasTwo) return;
  for (final (index, def) in defs.indexed) {
    final parent = def.parent;
    if (parent == null) continue;
    parent.children.insert(
      parent.children.indexOf(def) + 1,
      _staffTwoDef(def, first: index == 0),
    );
  }
  for (final measure in document.findAllElements('measure').toList()) {
    final id = measure.getAttribute('xml:id');
    final staves = measure.childElements.where(
      (e) => e.name.local == 'staff' && e.getAttribute('n') == '1',
    );
    if (id == null || staves.isEmpty) continue;
    measure.children.insert(
      measure.children.indexOf(staves.first) + 1,
      XmlElement(
        XmlName.parts('staff'),
        [
          XmlAttribute(_xmlId, 'staff2-$id'),
          XmlAttribute(XmlName.parts('n'), '2'),
        ],
        [
          _layerOf('staff2-$id-l', [
            XmlElement(XmlName.parts('mRest'), [
              XmlAttribute(_xmlId, 'staff2-$id-r'),
            ]),
          ]),
        ],
      ),
    );
  }
}

/// O `staffDef` da pauta 2 copiado do da pauta 1 ([def]): a armadura e a
/// fórmula ficam; o nome, o instrumento e a clave saem. O [first] (o do começo
/// da música) ganha a clave de fá, e o grupo das pautas, a chave.
XmlElement _staffTwoDef(XmlElement def, {required bool first}) {
  final copy = def.copy();
  copy.setAttribute('n', '2');
  _renameIds(copy);
  const dropped = {'label', 'labelAbbr', 'instrDef', 'clef'};
  copy.children.removeWhere(
    (node) => node is XmlElement && dropped.contains(node.name.local),
  );
  for (final name in [
    'clef.shape',
    'clef.line',
    'clef.dis',
    'clef.dis.place',
  ]) {
    copy.removeAttribute(name);
  }
  if (!first) return copy;
  copy.children.insert(
    0,
    XmlElement(XmlName.parts('clef'), [
      XmlAttribute(_xmlId, 'staff2-clef'),
      XmlAttribute(XmlName.parts('shape'), 'F'),
      XmlAttribute(XmlName.parts('line'), '4'),
    ]),
  );
  final group = def.parent;
  if (group is XmlElement &&
      group.name.local == 'staffGrp' &&
      group.getAttribute('symbol') == null) {
    group.setAttribute('symbol', 'brace');
    group.setAttribute('bar.thru', 'true');
  }
  return copy;
}

/// Troca os `xml:id` de [element] e dos que ele contém por `staff2-<id>`.
void _renameIds(XmlElement element) {
  for (final node in [element, ...element.descendantElements]) {
    final id = node.getAttribute('xml:id');
    if (id != null) node.setAttribute('xml:id', 'staff2-$id');
  }
}

/// O MEI [mei] (o `getMEI` do Verovio do original, que não tem acompanhamento
/// escrito) com a mão esquerda gerada pelas cifras (LP24.4): **um acorde por
/// troca de cifra**, na pauta de fá. `null` se [sheet] não tem cifra, ou se
/// nenhum compasso ganhou acorde.
///
/// - Cada acorde vale do ataque da cifra (o `tstamp`) até a próxima troca no
///   compasso; o último vai até o fim do compasso. O compasso sem cifra repete a
///   cifra que vale (a última do anterior); antes da primeira cifra vale a
///   primeira, como no baixo (LM16).
/// - O acorde é a tríade, ou a cifra completa até a sexta e a sétima
///   ([musicChordTones]: `kind` e `degrees`; nona e acima ficam de fora), um
///   `<chord>` com uma nota
///   por som (todas da mesma duração). A nota de baixo é a escrita (`G/B` põe o
///   si embaixo), na oitava mais perto da pauta de fá original (sem nota, o dó3),
///   de dó2 a si3, e as outras sobem em posição fechada a partir dela.
/// - A duração que não cabe numa figura vira figuras ligadas (`<tie>`). O
///   compasso mais curto que a fórmula (anacruse) e a cifra `none` (N.C.) ficam
///   com pausa.
/// - Os ids saem do compasso (`chord-<compasso>-<n>…`) e o documento leva o
///   prefixo `g-` ([_prefixIds]), como o baixo; a introdução e as cifras saem.
String? musicChordHandMei(String mei, MusicPiece piece, MusicChordSheet sheet) {
  if (sheet.chords.isEmpty) return null;
  final document = XmlDocument.parse(mei);
  final measures = _measuresOf(document);
  final byMeasure = <String, List<MusicChord>>{};
  for (final chord in sheet.chords) {
    byMeasure.putIfAbsent(chord.measureId, () => []).add(chord);
  }
  var current = sheet.chords.first;
  var bars = 0;
  for (final measure in piece.measures) {
    final here = [...?byMeasure[measure.id]]
      ..sort((a, b) => a.beat.compareTo(b.beat));
    final carried = current;
    if (here.isNotEmpty) current = here.last;
    final element = measures[measure.id];
    final staff = element == null ? null : _staffTwo(element);
    if (element == null || staff == null) continue;
    final full =
        measure.length >=
        musicMeterQuarters(measure.meter) - kMusicTimeTolerance;
    final written = full
        ? _staffBar(
            measureId: measure.id,
            fifths: sheet.fifths[measure.id] ?? piece.keyFifths,
            spans: _handSpansOf(piece, measure, carried, here),
            prefix: 'chord-',
          )
        : null;
    final content = written?.content ?? _restElements(measure);
    if (content == null) continue;
    _clearStaff(element, staff);
    staff.children.add(_layerOf('chord-${measure.id}-l', content));
    if (written != null) {
      element.children.addAll(written.ties);
      bars++;
    }
  }
  if (bars == 0) return null;
  _introTempoToBody(document);
  _removeIntroMeasures(document);
  _removeChordSymbols(document);
  _prefixIds(document);
  return document.toXmlString();
}

/// A mão esquerda em acordes da leitura do original [original] (sem transpor), ou
/// `null` se o retrato não traz o MEI e o `music.json` (a Web), se a música não
/// tem cifra, ou se ela tem acompanhamento escrito (aí a rodada toca o original).
String? musicChordHandOf(SnapshotMusicVerovio original) {
  final mei = original.mei;
  final music = original.music;
  if (mei == null || music == null) return null;
  final piece = readMusic(original).piece;
  if (piece.notes.any((note) => !note.rest && note.staff == 2)) return null;
  return musicChordHandMei(mei, piece, musicChordsOf(music));
}

/// Um trecho do compasso com a mesma cifra: onde começa e quanto dura (em
/// semínimas) e a cifra.
typedef _Span = ({double start, double length, MusicChord chord});

/// Os trechos de [measure] pela cifra: a que vem de antes ([carried]) até a
/// primeira de [here], e cada uma de [here] até a seguinte (a última, até o fim).
List<_Span> _spansOf(
  MusicMeasure measure,
  MusicChord carried,
  List<MusicChord> here,
) {
  final unit = int.parse(measure.meter.split('/').last);
  final starts = <double, MusicChord>{};
  for (final chord in here) {
    final start = (chord.beat - 1) * kMusicQuarterDur / unit;
    if (start < -kMusicTimeTolerance ||
        start > measure.length - kMusicTimeTolerance) {
      continue;
    }
    starts[start < kMusicTimeTolerance ? 0 : start] = chord;
  }
  if (!starts.containsKey(0)) starts[0] = carried;
  final ordered = starts.keys.toList()..sort();
  return [
    for (var i = 0; i < ordered.length; i++)
      (
        start: ordered[i],
        length:
            (i + 1 < ordered.length ? ordered[i + 1] : measure.length) -
            ordered[i],
        chord: starts[ordered[i]]!,
      ),
  ];
}

/// Um trecho da pauta 2 de um compasso: começa [start] semínimas depois do começo
/// do compasso, dura [length] e soa [pitches] (vazio é pausa).
typedef MusicStaffSpan = ({
  double start,
  double length,
  List<MusicSpelledPitch> pitches,
});

/// Os trechos de um compasso da pauta 2, com a armadura dele (quintas).
typedef MusicStaffBar = ({int fifths, List<MusicStaffSpan> spans});

/// O conteúdo da pauta 2 de um compasso com os trechos [spans], e as ligaduras das
/// figuras que dividem uma duração; `null` se alguma duração não cabe em figuras.
/// Os ids saem de [prefix] mais o id do compasso ([measureId]).
({List<XmlNode> content, List<XmlElement> ties})? _staffBar({
  required String measureId,
  required int fifths,
  required List<MusicStaffSpan> spans,
  required String prefix,
}) {
  final content = <XmlNode>[];
  final ties = <XmlElement>[];
  final shown = <(int, int), int>{}; // (letra, oitava) → alteração à vista
  for (final (index, span) in spans.indexed) {
    final figures = _figuresOf(span.length);
    if (figures == null) return null;
    final pitches = span.pitches;
    List<String>? previous;
    for (final (part, figure) in figures.indexed) {
      final id = '$prefix$measureId-$index-$part';
      final ids = [for (var k = 0; k < pitches.length; k++) '$id-n$k'];
      content.add(
        pitches.isEmpty
            ? XmlElement(XmlName.parts('rest'), [
                XmlAttribute(_xmlId, id),
                ..._durationOf(figure),
              ])
            : XmlElement(
                XmlName.parts('chord'),
                [XmlAttribute(_xmlId, id), ..._durationOf(figure)],
                [
                  for (var k = 0; k < pitches.length; k++)
                    _toneElement(ids[k], pitches[k], fifths, shown),
                ],
              ),
      );
      if (previous != null) ties.addAll(_tiesOf(previous, ids));
      previous = ids;
    }
  }
  return (content: content, ties: ties);
}

/// Os trechos da mão de acordes de [measure] (LP24.4), os de [_spansOf] com as alturas
/// do voicing perto da nota mais grave da pauta de fá original (dó3 sem nota).
List<MusicStaffSpan> _handSpansOf(
  MusicPiece piece,
  MusicMeasure measure,
  MusicChord carried,
  List<MusicChord> here,
) {
  final lowest = _lowestMidi(piece, measure) ?? 48;
  return [
    for (final span in _spansOf(measure, carried, here))
      (
        start: span.start,
        length: span.length,
        pitches: _pitchesOf(span.chord, lowest),
      ),
  ];
}

/// As alturas dos acordes de [chord] num trecho da mão de acordes (LP24.4): vazio no
/// N.C.; senão, o voicing de [_voicing] perto de [target].
List<MusicSpelledPitch> _pitchesOf(MusicChord chord, int target) =>
    chord.kind == 'none' ? const [] : _voicing(chord, target);

/// Os atributos da figura: `dur` e, se tem, `dots`.
List<XmlAttribute> _durationOf(({int dur, int dots}) figure) => [
  XmlAttribute(XmlName.parts('dur'), '${figure.dur}'),
  if (figure.dots > 0) XmlAttribute(XmlName.parts('dots'), '${figure.dots}'),
];

/// As ligaduras de valor (`<tie>`, na pauta 2) de cada nota de [from] à nota de
/// mesma posição de [to]: a figura seguinte de um acorde que não cabe numa só.
List<XmlElement> _tiesOf(List<String> from, List<String> to) => [
  for (var k = 0; k < to.length; k++)
    XmlElement(XmlName.parts('tie'), [
      XmlAttribute(_xmlId, '${to[k]}-t'),
      XmlAttribute(XmlName.parts('staff'), '2'),
      XmlAttribute(XmlName.parts('startid'), '#${from[k]}'),
      XmlAttribute(XmlName.parts('endid'), '#${to[k]}'),
    ]),
];

/// Uma nota do acorde, com o acidente à vista só quando muda o que vale no
/// compasso ([shown], que começa pela armadura de [fifths]).
XmlElement _toneElement(
  String id,
  MusicSpelledPitch pitch,
  int fifths,
  Map<(int, int), int> shown,
) {
  final (:step, :alter, :midi) = pitch;
  final octave = ((midi - alter - _semitonesOfStep[step]) ~/ 12) - 1;
  final keyAlter = _keyAlter(step, fifths);
  final before = shown[(step, octave)] ?? keyAlter;
  shown[(step, octave)] = alter;
  return XmlElement(XmlName.parts('note'), [
    XmlAttribute(_xmlId, id),
    XmlAttribute(XmlName.parts('pname'), _letterOfStep[step]),
    XmlAttribute(XmlName.parts('oct'), '$octave'),
    if (alter != before) XmlAttribute(XmlName.parts('accid'), _accid(alter)),
    if (alter != 0 || keyAlter != 0)
      XmlAttribute(XmlName.parts('accid.ges'), _accid(alter)),
  ]);
}

/// As notas do acorde [chord], de baixo para cima: o baixo escrito (ou a
/// fundamental) na oitava mais perto de [target] (de dó2 a si3), e os outros sons
/// do acorde em posição fechada acima dele, sem repetir o do baixo.
List<MusicSpelledPitch> _voicing(MusicChord chord, int target) {
  final bassStep = chord.bassStep ?? chord.rootStep;
  final bassAlter = chord.bassStep == null ? chord.rootAlter : chord.bassAlter;
  final bassPc = _pc(bassStep, bassAlter);
  final bassMidi = _nearestMidi(bassPc, target);
  final rootPc = _pc(chord.rootStep, chord.rootAlter);
  final above = <MusicSpelledPitch>[];
  for (final (stepOffset, semitones) in musicChordTones(chord)) {
    final step = (chord.rootStep + stepOffset) % 7;
    final pc = (rootPc + semitones) % 12;
    if (pc == bassPc) continue;
    final up = (pc - bassPc) % 12;
    if (above.any((p) => p.midi == bassMidi + up)) continue;
    above.add((step: step, alter: _alterOf(step, pc), midi: bassMidi + up));
  }
  above.sort((a, b) => a.midi.compareTo(b.midi));
  return [(step: bassStep, alter: bassAlter, midi: bassMidi), ...above];
}

/// Os sons do acorde, como (graus acima da fundamental, semitons acima dela): a
/// fundamental, e o que o `kind` pede (a tríade, a sexta, a sétima); os `degrees`
/// acrescentam, alteram ou tiram um grau. Nona e acima ficam de fora (a mão
/// esquerda fica na sétima; ver [musicChordUpperTones]); um `kind` desconhecido
/// vale a tríade maior. Pública desde o AC02 (a grade de cifra, `chord_grid.dart`).
List<(int, int)> musicChordTones(MusicChord chord) {
  const major = [(2, 4), (4, 7)];
  const minor = [(2, 3), (4, 7)];
  final tones = <(int, int)>[
    (0, 0),
    ...switch (chord.kind) {
      'minor' => minor,
      'augmented' => const [(2, 4), (4, 8)],
      'diminished' => const [(2, 3), (4, 6)],
      'dominant' ||
      'dominant-ninth' ||
      'dominant-11th' ||
      'dominant-13th' => const [(2, 4), (4, 7), (6, 10)],
      'major-seventh' ||
      'major-ninth' ||
      'major-11th' ||
      'major-13th' => const [(2, 4), (4, 7), (6, 11)],
      'minor-seventh' ||
      'minor-ninth' ||
      'minor-11th' ||
      'minor-13th' => const [(2, 3), (4, 7), (6, 10)],
      'diminished-seventh' => const [(2, 3), (4, 6), (6, 9)],
      'augmented-seventh' => const [(2, 4), (4, 8), (6, 10)],
      'half-diminished' => const [(2, 3), (4, 6), (6, 10)],
      'major-minor' => const [(2, 3), (4, 7), (6, 11)],
      'major-sixth' => const [(2, 4), (4, 7), (5, 9)],
      'minor-sixth' => const [(2, 3), (4, 7), (5, 9)],
      'suspended-second' => const [(1, 2), (4, 7)],
      'suspended-fourth' => const [(3, 5), (4, 7)],
      'power' => const [(4, 7)],
      'pedal' => const <(int, int)>[],
      _ => major,
    },
  ];
  for (final degree in chord.degrees) {
    final value = degree.value;
    if (value < 2 || value > 7) continue;
    final stepOffset = value - 1;
    // O grau no acorde de dominante: 2.ª e 6.ª maiores, 3.ª maior, 4.ª e 5.ª
    // justas, 7.ª menor (a convenção do `<degree-alter>` do MusicXML).
    const dominant = [0, 0, 2, 4, 5, 7, 9, 10];
    final semitones = dominant[value] + degree.alter;
    tones.removeWhere((tone) => tone.$1 == stepOffset);
    if (degree.type != 'subtract') tones.add((stepOffset, semitones));
  }
  return tones;
}

/// As notas acima da sétima do acorde (AC02), como (graus acima da fundamental,
/// semitons acima dela): a nona, a décima primeira e a décima terceira que o `kind`
/// pede (`dominant-ninth`, `major-11th`, `minor-13th`…; a nona é maior, como na
/// dominante) e os `degrees` com valor 9, 11 ou 13 (`add9`, `7(#9)`; um
/// `subtract` não acrescenta). A mão esquerda do LM16 não as toca
/// ([musicChordTones] não as tem); a grade as põe como extensão livre.
List<(int, int)> musicChordUpperTones(MusicChord chord) {
  final kind = chord.kind ?? '';
  final tones = <(int, int)>[
    if (kind.endsWith('-ninth') ||
        kind.endsWith('-11th') ||
        kind.endsWith('-13th'))
      (8, 14),
    if (kind.endsWith('-11th') || kind.endsWith('-13th')) (10, 17),
    if (kind.endsWith('-13th')) (12, 21),
  ];
  for (final degree in chord.degrees) {
    final stepOffset = switch (degree.value) {
      9 => 8,
      11 => 10,
      13 => 12,
      _ => -1,
    };
    if (stepOffset < 0 || degree.type == 'subtract') continue;
    final semitones = switch (degree.value) {
      9 => 14,
      11 => 17,
      _ => 21,
    };
    tones.add((stepOffset, semitones + degree.alter));
  }
  return tones;
}

// --- AC03 (Tocar pela cifra): a partitura de melodia e cifra ----------------

/// O prefixo dos ids do MEI de melodia e cifra (AC03). Não é o `g-` do LM16: os
/// dois MEI são derivados do mesmo original, e o prefixo diz de qual é cada id.
const kChordScoreIdPrefix = 'tc-';

/// O MEI de melodia e cifra (AC03, "Tocar pela cifra") de [mei], o `getMEI` da
/// carga **sem** transposição: a rodada o carrega com a transposição dela, como o
/// MEI do baixo (LM16), e não se transpõe um MEI já transposto.
///
/// - A pauta de sol fica como está: a melodia é a dela. Quem é melodia (a nota
///   mais alta de cada momento, [musicParts]) e o que o aluno toca é dado pelas
///   corridas da rodada; as notas que não são dela, a rodada as põe com o app.
/// - As cifras (`<harm>`) **ficam**: são o conteúdo desta trilha (o LM16 as tira
///   por causa do "você" da faixa, ver a issue #28). Uma cifra escrita na pauta de
///   fá sobe para a de sol, acima da melodia. A de N.C. (`kind none`) escreve
///   `N.C.`: o Verovio dá a ela a letra da raiz (`C`), e [sheet] diz quais são.
/// - A pauta de fá fica com um compasso de pausa em cada compasso, sem nota: o
///   acompanhamento escrito sai (o aluno toca a parte dele pela cifra). A música
///   de uma pauta ganha a de fá antes ([_addStaffTwo]).
/// - A introdução sai (como no LM16), mas o andamento dela (o `<tempo>` do `0i`,
///   em todos os hinos medidos) vai para o primeiro compasso do corpo
///   ([_introTempoToBody]). E os ids saem com [kChordScoreIdPrefix].
///
/// [sheet] é a cifra da mesma carga de [mei] (`musicChordsOf`, sem transposição).
String musicMelodyChordMei(String mei, MusicChordSheet sheet) {
  final document = XmlDocument.parse(mei);
  final measures = _measuresOf(document);
  _chordsOnStaffOne(document, sheet);
  for (final MapEntry(key: id, value: element) in measures.entries) {
    final staff = _staffTwo(element);
    if (staff == null) continue;
    _clearStaff(element, staff);
    staff.children.add(
      _layerOf('fa-$id-l', [
        XmlElement(XmlName.parts('mRest'), [XmlAttribute(_xmlId, 'fa-$id-r')]),
      ]),
    );
  }
  _introTempoToBody(document);
  _removeIntroMeasures(document);
  _prefixIds(document, kChordScoreIdPrefix);
  return document.toXmlString();
}

/// O MEI de melodia e cifra do original [original] (lido sem transpor, com o MEI e
/// o `music.json`, `kMusicDerivationOption`), ou `null` se o retrato não traz os
/// dois (a Web) ou se a música não tem cifra. É a entrada que o catálogo da trilha
/// usará (AC07), como [musicChordHandOf] faz para a mão em acordes.
String? musicMelodyChordOf(SnapshotMusicVerovio original) {
  final mei = original.mei;
  final music = original.music;
  if (mei == null || music == null) return null;
  final sheet = musicChordsOf(music);
  if (sheet.chords.isEmpty) return null;
  return musicMelodyChordMei(mei, sheet);
}

/// Leva o andamento da introdução para o primeiro compasso do corpo. Os hinos põem
/// o `<tempo>` no compasso `0i`: tirar a introdução (o [_removeIntroMeasures])
/// perderia o andamento, e o Verovio tocaria a 120 (o padrão dele), e não no do
/// arquivo. Só se o primeiro compasso do corpo ainda não tem um.
void _introTempoToBody(XmlDocument document) {
  final measures = document.findAllElements('measure').toList();
  final intro = [
    for (final measure in measures)
      if ((measure.getAttribute('n') ?? '').endsWith('i')) measure,
  ];
  final body = measures.where((measure) => !intro.contains(measure));
  if (body.isEmpty) return;
  final first = body.first;
  bool isTempo(XmlNode node) =>
      node is XmlElement && node.name.local == 'tempo';
  if (first.children.any(isTempo)) return;
  for (final measure in intro) {
    final tempo = measure.children.where(isTempo).firstOrNull;
    if (tempo == null) continue;
    measure.children.remove(tempo);
    first.children.insert(0, tempo);
    return;
  }
}

/// Põe as cifras na pauta de sol (acima da melodia) e escreve `N.C.` na cifra sem
/// acorde. Compara o compasso pelo `xml:id` e o tempo pelo `tstamp`, que são os
/// da [sheet] (a mesma carga).
void _chordsOnStaffOne(XmlDocument document, MusicChordSheet sheet) {
  final noChord = {
    for (final chord in sheet.chords)
      if (chord.kind == 'none') (chord.measureId, chord.beat),
  };
  for (final harm in document.findAllElements('harm').toList()) {
    if (harm.getAttribute('staff') == '2') harm.setAttribute('staff', '1');
    final measure = harm.ancestorElements.where(
      (element) => element.name.local == 'measure',
    );
    final beat = double.tryParse(harm.getAttribute('tstamp') ?? '');
    if (measure.isEmpty || beat == null) continue;
    final id = measure.first.getAttribute('xml:id');
    if (noChord.contains((id, beat))) {
      harm.children
        ..clear()
        ..add(XmlText('N.C.'));
    }
  }
}

// --- AC06 (Tocar pela cifra): a realização de referência na pauta 2 ---------

/// A nota de MIDI [midi] escrita com a letra [step] (0 = dó … 6 = si): a alteração é
/// a que dá o som com essa letra (`Si♭` é `si`, alteração −1, e `Lá♯` é `la`, +1).
MusicSpelledPitch musicSpell(int step, int midi) =>
    (step: step, alter: _alterOf(step, midi % 12), midi: midi);

/// O MEI [mei] (de melodia e cifra, AC03) com a pauta 2 de cada compasso de [bars]
/// (pelo id) escrita com os trechos dele, e os outros compassos como estão (a pauta
/// 2 fica com a pausa de compasso). Os ids saem de [idPrefix] mais o id do compasso,
/// e são os mesmos a cada geração. `null` se a duração de algum trecho não cabe em
/// figuras (a referência não se escreve, e o "Ouvir" não a toca pela metade).
///
/// [mei] é o MEI **na transposição da carga** (as alturas e a armadura já transpostas):
/// quem o carrega depois não o transpõe de novo.
String? musicStaffTwoMei(
  String mei,
  MusicPiece piece,
  Map<String, MusicStaffBar> bars, {
  required String idPrefix,
}) {
  final document = XmlDocument.parse(mei);
  final measures = _measuresOf(document);
  for (final measure in piece.measures) {
    final bar = bars[measure.id];
    final element = measures[measure.id];
    final staff = element == null ? null : _staffTwo(element);
    if (bar == null || element == null || staff == null) continue;
    final written = _staffBar(
      measureId: measure.id,
      fifths: bar.fifths,
      spans: bar.spans,
      prefix: idPrefix,
    );
    if (written == null) return null;
    _clearStaff(element, staff);
    staff.children.add(_layerOf('$idPrefix${measure.id}-l', written.content));
    element.children.addAll(written.ties);
  }
  return document.toXmlString();
}
