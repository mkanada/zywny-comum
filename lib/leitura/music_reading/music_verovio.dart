// LM02/LM03: a música que o medidor (T18) mede, **extraída pelo Verovio**. Dart
// puro, sem Flutter.
//
// Regra do projeto: toda informação musical que vem de um MusicXML ou de um MEI
// é extraída pelo Verovio, nunca pela leitura direta do XML. Daqui não sai conta
// de tempo, de altura nem de repetição que o Verovio já faz: o app só junta o
// que ele entrega.
//
// O que se pede ao Verovio (`MusicVerovio`):
// - o retrato do bridge (`renderToBridgeJson`): a cena (a árvore compasso →
//   pauta → voz → nota/pausa, com o id e a classe de cada elemento), o timemap
//   (com os compassos e as pausas), o MIDI (as ligaduras) e o contexto de
//   notação (letra, oitava, alteração, figura e armadura de cada nota). Tudo
//   numa só chamada, então os ids concordam entre si;
// - os atributos de um elemento (`getElementAttr`): o `n` do compasso, da pauta
//   e da voz, as barras de repetição do compasso e o `grace` da nota.
//
// Decisões:
// - a música é a escrita, uma vez: o timemap do Verovio desdobra as repetições e
//   as casas, e aqui ele é recomposto na ordem da partitura. O compasso mede o
//   que o timemap diz entre o começo dele e o do compasso seguinte; a primeira
//   passada de cada compasso dá o tempo das notas (o `-rend<N>` das voltas não
//   entra). A repetição não soma tempo e a casa 2 vem logo depois da casa 1;
// - o que o Verovio não toca não é música para o medidor: os compassos do fim
//   que o timemap não traz (depois de uma barra final, por exemplo) ficam de
//   fora e se contam em `MusicPiece.unplayedMeasures`; faltar um compasso no
//   meio da peça é erro;
// - os compassos de introdução (`n` terminando em `i`, do Hymn_Grabber) são
//   pulados inteiros, com o que têm dentro (a fórmula e a armadura deles valem);
// - a fórmula de compasso é a que o Verovio **desenhou**: os algarismos (ou o C)
//   da `meterSig` da cena. O `getElementAttr` não acha esse elemento (o id da
//   cena é de uma cópia de desenho), e o contexto de notação não a traz;
// - a armadura de cada nota é a do contexto de notação do Verovio (`key`); a
//   troca de armadura é a mudança dela de uma nota para a seguinte;
// - os ornamentos (trinado, mordente, grupeto) são os que a cena desenha: o MIDI
//   do Verovio não expande o trinado. A nota de cada um é o `startid` do
//   `music.json` do retrato (`MusicPiece.ornamented`), e a rodada não a cobra
//   (LP23, decisão B);
// - a ligadura de valor é a cadeia do MIDI (`tied`): a cabeça e cada
//   continuação que ainda tem outra depois abrem a ligadura, e toda
//   continuação a fecha (e deixa de ser ataque).
import 'dart:convert';

import 'music_piece.dart';
import 'music_timemap.dart';

/// O que o Verovio entrega ao medidor (a única fonte do que se mede). Quem
/// implementa abre a música no Verovio; os testes e a linha de comando usam
/// `ToolkitMusicVerovio` (music_toolkit.dart).
abstract interface class MusicVerovio {
  /// O retrato do bridge (`renderToBridgeJson`) da música carregada: o JSON com
  /// `scene`, `timemap`, `midi` e `pitchpos`.
  String bridge();

  /// Os atributos do elemento [id] (`getElementAttr`), como texto: `n`, `left`,
  /// `right`, `grace`… Vazio se o elemento não tem nenhum.
  Map<String, String> attributes(String id);
}

/// A opção (que o Verovio não conhece) que pede, junto do retrato, o MEI e o
/// `music.json` da música: com eles o app gera o baixo pelas cifras (LM16). Vai
/// nas opções de `ScoreMusicReader.read`; a leitura nativa a atende (a Web ainda
/// não: o retrato volta sem `music` nem `mei`).
const String kMusicDerivationOption = 'musicDerivation';

/// As classes de elemento da cena cujos atributos o leitor pede ao Verovio (o `n`
/// do compasso, da pauta e da voz, as barras de repetição, o `grace` da nota). Quem
/// guarda o retrato do Verovio longe dele (o isolate ou o worker do app) os pede
/// de antemão: [musicSnapshotOf] faz isso, e [SnapshotMusicVerovio] o devolve.
const Set<String> kMusicAttributeClasses = {
  'measure',
  'staff',
  'layer',
  'note',
};

/// Um retrato do Verovio guardado: o JSON do bridge e os atributos dos elementos
/// de [kMusicAttributeClasses], pedidos de antemão. É o que o app recebe do
/// isolate (nativo) ou do worker (Web), onde o Verovio mora; o [readMusic] o lê
/// como lê o Verovio de verdade.
class SnapshotMusicVerovio implements MusicVerovio {
  const SnapshotMusicVerovio(
    this._bridge,
    this._attributes, {
    this.music,
    this.mei,
  });

  /// De um JSON `{"bridge": "...", "attributes": {"id": {"n": "1"}}}` (como o
  /// isolate e o worker o devolvem).
  factory SnapshotMusicVerovio.fromJson(String json) {
    final decoded = jsonDecode(json);
    if (decoded is! Map || decoded['bridge'] is! String) {
      throw const FormatException('retrato do Verovio inválido');
    }
    final raw = decoded['attributes'];
    return SnapshotMusicVerovio(
      decoded['bridge'] as String,
      {
        if (raw is Map)
          for (final entry in raw.entries)
            '${entry.key}': {
              if (entry.value is Map)
                for (final attr in (entry.value as Map).entries)
                  '${attr.key}': '${attr.value}',
            },
      },
      music: decoded['music'] as String?,
      mei: decoded['mei'] as String?,
    );
  }

  final String _bridge;
  final Map<String, Map<String, String>> _attributes;

  /// O `music.json` do Verovio (`renderToMusicJson`: as cifras estruturadas),
  /// quando a leitura o pediu com [kMusicDerivationOption]; senão null.
  final String? music;

  /// O MEI que o Verovio exporta (`getMEI`), nas mesmas condições de [music].
  final String? mei;

  /// O retrato como JSON (o inverso de [SnapshotMusicVerovio.fromJson]).
  String toJson() => jsonEncode({
    'bridge': _bridge,
    'attributes': _attributes,
    if (music != null) 'music': music,
    if (mei != null) 'mei': mei,
  });

  @override
  String bridge() => _bridge;

  @override
  Map<String, String> attributes(String id) => _attributes[id] ?? const {};
}

/// Guarda o retrato de [live]: o bridge e os atributos de todo elemento de
/// [kMusicAttributeClasses] da cena (um pedido ao Verovio por elemento).
SnapshotMusicVerovio musicSnapshotOf(
  MusicVerovio live, {
  String? music,
  String? mei,
}) {
  final bridge = live.bridge();
  final decoded = jsonDecode(bridge);
  final attributes = <String, Map<String, String>>{};
  void walk(Object? node) {
    if (node is Map) {
      final id = node['id'];
      if (id is String && kMusicAttributeClasses.contains(node['class'])) {
        final attrs = live.attributes(id);
        if (attrs.isNotEmpty) attributes[id] = attrs;
      }
      walk(node['children']);
      walk(node['pages']);
      walk(node['root']);
    } else if (node is List) {
      node.forEach(walk);
    }
  }

  if (decoded is Map) walk(decoded['scene']);
  return SnapshotMusicVerovio(bridge, attributes, music: music, mei: mei);
}

/// Os `xml:id` de todas as notas da cena (sem pausas), **inclusive** as dos
/// compassos de introdução que [readMusic] pula e as notas de acorde.
Set<String> musicNoteIds(MusicVerovio verovio) {
  final ids = <String>{};
  void walk(Object? node) {
    if (node is Map) {
      final id = node['id'];
      if (id is String && node['class'] == 'note') ids.add(id);
      walk(node['children']);
      walk(node['pages']);
      walk(node['root']);
    } else if (node is List) {
      node.forEach(walk);
    }
  }

  final decoded = jsonDecode(verovio.bridge());
  if (decoded is Map) walk(decoded['scene']);
  return ids;
}

/// A música lida: as notas e o tempo delas.
typedef MusicRead = ({MusicPiece piece, MusicTimes times});

/// Lê a música que o Verovio tem carregada. Lança [FormatException] se o
/// Verovio não deu o que o medidor precisa (compassos, fórmula de compasso, o
/// tempo ou a altura de uma nota).
MusicRead readMusic(MusicVerovio verovio) {
  final decoded = jsonDecode(verovio.bridge());
  if (decoded is! Map) throw const FormatException('o bridge não é um objeto');
  final scene = _SceneReader(verovio, decoded['scene']);
  final snapshot = _Snapshot(
    timemap: _Timemap.of(decoded['timemap']),
    marks: _Marks.of(decoded['midi']),
    pitches: _pitchEvents(decoded['pitchpos']),
    ornamented: _ornamentedIdsOf(decoded['music']),
  );
  return _build(scene, snapshot);
}

/// O que o Verovio deu além da cena, já decodificado.
class _Snapshot {
  const _Snapshot({
    required this.timemap,
    required this.marks,
    required this.pitches,
    required this.ornamented,
  });

  final _Timemap timemap;
  final _Marks marks;

  /// O contexto de notação de cada nota e pausa, por id.
  final Map<String, Map> pitches;

  /// As notas que levam um ornamento (`MusicPiece.ornamented`).
  final Set<String> ornamented;
}

/// As notas que levam um trinado, um mordente ou um grupeto: o `startid` de cada
/// ornamento do `music.json` (`renderToMusicJson`) que vem no retrato do bridge.
/// Sem o `music` no retrato, vazio.
Set<String> _ornamentedIdsOf(Object? music) {
  if (music is! Map) return const {};
  final ornaments = music['ornaments'];
  if (ornaments is! List) return const {};
  return {
    for (final ornament in ornaments)
      if (ornament is Map && ornament['startid'] is String)
        (ornament['startid'] as String).replaceFirst('#', ''),
  };
}

/// As notas, as pausas e os compassos da cena, na ordem da partitura.
class _SceneReader {
  _SceneReader(this._verovio, Object? scene) {
    final pages = scene is Map ? scene['pages'] : null;
    if (pages is! List) throw const FormatException('o bridge não tem cena');
    for (final page in pages) {
      if (page is Map) _visit(page['root'], _Place());
    }
  }

  final MusicVerovio _verovio;

  /// Os compassos de verdade (sem a introdução), na ordem.
  final List<_SceneMeasure> measures = [];

  /// As notas e pausas dos compassos de verdade, na ordem da cena.
  final List<_SceneEvent> events = [];

  /// As fórmulas de compasso, na ordem em que aparecem, sem repetir vizinhas.
  final List<String> meters = [];

  int introMeasures = 0;

  /// Quantos trinados, mordentes e grupetos a cena desenha.
  int ornaments = 0;

  /// A fórmula vigente (a última `meterSig` vista).
  String? _meter;

  /// O compasso que está sendo percorrido (null fora de um compasso).
  _SceneMeasure? _current;

  void _visit(Object? node, _Place place) {
    if (node is! Map) return;
    final cls = node['class'];
    final id = node['id'];
    var here = place;
    if (cls is String && id is String) {
      switch (cls) {
        case 'measure':
          _measure(id, node, place);
          return;
        case 'staff':
          here = place.onStaff(_intOf(_verovio.attributes(id)['n'], 'staff n'));
        case 'layer':
          here = place.onLayer(_intOf(_verovio.attributes(id)['n'], 'layer n'));
        case 'tuplet':
          here = place.inTuplet();
        case 'graceGrp':
          here = place.inGrace();
        case 'meterSig':
          _setMeter(_meterOf(node));
        case 'note' || 'rest' || 'mRest':
          _event(id, cls, place);
        case 'trill' || 'mordent' || 'turn':
          if (!place.skip) ornaments++;
      }
    }
    _children(node, here);
  }

  void _children(Map node, _Place place) {
    final children = node['children'];
    if (children is! List) return;
    for (final child in children) {
      _visit(child, place);
    }
  }

  void _measure(String id, Map node, _Place place) {
    final attrs = _verovio.attributes(id);
    final label = attrs['n'] ?? '';
    if (label.endsWith('i')) {
      introMeasures++;
      _current = null;
      _children(node, place.skipping());
      return;
    }
    final measure = _SceneMeasure(
      id: id,
      index: measures.length,
      label: label,
      repeatStart: attrs['left'] == 'rptstart' || attrs['left'] == 'rptboth',
      repeatEnd: attrs['right'] == 'rptend' || attrs['right'] == 'rptboth',
    );
    measures.add(measure);
    _current = measure;
    _children(node, place.inMeasure(measure.index));
    final meter = _meter;
    if (meter == null) {
      throw FormatException('o compasso $label não tem fórmula de compasso');
    }
    measure.meter = meter;
    _current = null;
  }

  void _setMeter(String meter) {
    _meter = meter;
    if (meters.isEmpty || meters.last != meter) meters.add(meter);
  }

  void _event(String id, String cls, _Place place) {
    final measure = place.measure;
    if (place.skip || measure == null || _current == null) return;
    final staff = place.staff;
    final layer = place.layer;
    if (staff == null || layer == null) {
      throw FormatException('$cls $id fora de uma voz');
    }
    final isRest = cls != 'note';
    final grace =
        !isRest && (place.grace || _verovio.attributes(id)['grace'] != null);
    events.add(
      _SceneEvent(
        id: id,
        measure: measure,
        staff: staff,
        layer: layer,
        rest: isRest,
        grace: grace,
        tuplet: place.tuplet,
      ),
    );
  }
}

/// Onde a leitura da cena está: o compasso, a pauta, a voz e o que a envolve.
class _Place {
  const _Place({
    this.measure,
    this.staff,
    this.layer,
    this.tuplet = false,
    this.grace = false,
    this.skip = false,
  });

  final int? measure;
  final int? staff;
  final int? layer;
  final bool tuplet;
  final bool grace;

  /// Dentro de um compasso de introdução: só a fórmula e a armadura valem.
  final bool skip;

  _Place inMeasure(int index) => _Place(
    measure: index,
    staff: staff,
    layer: layer,
    tuplet: tuplet,
    grace: grace,
    skip: skip,
  );

  _Place onStaff(int n) => _Place(
    measure: measure,
    staff: n,
    layer: layer,
    tuplet: tuplet,
    grace: grace,
    skip: skip,
  );

  _Place onLayer(int n) => _Place(
    measure: measure,
    staff: staff,
    layer: n,
    tuplet: tuplet,
    grace: grace,
    skip: skip,
  );

  _Place inTuplet() => _Place(
    measure: measure,
    staff: staff,
    layer: layer,
    tuplet: true,
    grace: grace,
    skip: skip,
  );

  _Place inGrace() => _Place(
    measure: measure,
    staff: staff,
    layer: layer,
    tuplet: tuplet,
    grace: true,
    skip: skip,
  );

  _Place skipping() => _Place(
    measure: measure,
    staff: staff,
    layer: layer,
    tuplet: tuplet,
    grace: grace,
    skip: true,
  );
}

class _SceneMeasure {
  _SceneMeasure({
    required this.id,
    required this.index,
    required this.label,
    required this.repeatStart,
    required this.repeatEnd,
  });

  final String id;
  final int index;
  final String label;
  final bool repeatStart;
  final bool repeatEnd;

  /// A fórmula de compasso vigente no fim do compasso.
  String meter = '';
}

class _SceneEvent {
  const _SceneEvent({
    required this.id,
    required this.measure,
    required this.staff,
    required this.layer,
    required this.rest,
    required this.grace,
    required this.tuplet,
  });

  final String id;
  final int measure;
  final int staff;
  final int layer;
  final bool rest;
  final bool grace;
  final bool tuplet;
}

/// Um instante do timemap de uma nota ou pausa: o tempo em semínimas e em
/// milissegundos.
typedef _Stamp = ({double q, double ms});

/// O timemap do Verovio, em índices: quando cada compasso, nota e pausa começa
/// e acaba na primeira passada (as voltas têm o id com `-rend<N>` e não entram).
class _Timemap {
  _Timemap._();

  /// Cada começo de compasso do timemap, na ordem de execução (com as voltas).
  final List<({String id, _Stamp at})> measureStarts = [];

  /// O instante em que a primeira execução de cada compasso começa.
  final Map<String, _Stamp> measureFirst = {};

  /// O índice, em [measureStarts], da primeira execução de cada compasso.
  final Map<String, int> measureIndex = {};

  /// O fim da peça (o último instante do timemap).
  _Stamp end = (q: 0, ms: 0);

  final Map<String, _Stamp> on = {};
  final Map<String, _Stamp> off = {};

  double? tempoBpm;

  factory _Timemap.of(Object? list) {
    if (list is! List || list.isEmpty) {
      throw const FormatException('o Verovio não deu o timemap');
    }
    final map = _Timemap._();
    for (final raw in list) {
      if (raw is! Map) throw const FormatException('timemap inválido');
      final q = raw['qstamp'];
      final ms = raw['tstamp'];
      if (q is! num || ms is! num) {
        throw const FormatException('timemap sem qstamp ou tstamp');
      }
      final at = (q: q.toDouble(), ms: ms.toDouble());
      map.end = at;
      final tempo = raw['tempo'];
      if (map.tempoBpm == null && tempo is num) {
        map.tempoBpm = tempo.toDouble();
      }
      final measure = raw['measureOn'];
      if (measure is String) {
        map.measureIndex.putIfAbsent(measure, () => map.measureStarts.length);
        map.measureFirst.putIfAbsent(measure, () => at);
        map.measureStarts.add((id: measure, at: at));
      }
      // `off` antes de `on`: um id que acaba e volta no mesmo instante (a
      // repetição) fecha a primeira passada antes de abrir a segunda.
      for (final key in const ['off', 'restsOff']) {
        for (final id in _idsOf(raw[key])) {
          if (map.on.containsKey(id)) map.off.putIfAbsent(id, () => at);
        }
      }
      for (final key in const ['on', 'restsOn']) {
        for (final id in _idsOf(raw[key])) {
          map.on.putIfAbsent(id, () => at);
        }
      }
    }
    return map;
  }

  /// Onde o compasso [id] acaba na primeira execução: onde o próximo começa
  /// (qualquer que seja), ou o fim da peça.
  _Stamp endOfMeasure(String id) {
    final index = measureIndex[id];
    if (index == null) {
      throw FormatException('o timemap não tem o compasso $id');
    }
    final next = index + 1;
    return next < measureStarts.length ? measureStarts[next].at : end;
  }
}

Iterable<String> _idsOf(Object? list) =>
    list is List ? list.whereType<String>() : const <String>[];

/// O que o MIDI do Verovio diz das notas: as ligaduras de valor.
class _Marks {
  _Marks._();

  /// As notas que abrem uma ligadura (têm continuação depois delas).
  final Set<String> tieStarts = {};

  /// As notas que são continuação de uma ligadura.
  final Set<String> tieEnds = {};

  factory _Marks.of(Object? midi) {
    final marks = _Marks._();
    final notes = midi is Map ? midi['notes'] : null;
    if (notes is! List) return marks;
    for (final raw in notes) {
      if (raw is! Map) continue;
      final id = raw['id'];
      if (id is! String) continue;
      final tied = _idsOf(raw['tied']).toList();
      if (tied.isNotEmpty) {
        // A cadeia é a cabeça e as continuações, na ordem: cada uma abre a
        // ligadura da seguinte, e a última só a fecha.
        marks.tieStarts
          ..add(id)
          ..addAll(tied.take(tied.length - 1));
        marks.tieEnds.addAll(tied);
      }
    }
    return marks;
  }
}

/// O contexto de notação de cada nota e pausa (`pitchpos`), por id.
Map<String, Map> _pitchEvents(Object? pitchpos) {
  final events = pitchpos is Map ? pitchpos['events'] : null;
  if (events is! Map) return const {};
  return {
    for (final entry in events.entries)
      if (entry.key is String && entry.value is Map)
        entry.key as String: entry.value as Map,
  };
}

/// Onde cada compasso que o Verovio toca começa na peça escrita uma vez.
class _Timeline {
  const _Timeline(this.measures, this.starts, this.lengths);

  /// Os compassos tocados, na ordem da partitura.
  final List<_SceneMeasure> measures;

  /// Onde cada um começa, em semínimas e em milissegundos.
  final List<({double q, double ms})> starts;

  /// Quanto cada um mede, em semínimas.
  final List<double> lengths;
}

/// Recompõe o tempo na ordem da partitura. Os compassos do fim que o timemap não
/// traz ficam de fora (faltar um no meio é erro).
_Timeline _timelineOf(_SceneReader scene, _Timemap timemap) {
  var played = scene.measures.length;
  while (played > 0 &&
      !timemap.measureFirst.containsKey(scene.measures[played - 1].id)) {
    played--;
  }
  if (played == 0) {
    throw const FormatException('o timemap não tem compasso nenhum da cena');
  }
  final measures = scene.measures.sublist(0, played);
  final starts = <({double q, double ms})>[];
  final lengths = <double>[];
  var q = 0.0;
  var ms = 0.0;
  for (final measure in measures) {
    final first = timemap.measureFirst[measure.id];
    if (first == null) {
      throw FormatException('o timemap não tem o compasso ${measure.label}');
    }
    final end = timemap.endOfMeasure(measure.id);
    starts.add((q: q, ms: ms));
    lengths.add(end.q - first.q);
    q += end.q - first.q;
    ms += end.ms - first.ms;
  }
  return _Timeline(measures, starts, lengths);
}

/// As notas e pausas dos compassos tocados, e o que se tira delas.
class _Events {
  final List<MusicNote> notes = [];
  final Map<String, double> startMs = {};
  final Map<String, double> endMs = {};

  /// A armadura de cada nota com som, na ordem da cena.
  final List<String> keys = [];
}

_Events _eventsOf(_SceneReader scene, _Snapshot snapshot, _Timeline timeline) {
  final timemap = snapshot.timemap;
  final events = _Events();
  for (final event in scene.events) {
    if (event.measure >= timeline.measures.length) continue;
    final measure = timeline.measures[event.measure];
    final first = timemap.measureFirst[measure.id]!;
    final begin = timemap.on[event.id];
    final finish = timemap.off[event.id];
    final pitch = snapshot.pitches[event.id];
    if (begin == null || finish == null || pitch == null) {
      throw FormatException(
        'o Verovio não deu o tempo ou a altura de ${event.id} '
        '(compasso ${measure.label})',
      );
    }
    final base = timeline.starts[event.measure];
    if (!event.rest) {
      events.startMs[event.id] = base.ms + begin.ms - first.ms;
      events.endMs[event.id] = base.ms + finish.ms - first.ms;
      events.keys.add(_keyOf(pitch['key']));
    }
    events.notes.add(
      _note(event, pitch, (
        onset: base.q + begin.q - first.q,
        length: event.grace ? 0.0 : finish.q - begin.q,
        tieStart: snapshot.marks.tieStarts.contains(event.id),
        tieEnd: snapshot.marks.tieEnds.contains(event.id),
      )),
    );
  }
  return events;
}

/// Monta a peça e os tempos a partir do que o Verovio deu.
MusicRead _build(_SceneReader scene, _Snapshot snapshot) {
  if (scene.measures.isEmpty) {
    throw const FormatException('o Verovio não deu compassos');
  }
  final timeline = _timelineOf(scene, snapshot.timemap);
  final events = _eventsOf(scene, snapshot, timeline);

  // A ordem da cena desempata (o `sort` do Dart não é estável).
  final order = {
    for (var i = 0; i < events.notes.length; i++) events.notes[i]: i,
  };
  final notes = [...events.notes]
    ..sort((a, b) {
      final byNote = _compare(a, b);
      return byNote != 0 ? byNote : order[a]!.compareTo(order[b]!);
    });
  final keys = events.keys;
  var keyChanges = 0;
  for (var i = 1; i < keys.length; i++) {
    if (keys[i] != keys[i - 1]) keyChanges++;
  }
  final tempo = snapshot.timemap.tempoBpm;
  final piece = MusicPiece(
    measures: [
      for (final measure in timeline.measures)
        MusicMeasure(
          label: measure.label,
          id: measure.id,
          start: timeline.starts[measure.index].q,
          length: timeline.lengths[measure.index],
          meter: measure.meter,
          repeatStart: measure.repeatStart,
          repeatEnd: measure.repeatEnd,
        ),
    ],
    notes: notes,
    keyFifths: keys.isEmpty ? 0 : _fifthsOf(keys.first),
    meters: scene.meters,
    keyChanges: keyChanges,
    ornaments: scene.ornaments,
    ornamented: snapshot.ornamented,
    tempoBpm: tempo,
    introMeasures: scene.introMeasures,
    unplayedMeasures: scene.measures.length - timeline.measures.length,
  );
  final times = MusicTimes(
    startMs: events.startMs,
    endMs: events.endMs,
    tempoBpm: tempo,
  );
  return (piece: piece, times: times);
}

/// Os passos pelas letras do Verovio (`pn`): 0 = dó … 6 = si.
const List<String> _stepNames = ['c', 'd', 'e', 'f', 'g', 'a', 'b'];

/// Onde a nota cai na peça escrita uma vez, e as ligaduras dela.
typedef _Timing = ({double onset, double length, bool tieStart, bool tieEnd});

MusicNote _note(_SceneEvent event, Map pitch, _Timing timing) {
  final dur = pitch['dur'];
  final dots = pitch['dots'];
  int? step;
  int? octave;
  var alter = 0;
  if (!event.rest) {
    step = _stepNames.indexOf('${pitch['pn']}');
    final o = pitch['o'];
    final alt = pitch['alt'];
    if (step < 0 || o is! num || alt is! num) {
      throw FormatException(
        'altura sem letra, oitava ou alteração: ${event.id}',
      );
    }
    octave = o.toInt();
    alter = alt.toInt();
  }
  return MusicNote(
    id: event.id,
    measure: event.measure,
    staff: event.staff,
    layer: event.layer,
    onset: timing.onset,
    length: timing.length,
    dur: dur is num ? dur.toInt() : 0,
    dots: dots is num ? dots.toInt() : 0,
    rest: event.rest,
    step: step,
    octave: octave,
    alter: alter,
    tieStart: timing.tieStart,
    tieEnd: timing.tieEnd,
    grace: event.grace,
    tuplet: event.tuplet,
  );
}

/// Ordem das notas: onset, pauta, voz, pausa antes de nota, altura mais baixa.
int _compare(MusicNote a, MusicNote b) {
  final onset = a.onset.compareTo(b.onset);
  if (onset != 0) return onset;
  final staff = a.staff.compareTo(b.staff);
  if (staff != 0) return staff;
  final layer = a.layer.compareTo(b.layer);
  if (layer != 0) return layer;
  if (a.rest != b.rest) return a.rest ? -1 : 1;
  return (a.diatonic ?? 0).compareTo(b.diatonic ?? 0);
}

/// A armadura de uma nota como texto comparável (`key` do contexto de notação:
/// letra → alteração; vazio é dó maior).
String _keyOf(Object? key) {
  if (key is! Map || key.isEmpty) return '';
  final letters = key.keys.map((k) => '$k').toList()..sort();
  return [for (final letter in letters) '$letter${key[letter]}'].join(',');
}

/// A armadura em sustenidos (+) ou bemóis (−), do texto de [_keyOf]: a soma das
/// alterações das letras (a armadura fora do padrão também sai assim).
int _fifthsOf(String key) {
  if (key.isEmpty) return 0;
  var sum = 0;
  for (final item in key.split(',')) {
    sum += int.parse(item.substring(1));
  }
  return sum;
}

/// Os glifos de fórmula de compasso (SMuFL): os algarismos de `E080` a `E089`, o
/// C (`E08A`, 4/4) e o C cortado (`E08B`, 2/2).
const int _glyphDigit0 = 0xE080;
const int _glyphCommon = 0xE08A;
const int _glyphCut = 0xE08B;

/// A fórmula (`count/unit`) de uma `meterSig` da cena: os algarismos de cima são
/// o numerador e os de baixo o denominador (cada fileira, da esquerda para a
/// direita), ou o C e o C cortado.
String _meterOf(Map node) {
  final glyphs = <({int code, double x, double y})>[];
  final children = node['children'];
  if (children is List) {
    for (final child in children) {
      if (child is! Map || child['t'] != 'u') continue;
      final name = child['g'];
      final x = child['x'];
      final y = child['y'];
      if (name is! String || x is! num || y is! num) continue;
      final code = int.tryParse(name.split(':').last, radix: 16);
      if (code != null) {
        glyphs.add((code: code, x: x.toDouble(), y: y.toDouble()));
      }
    }
  }
  if (glyphs.length == 1 && glyphs.first.code == _glyphCommon) return '4/4';
  if (glyphs.length == 1 && glyphs.first.code == _glyphCut) return '2/2';
  final digits = glyphs
      .where((g) => g.code >= _glyphDigit0 && g.code < _glyphDigit0 + 10)
      .toList();
  final rows = {for (final g in digits) g.y}.toList()..sort();
  if (rows.length != 2) {
    throw FormatException('fórmula de compasso ilegível: ${node['id']}');
  }
  String number(double row) {
    final line = digits.where((g) => g.y == row).toList()
      ..sort((a, b) => a.x.compareTo(b.x));
    return line.map((g) => g.code - _glyphDigit0).join();
  }

  return '${number(rows.first)}/${number(rows.last)}';
}

int _intOf(String? text, String what) {
  final value = int.tryParse(text ?? '');
  if (value == null) throw FormatException('$what sem número válido: $text');
  return value;
}
