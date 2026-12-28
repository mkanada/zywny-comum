// Modelo imutável do formato `.vsb` (Verovio Score Bridge).
//
// Corresponde a docs/formato/especificacao-v1.md. Os nomes de campo e a
// estrutura de classes seguem a especificação seção a seção; os comentários
// citam a seção correspondente onde a regra não é óbvia pelo nome do campo.
library;

import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart' show immutable;

import 'expansion.dart';
import 'glyph_cache.dart';
import 'hit_test.dart';
import 'parser.dart' as parser;

/// Exceção lançada quando um documento `.vsb`/JSON está malformado.
///
/// [path] é o caminho do campo culpado no documento, no mesmo estilo que um
/// erro de `JSON.parse` aponta uma linha: por exemplo
/// `pages[2].children[17].v`.
class VsbFormatException implements Exception {
  final String path;
  final String message;

  const VsbFormatException(this.path, this.message);

  @override
  String toString() => 'VsbFormatException: $path: $message';
}

/// Lançada quando `manifest.version` é maior que a versão suportada por este
/// leitor. Nunca se tenta renderizar um documento com versão desconhecida.
class UnsupportedVsbVersionException implements Exception {
  final int version;

  const UnsupportedVsbVersionException(this.version);

  String get message =>
      'versão de formato .vsb não suportada: $version (esperado 1)';

  @override
  String toString() => 'UnsupportedVsbVersionException: $message';
}

/// `manifest.json` (§2.1).
class VsbManifest {
  final String format;
  final int version;
  final String generator;
  final int pageCount;
  final VsbManifestFiles files;

  const VsbManifest({
    required this.format,
    required this.version,
    required this.generator,
    required this.pageCount,
    required this.files,
  });
}

class VsbManifestFiles {
  final String scene;
  final String glyphs;
  final String? timemap;
  final String? meta;
  final String? alternates;
  final String? midi;
  final String? pitchpos;
  final String? music;

  const VsbManifestFiles({
    required this.scene,
    required this.glyphs,
    this.timemap,
    this.meta,
    this.alternates,
    this.midi,
    this.pitchpos,
    this.music,
  });
}

/// Uma pessoa creditada em `meta.json` (§2.3).
class VsbCreator {
  final String name;

  /// `composer`, `lyricist`, `arranger`...; `null` quando o arquivo não diz.
  final String? role;

  const VsbCreator({required this.name, this.role});
}

/// `meta.json` (§2.3): título e autores da peça, do documento inteiro — nunca
/// por página. Todos os campos são opcionais.
class VsbMeta {
  final String? title;
  final List<VsbCreator> creators;

  const VsbMeta({this.title, this.creators = const []});

  /// Nome do primeiro crédito com o papel `composer`, se houver.
  String? get composer => creatorWithRole('composer');

  /// Nome do primeiro crédito com o papel dado, se houver.
  String? creatorWithRole(String role) {
    for (final creator in creators) {
      if (creator.role == role) return creator.name;
    }
    return null;
  }
}

/// Uma nota de `midi.json` (§2.7): um evento que o exportador MIDI do
/// Verovio emitiria para um `.mid` — pitch, canal, programa e velocity já
/// resolvidos (transposição/8va aplicadas, ligadura unida) — com o `xml:id`
/// de origem e o tempo já em milissegundos, no mesmo relógio de
/// [TimemapEntry.tstamp].
///
/// Numa ligadura, [id] é o id da **primeira** nota da cadeia e [offMs] já é
/// o fim da cadeia inteira; [tied] lista os ids das notas de continuação,
/// que o leitor considera cobertas por este evento (não precisam de toque
/// nem de destaque próprios). Num ornamento (trinado/tremolo) expandido pelo
/// exportador MIDI em várias notas curtas, [id] se repete numa entrada por
/// sub-nota, cada uma com [ornament] `true`.
class MidiNote {
  final String id;
  final double onMs;
  final double offMs;

  /// Altura MIDI 0-127, já com transposição de instrumento e 8va/8vb.
  final int pitch;

  /// Número (`@n`) da pauta de origem (piano: 1 = mão direita, 2 = mão
  /// esquerda, por convenção do corpus).
  final int staff;
  final int layer;

  /// Canal MIDI 0-15.
  final int channel;

  /// Programa MIDI (General MIDI) do instrumento.
  final int program;

  /// Velocity 1-127.
  final int velocity;

  /// Ids das notas de continuação da ligadura, na ordem em que aparecem;
  /// vazia quando esta nota não é cabeça de nenhuma ligadura.
  final List<String> tied;

  /// `true` quando esta entrada é uma das notas curtas em que o exportador
  /// MIDI expande um trinado/tremolo/mordente.
  final bool ornament;

  const MidiNote({
    required this.id,
    required this.onMs,
    required this.offMs,
    required this.pitch,
    required this.staff,
    required this.layer,
    this.channel = 0,
    this.program = 0,
    required this.velocity,
    this.tied = const [],
    this.ornament = false,
  });
}

/// Direção de um evento de pedal de sustain (§2.7). `@dir="half"` e um
/// `<pedal>` sem `@dir` não geram evento — o exportador MIDI também não os
/// trata, então não há valor correspondente aqui.
enum PedalDir { down, up }

/// Um evento de pedal de `midi.json` (§2.7). [id] é o `xml:id` do elemento
/// `<pedal>` de origem — **não** aparece no timemap.
class MidiPedal {
  final String id;
  final double timeMs;
  final PedalDir dir;
  final int staff;
  final int channel;

  const MidiPedal({
    required this.id,
    required this.timeMs,
    required this.dir,
    required this.staff,
    this.channel = 0,
  });
}

/// `midi.json` (§2.7): os eventos que o exportador MIDI do Verovio emitiria
/// para a peça, com o `xml:id` de origem.
class VsbMidi {
  /// Ordenado por [MidiNote.onMs] (critério de desempate: pauta, camada,
  /// pitch — mesma ordem que `BridgeWriter::WriteMidi` grava).
  final List<MidiNote> notes;

  /// Ordenado por [MidiPedal.timeMs].
  final List<MidiPedal> pedal;

  VsbMidi({required this.notes, required this.pedal});

  /// Índice `xml:id → notas`, construído uma vez, na primeira consulta a
  /// [notesOf]: cada nota indexa o próprio [MidiNote.id] e cada id em
  /// [MidiNote.tied] (múltiplas notas podem compartilhar um id — ornamento).
  late final Map<String, List<MidiNote>> _byId = _buildIndex();

  Map<String, List<MidiNote>> _buildIndex() {
    final index = <String, List<MidiNote>>{};
    for (final note in notes) {
      (index[note.id] ??= <MidiNote>[]).add(note);
      for (final tiedId in note.tied) {
        (index[tiedId] ??= <MidiNote>[]).add(note);
      }
    }
    return index;
  }

  /// As notas correspondentes a [id]: a própria nota (cabeça, se ligada),
  /// as notas cuja cadeia de ligadura o cobre, ou as sub-notas de um
  /// ornamento que compartilham este id. Vazia se [id] não tem nota
  /// correspondente (silenciosa, `@vel="0"`, `sameas`, cue com
  /// `--midi-no-cue` — mesma regra de exceções de G01).
  List<MidiNote> notesOf(String id) => _byId[id] ?? const [];
}

/// Contexto de notação de uma nota ou pausa (`pitchpos.json`, §2.8): o que o
/// host precisa para calcular onde uma tecla qualquer ficaria escrita naquele
/// ponto da partitura (a nota fantasma, §10).
class PitchEvent {
  /// `true` para nota (`t: "n"`), `false` para pausa (`t: "r"`).
  final bool isNote;

  /// `clefLocOffset` da clave vigente na pauta onde o elemento é desenhado.
  final int clefOffset;

  /// Semitons entre som e escrita (transposição + 8va/8vb); som = escrita + shift.
  final int shift;

  /// Alteração da armadura vigente, por letra minúscula (`"f"` → +1).
  final Map<String, int> key;

  /// Alteração em vigor por letra+oitava (`"g4"`) na coluna do elemento; só as
  /// que diferem da armadura.
  final Map<String, int> accidentals;

  /// Só nota: letra escrita ('c'…'b'), oitava escrita, alteração sonora e o
  /// `loc` com que o Verovio desenhou a cabeça.
  final String? pname;
  final int? octave;
  final int? alter;
  final int? loc;

  /// Figura **escrita** (§2.8, G08a): o denominador da duração (`1` semibreve,
  /// `2` mínima, `4` semínima, `8`, … `1024`). `null` quando o campo falta —
  /// `.vsb` anterior à nota escondida, `mRest`, breve/longa ou figura sem
  /// `@dur`; o host trata como "figura desconhecida".
  final int? dur;

  /// Pontos de aumento (`0` se ausente). Só tem sentido com [dur].
  final int dots;

  const PitchEvent({
    required this.isNote,
    required this.clefOffset,
    required this.shift,
    required this.key,
    required this.accidentals,
    this.pname,
    this.octave,
    this.alter,
    this.loc,
    this.dur,
    this.dots = 0,
  });
}

/// `pitchpos.json` (§2.8), indexado pelo id **notado** (use
/// [VsbDocument.sceneIdOf] para ids expandidos do timemap).
class VsbPitchPos {
  final Map<String, PitchEvent> events;

  const VsbPitchPos(this.events);
}

/// Um trinado, mordente ou grupeto escrito (`music.json`, `ornaments`, §2.9).
class ScoreOrnament {
  const ScoreOrnament({
    required this.kind,
    required this.startId,
    this.upper,
    this.delayed = false,
    this.accidUpper,
    this.accidLower,
  });

  /// `trill`, `mordent` ou `turn`.
  final String kind;

  /// O id da nota (ou do acorde) que leva o sinal.
  final String startId;

  /// O lado do mordente e do grupeto: `true` para cima (o mordente que vai à
  /// nota de cima, o grupeto que começa nela), `false` para baixo. `null` quando
  /// a partitura não diz (o trinado nunca diz).
  final bool? upper;

  /// O grupeto que se toca depois da nota, e não no lugar dela.
  final bool delayed;

  /// A alteração escrita no sinal para a nota de cima e a de baixo.
  final int? accidUpper;
  final int? accidLower;
}

/// Uma dinâmica escrita (`music.json`, `dynamics`, §2.9).
class ScoreDynamic {
  const ScoreDynamic({required this.startId, required this.level});

  /// A primeira nota a partir da marca.
  final String startId;

  /// Como escrita: `p`, `mf`, `sfz`…
  final String level;
}

/// Um crescendo ou diminuendo (`hairpins`), da primeira à última nota.
class ScoreHairpin {
  const ScoreHairpin({
    required this.startId,
    required this.endId,
    required this.crescendo,
  });

  final String startId;
  final String endId;
  final bool crescendo;
}

/// O que o app usa do `music.json` (§2.9): os enfeites, as apojaturas, o acorde
/// de cada nota e as marcas de expressão escritas. Um Verovio antigo não manda
/// as marcas: ficam vazias.
class VsbMusic {
  const VsbMusic({
    this.ornaments = const [],
    this.graceNotes = const {},
    this.chordOf = const {},
    this.dynamics = const [],
    this.hairpins = const [],
    this.slurs = const [],
    this.staccato = const {},
    this.accents = const {},
    this.arpeggios = const {},
    this.fingerings = const {},
  });

  final List<ScoreDynamic> dynamics;
  final List<ScoreHairpin> hairpins;

  /// A primeira e a última nota de cada ligadura de expressão.
  final List<(String, String)> slurs;

  /// As notas em staccato e as acentuadas.
  final Set<String> staccato;
  final Set<String> accents;

  /// As notas de acordes arpejados.
  final Set<String> arpeggios;

  /// O dedilhado escrito de cada nota.
  final Map<String, String> fingerings;

  final List<ScoreOrnament> ornaments;

  /// Os ids das apojaturas, longas e breves.
  final Set<String> graceNotes;

  /// O id do acorde de cada nota que está num.
  final Map<String, String> chordOf;
}

/// Geometria de uma pauta (nó `staff`, §5.1) para a nota fantasma.
class StaffGeometry {
  /// y da linha de cima.
  final double topY;

  /// Meio-espaço: distância entre uma linha e o espaço seguinte (o `loc` sobe
  /// 1 por [unit]).
  final double unit;
  final int lines;

  /// Espessura e extensão (quanto passa da cabeça, de cada lado) das linhas
  /// suplementares; [ledgerCue] só existe quando difere (cue/grace).
  final double ledgerThickness;
  final double ledgerExtension;
  final double? ledgerCueThickness;
  final double? ledgerCueExtension;

  /// `[sx, sy]` de um glifo de tamanho normal na pauta.
  final double glyphScaleX;
  final double glyphScaleY;

  const StaffGeometry({
    required this.topY,
    required this.unit,
    required this.lines,
    required this.ledgerThickness,
    required this.ledgerExtension,
    this.ledgerCueThickness,
    this.ledgerCueExtension,
    required this.glyphScaleX,
    required this.glyphScaleY,
  });

  bool get hasLedgerCue => ledgerCueThickness != null;
}

/// Referência a **qualquer** página do documento (§2.5, P03a/P00): uma
/// página normal (`sequence == null`, `index` em [VsbDocument.pages]) ou a
/// página `index` de uma sequência alternativa (`sequence` é o índice dela em
/// [VsbDocument.alternates]). A indexação que o usuário vê (`goToPage`,
/// `currentPage`, `pageCount`) continua falando só de páginas normais
/// (D-ALT-INDICE) — `PageRef` é usado só no modo player.
@immutable
class PageRef {
  const PageRef(this.index, {this.sequence});

  final int? sequence;
  final int index;

  /// `false` para a página normal `index`; `true` para uma página de
  /// [VsbDocument.alternates].
  bool get isAlternate => sequence != null;

  @override
  bool operator ==(Object other) =>
      other is PageRef && other.sequence == sequence && other.index == index;

  @override
  int get hashCode => Object.hash(sequence, index);

  @override
  String toString() =>
      isAlternate ? 'PageRef($index, sequence: $sequence)' : 'PageRef($index)';
}

/// Uma sequência alternativa de `alternates.json` (§2.5): a paginação do
/// trecho que começa no compasso [start] até o fim da peça, usada só pelo
/// player quando um salto de repetição muda de página (P00).
///
/// [geometry] é montada sobre **só** as páginas desta sequência, com sua
/// própria resolução de ids expandidos (E02a) construída sobre os mesmos
/// `xml:id` — que se repetem entre sequências e páginas normais por
/// construção (§2.5), o que tornaria um índice único ambíguo:
/// `elementOf`/`rectForId` têm que devolver a posição **dentro desta
/// sequência**, não a de outra ocorrência do mesmo id em outro lugar.
class AlternateSequence {
  final String start;
  final List<ScenePage> pages;

  /// Dicionário de glifos do documento (o mesmo de `VsbDocument.glyphs`), para
  /// a cabeça da nota em [geometry] (`noteheadRectOf`).
  final Map<String, GlyphDef> glyphs;

  AlternateSequence({
    required this.start,
    required this.pages,
    this.glyphs = const {},
  });

  late final IdExpansion _expansion = IdExpansion({
    for (final page in pages) ...page.byId.keys,
  });

  late final ScoreGeometry geometry = ScoreGeometry.forPages(
    pages,
    sceneIdOf: _expansion.sceneIdOf,
    glyphs: glyphs,
  );
}

/// Documento completo: manifest + dicionário de glifos + páginas + timemap e
/// metadados opcionais (§2.2).
class VsbDocument {
  final VsbManifest manifest;
  final Map<String, GlyphDef> glyphs;
  final List<ScenePage> pages;
  final List<TimemapEntry>? timemap;

  /// Título e autores da peça (§2.3); `null` quando o arquivo de origem não
  /// tinha nenhum dos dois.
  final VsbMeta? meta;

  /// Eventos do exportador MIDI (§2.7); `null` quando o pacote não traz
  /// `midi.json` (peça sem nenhuma nota tocável, ou leitor de antes de G01).
  final VsbMidi? midi;

  /// Contexto de notação por nota/pausa (§2.8); `null` sem o arquivo (peça sem
  /// nota nem pausa, ou `.vsb` anterior à nota fantasma) — nesse caso não há
  /// fantasma e nada mais quebra.
  final VsbPitchPos? pitchPos;

  /// Sequências alternativas de `alternates.json` (§2.5); vazia quando o
  /// pacote não tem o arquivo (peça sem repetição, ou leitor de antes de
  /// P03a). Parse **preguiçoso**: o parser só monta a árvore de página na
  /// primeira consulta a este campo, não em [VsbDocument.fromBytes]/
  /// [VsbDocument.fromJson] — medido na Maple Leaf Rag (8 sequências, a peça
  /// do corpus com mais): montar sempre custava 4,6× o tempo de parse do
  /// resto do documento (410 ms vs. 89 ms), e a maioria dos hosts só
  /// consulta `alternates` quando um salto de repetição precisa dela
  /// (P04a), não a cada arquivo aberto.
  late final List<AlternateSequence> alternates = _alternatesLoader();
  final List<AlternateSequence> Function() _alternatesLoader;

  /// Os enfeites e as apojaturas de `music.json` (§2.9); vazio num pacote sem
  /// o arquivo. Parse preguiçoso, como [alternates]: só a rodada que cobra ou
  /// aceita o enfeite o lê.
  late final VsbMusic music = _musicLoader();
  final VsbMusic Function() _musicLoader;

  VsbDocument({
    required this.manifest,
    required this.glyphs,
    required this.pages,
    this.timemap,
    this.meta,
    this.midi,
    this.pitchPos,
    List<AlternateSequence>? alternates,
    List<AlternateSequence> Function()? alternatesLoader,
    VsbMusic Function()? musicLoader,
  }) : assert(
         alternates == null || alternatesLoader == null,
         'passe alternates ou alternatesLoader, não os dois',
       ),
       _alternatesLoader = alternatesLoader ?? (() => alternates ?? const []),
       _musicLoader = musicLoader ?? (() => const VsbMusic());

  /// Cache de contornos de glifo (R03a): uma instância por documento,
  /// compartilhada por todas as páginas e painters.
  late final GlyphCache glyphCache = GlyphCache(glyphs);

  /// Mapa `id → (página, bbox, classe)` e hit-test (A04a) das páginas
  /// **normais**, montado uma vez, na primeira consulta. Para uma sequência
  /// alternativa, use [geometryOf] ou `alternates[k].geometry`.
  late final ScoreGeometry geometry = ScoreGeometry(this);

  /// Resolução de ids expandidos do timemap (E02a), montada uma vez, na
  /// primeira consulta.
  late final IdExpansion _expansion = IdExpansion({
    for (final page in pages) ...page.byId.keys,
  });

  /// Id do nó da cena que [id] representa (ele mesmo, ou a base de um
  /// `-rend<N>`), ou `null` se [id] não pertence à cena. Regra do sufixo de
  /// D-EXPMAP — docs/formato/especificacao-v1.md §2.4.
  String? sceneIdOf(String id) => _expansion.sceneIdOf(id);

  /// A execução (passagem) que [id] representa: `N` de `-rend<N>`; `1` para
  /// o id da cena.
  int passOf(String id) => _expansion.passOf(id);

  /// A página referenciada por [ref] — normal, ou de uma sequência
  /// alternativa.
  ScenePage pageAt(PageRef ref) {
    final sequence = ref.sequence;
    return sequence == null
        ? pages[ref.index]
        : alternates[sequence].pages[ref.index];
  }

  /// A geometria (A04a) do escopo de [sequence]: [geometry] (páginas
  /// normais) quando `null`, senão `alternates[sequence].geometry`.
  ScoreGeometry geometryOf(int? sequence) =>
      sequence == null ? geometry : alternates[sequence].geometry;

  /// A sequência alternativa cujo [AlternateSequence.start] é [measureId], ou
  /// `null` se não houver uma (a peça não tem repetição, ou [measureId] não é
  /// ponto de chegada de nenhum salto — §2.5).
  AlternateSequence? alternateStartingAt(String measureId) {
    for (final sequence in alternates) {
      if (sequence.start == measureId) return sequence;
    }
    return null;
  }

  /// Faz o parse de um `.vsb` (zip) ou de um JSON único (`-t vsb-json`),
  /// detectando o formato pela assinatura `PK` do zip (§2).
  factory VsbDocument.fromBytes(Uint8List bytes) =>
      parser.parseVsbDocumentBytes(bytes);

  /// Faz o parse da raiz de um JSON único já decodificado (§2.2).
  factory VsbDocument.fromJson(Map<String, dynamic> json) =>
      parser.parseVsbDocumentJson(json);
}

/// Uma entrada de `glyphs.json` (§4).
class GlyphDef {
  final String font;
  final String codepoint;
  final int unitsPerEm;
  final double horizAdvX;
  final GlyphBBox bbox;
  final List<BezierPath> paths;

  const GlyphDef({
    required this.font,
    required this.codepoint,
    required this.unitsPerEm,
    required this.horizAdvX,
    required this.bbox,
    required this.paths,
  });
}

/// Bbox de metadados de um glifo (§4).
///
/// O JSON usa `[x, y, width, height]` na escala guardada por
/// `Glyph::SetBoundingBox`: 10 vezes a escala dos contornos e com o eixo Y
/// apontando para cima. Use [toContourRect] para obter a bbox no sistema dos
/// contornos, já dividida por 10 e com Y apontando para baixo.
class GlyphBBox {
  final double x;
  final double y;
  final double width;
  final double height;

  const GlyphBBox({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  Rect toContourRect() {
    return Rect.fromLTRB(
      x / 10.0,
      -(y + height) / 10.0,
      (x + width) / 10.0,
      -y / 10.0,
    );
  }
}

/// Um subpath dentro de `paths` (glifo ou forma `p`), §4/§4.1.
///
/// `v`/`i`/`o` são arrays **planos** de pares x,y (não convertidos para
/// `Offset`) para manter o parse rápido e a memória baixa — são os arrays com
/// maior volume de números no formato.
class BezierPath {
  final bool closed;
  final Float64List v;
  final Float64List i;
  final Float64List o;

  const BezierPath({
    required this.closed,
    required this.v,
    required this.i,
    required this.o,
  });
}

/// Ajuste de página pré-computado (§3): `translate(tx, ty)`, `scale(scale)`.
class PageFit {
  final double scale;
  final double tx;
  final double ty;

  const PageFit({required this.scale, required this.tx, required this.ty});
}

/// Entrada do índice plano de elementos endereçáveis (§5.5), derivada da
/// árvore no parse — o formato não a carrega.
class IndexEntry {
  final String id;
  final String className;
  final int nodePath;
  final Rect bbox;

  const IndexEntry({
    required this.id,
    required this.className,
    required this.nodePath,
    required this.bbox,
  });
}

/// Uma página de `scene.json` (§5).
class ScenePage {
  final int index;
  final int width;
  final int height;
  final int contentHeight;
  final double viewBoxFactor;
  final Rect viewBox;
  final int baseWidth;
  final int baseHeight;
  final double userScaleX;
  final double userScaleY;
  final int widthPx;
  final int heightPx;
  final PageFit fit;
  final Offset origin;
  final SceneNode root;

  /// Índice plano de elementos endereçáveis em pré-ordem (§5.5). Como [byId],
  /// é construído no percurso da árvore durante o parse — não vem do JSON.
  final List<IndexEntry> elements;

  /// Índice `xml:id` → nó, construído numa única passada de percurso da
  /// árvore durante o parse (não vem do JSON).
  final Map<String, SceneNode> byId;

  const ScenePage({
    required this.index,
    required this.width,
    required this.height,
    required this.contentHeight,
    required this.viewBoxFactor,
    required this.viewBox,
    required this.baseWidth,
    required this.baseHeight,
    required this.userScaleX,
    required this.userScaleY,
    required this.widthPx,
    required this.heightPx,
    required this.fit,
    required this.origin,
    required this.root,
    required this.elements,
    required this.byId,
  });

  /// `xml:id` do primeiro nó de classe `measure` em pré-ordem (§5.5), ou
  /// `null` se a página não tiver nenhum. Usado por `ScoreViewState.showPage`
  /// (P03b) para achar a página normal "equivalente" a uma sequência
  /// alternativa (D-ALT-INDICE) — a mesma regra que P02b usa em C++
  /// (`FindFirstMeasureNode`) para `firstOfNormalPage`.
  String? get firstMeasureId {
    for (final e in elements) {
      if (e.className.split(' ').contains('measure')) return e.id;
    }
    return null;
  }
}

/// Cor de preenchimento/traço (§5.2): herdar do ancestral, não pintar, ou uma
/// cor explícita `#rrggbb`.
sealed class ScenePaint {
  const ScenePaint();

  static const ScenePaint inherit = _InheritPaint();
  static const ScenePaint none = _NonePaint();
}

class _InheritPaint extends ScenePaint {
  const _InheritPaint();
}

class _NonePaint extends ScenePaint {
  const _NonePaint();
}

class ColorPaint extends ScenePaint {
  final String hex;

  const ColorPaint(this.hex);
}

enum SceneLineCap { defaultCap, butt, round, square }

enum SceneLineJoin { defaultJoin, arcs, bevel, miter, miterClip, round }

/// `dash` de uma forma (§5.2): `[dashLength, gapLength]`.
class SceneDash {
  final double length;
  final double gap;

  const SceneDash(this.length, this.gap);
}

enum SceneTextAlign { left, center, right }

/// `rotate` de um nó (§5.1).
class SceneRotate {
  final double angle;
  final Offset origin;

  const SceneRotate({required this.angle, required this.origin});
}

/// Um item de `children[]` (§8, `BridgeChild`): nó, forma, uso de glifo ou
/// run de texto.
sealed class SceneChild {
  const SceneChild();
}

/// Um nó de grupo (`t: "g"`, §5.1).
class SceneNode extends SceneChild {
  final String? id;
  final String className;
  final String? color;
  final bool hidden;
  final SceneRotate? rotate;
  final Rect? bbox;
  final List<SceneChild> children;

  /// Só nó `staff` (§5.1, G04b); `null` nos demais e em `.vsb` anteriores.
  final StaffGeometry? staffGeometry;

  /// Só nota/acorde/pausa cross-staff: `id` da pauta em que o elemento é
  /// desenhado. `null` = a pauta ancestral.
  final String? staffRef;

  /// Só nó `measure` (§5.1, G11): `[x0, x1]`, a faixa em que o Verovio centra a
  /// pausa de compasso. `null` nos demais e em `.vsb` anteriores ao G11.
  final (double, double)? inner;

  const SceneNode({
    this.id,
    required this.className,
    this.color,
    required this.hidden,
    this.rotate,
    this.bbox,
    required this.children,
    this.staffGeometry,
    this.staffRef,
    this.inner,
  });
}

/// Campos de estilo comuns a todas as formas (§5.2): `fill`, `fillOpacity`,
/// `stroke`, `strokeWidth`, `strokeOpacity`, `lineCap`, `lineJoin`, `dash`.
///
/// `strokeWidth` é mantido cru (`null` quando ausente do JSON) porque o valor
/// efetivo padrão depende do tipo de forma — `1.0` para `p`/`r`/`e`, `sy` para
/// `u` (§5.3/§8) — e essa é uma decisão de pintura, fora do escopo deste
/// pacote (R02/R03).
sealed class SceneShape extends SceneChild {
  final ScenePaint fill;
  final double fillOpacity;
  final ScenePaint stroke;
  final double? strokeWidth;
  final double strokeOpacity;
  final SceneLineCap lineCap;
  final SceneLineJoin lineJoin;
  final SceneDash? dash;

  const SceneShape({
    required this.fill,
    required this.fillOpacity,
    required this.stroke,
    required this.strokeWidth,
    required this.strokeOpacity,
    required this.lineCap,
    required this.lineJoin,
    required this.dash,
  });
}

/// Forma de caminho (`t: "p"`, §5.2). `paths` são subpaths que compartilham o
/// mesmo preenchimento.
class ScenePath extends SceneShape {
  final List<BezierPath> paths;

  const ScenePath({
    required this.paths,
    required super.fill,
    required super.fillOpacity,
    required super.stroke,
    required super.strokeWidth,
    required super.strokeOpacity,
    required super.lineCap,
    required super.lineJoin,
    required super.dash,
  });
}

/// Retângulo (`t: "r"`, §5.2). `x`/`y` é o canto superior esquerdo.
class SceneRect extends SceneShape {
  final double x;
  final double y;
  final double w;
  final double h;
  final double rx;

  const SceneRect({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.rx,
    required super.fill,
    required super.fillOpacity,
    required super.stroke,
    required super.strokeWidth,
    required super.strokeOpacity,
    required super.lineCap,
    required super.lineJoin,
    required super.dash,
  });
}

/// Elipse (`t: "e"`, §5.2).
class SceneEllipse extends SceneShape {
  final double cx;
  final double cy;
  final double rx;
  final double ry;

  const SceneEllipse({
    required this.cx,
    required this.cy,
    required this.rx,
    required this.ry,
    required super.fill,
    required super.fillOpacity,
    required super.stroke,
    required super.strokeWidth,
    required super.strokeOpacity,
    required super.lineCap,
    required super.lineJoin,
    required super.dash,
  });
}

/// Uso de glifo (`t: "u"`, §5.3). `glyphId` é a chave em
/// `VsbDocument.glyphs`.
class SceneGlyphUse extends SceneShape {
  final String glyphId;
  final double x;
  final double y;
  final double sx;
  final double sy;

  const SceneGlyphUse({
    required this.glyphId,
    required this.x,
    required this.y,
    required this.sx,
    required this.sy,
    required super.fill,
    required super.fillOpacity,
    required super.stroke,
    required super.strokeWidth,
    required super.strokeOpacity,
    required super.lineCap,
    required super.lineJoin,
    required super.dash,
  });
}

/// Run de texto comum (`t: "t"`, §5.4).
class SceneText extends SceneChild {
  final String text;
  final double x;
  final double y;
  final double size;
  final SceneTextAlign align;
  final double letterSpacing;
  final bool bold;
  final bool italic;
  final String family;
  final String? color;

  const SceneText({
    required this.text,
    required this.x,
    required this.y,
    required this.size,
    required this.align,
    required this.letterSpacing,
    required this.bold,
    required this.italic,
    required this.family,
    this.color,
  });
}

/// Uma entrada de `timemap.json` (§2, formato herdado do `Toolkit`).
class TimemapEntry {
  final double? qstamp;
  final List<int>? qfrac;
  final double tstamp;
  final List<String> on;
  final List<String> off;
  final List<String> restsOn;
  final List<String> restsOff;
  final double? tempo;
  final String? measureOn;

  const TimemapEntry({
    this.qstamp,
    this.qfrac,
    required this.tstamp,
    required this.on,
    required this.off,
    required this.restsOn,
    required this.restsOff,
    this.tempo,
    this.measureOn,
  });
}
