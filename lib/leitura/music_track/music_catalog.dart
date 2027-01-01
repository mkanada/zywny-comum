// LP08: o catálogo das músicas do aluno (T18, "Leitura pela música"). Mede o que
// é novo, guarda um resumo por música (pelo resumo do conteúdo) e, na hora de
// tocar, refaz o plano de uma música só. Desde o LP24.8 mede só a convenção de
// cada pauta: a escolha de melodia e baixo do aluno (LP08, `MusicChoiceStore`)
// saiu com a tela dela.
//
// Decisões deste passo:
// - o catálogo recebe um `ScoreRenderer` (decisão do autor, opção A): o plano
//   precisa da numeração da rodada (LP04), que sai do documento renderizado
//   (`logicalMeasureNumbers`). `refresh` não renderiza: a recusa por numeração
//   usa o JSON da leitura transposta (`logicalMeasureNumbersOfBridge`, o mesmo
//   número, sem desenhar de novo); só `planOf` renderiza, uma música de cada vez;
// - as leituras são as do LP00 (os ids): a original com `{'xmlIdSeed': 1}`, a
//   transposta e o documento renderizado com `{'xmlIdSeed': 1, 'transpose': t}`,
//   e o `t` é o do resumo guardado, o mesmo que a medida usou;
// - o baixo é gerado pelas cifras (LM16): a leitura do original pede o MEI e o
//   `music.json` (`kMusicDerivationOption`), `musicBassOf` troca a pauta de fá, e
//   é o MEI derivado que se mede, se numera e se toca. A rodada leva o baixo, e
//   a quinta só na camada da quinta (`roundBytesOf(fifth:)`, LP23.9b). Música
//   sem cifra (ou lida onde o retrato não traz o MEI) não é recusada (LP23.2c):
//   a melodia serve, o original vai como está (a esquerda é do app) e a camada
//   do baixo fica fechada, com o motivo em `MusicSummary.bassBlock`;
// - LP24.4: as camadas de todas as notas (`all` e `original`) tocam o **arquivo
//   original** quando ele tem acompanhamento escrito (a pauta de fá com notas,
//   vista pela `MusicPiece` da leitura do original); sem ele, o MEI com a mão
//   esquerda em acordes, um por troca de cifra (`musicChordHandOf`). O plano
//   dessas camadas sai desse arquivo, não do MEI do baixo (cuja pauta de fá é
//   sempre o baixo gerado); o da `original`, da leitura **sem** `transpose`, para
//   os ids baterem com a rodada que desenha sem transpor (`planOf(layer:)`,
//   `roundBytesOf(layer:)`, `itemFileOf`). Sem o MEI (a Web) e sem
//   acompanhamento escrito, essas camadas recebem o original sem mão esquerda, e
//   a rodada as recusa com o motivo (`MusicItemRefusal.noWrittenAccompaniment`);
// - o erro de uma música (o leitor, o Verovio, o arquivo sumiu) vira um
//   `MusicSummary.error` guardado com a versão atual: não é refeito a cada
//   abertura da trilha (só muda com a versão ou com a escolha);
// - o catálogo é guardado numa chave só (`music_catalog`), e um JSON estragado é
//   catálogo vazio (mede tudo de novo), sem exceção.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:score_bridge/score_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zywny_comum/render/score_music_reader.dart';
import 'package:zywny_comum/render/score_renderer.dart';
import 'package:zywny_comum/render/verovio_gate.dart';
import 'package:zywny_diag/app_busy.dart';

import 'package:zywny_comum/leitura/course/score/lesson_score.dart';

import 'package:zywny_comum/leitura/music_reading/music_reading.dart';
import 'package:zywny_comum/leitura/music_reading/music_verovio_port.dart';

import 'package:zywny_comum/leitura/music_track/music_collection.dart';

import 'package:zywny_comum/leitura/music_track/music_item.dart';

import 'music_catalog_services.dart';

import 'package:zywny_comum/leitura/music_track/music_logical_measures.dart';

import 'package:zywny_comum/leitura/music_track/music_round.dart'
    show MusicRoundFile;

/// A chave, em `SharedPreferencesAsync`, do catálogo: uma lista de
/// `{"h": hash, "c": escolha, "s": resumo}`.
const kMusicCatalogKey = 'music_catalog';

/// Onde se guarda a medida de uma partitura avulsa (a da rotina: a que o professor
/// sobe e a que o aluno abre). Não é [kMusicCatalogKey]: o catálogo grava só as
/// músicas da coleção dele, e uma medida de uma música só na chave da coleção
/// apagaria as medidas de todas as outras.
const kLooseScoreCatalogKey = 'music_catalog_avulsa';

/// Quantas músicas medidas entre uma gravação parcial e outra (uma medida de
/// centenas de hinos não pode se perder se o app fechar no meio).
const _saveEvery = 20;

/// A escolha com que o catálogo mede (LP24.8: sempre a convenção de cada pauta, a
/// `MusicPartChoice()`), no formato de comparação que [_Stored] guarda: a medida
/// só vale se foi feita com esta escolha. É o JSON que a escolha da convenção
/// tinha antes, para as medidas guardadas continuarem válidas.
const _choiceKey = '{"m":[1,null],"b":[2,null]}';

/// O que se gera do original de uma música (lido uma vez por sessão): o baixo
/// das camadas 2 e 3 (LM16), a mão esquerda em acordes das camadas de todas as
/// notas quando não há acompanhamento escrito (LP24.4), e se há.
typedef _Derivation = ({MusicBassMei? bass, String? chordHand, bool written});

/// O que [original] (a leitura do arquivo original com `kMusicDerivationOption`)
/// dá para gerar.
_Derivation _derivationOf(SnapshotMusicVerovio original) => (
  bass: musicBassOf(original),
  chordHand: musicChordHandOf(original),
  written: musicHasWrittenAccompaniment(readMusic(original).piece),
);

/// Um resumo guardado e a escolha com que foi medido.
class _Stored {
  const _Stored(this.summary, this.choiceKey);

  final MusicSummary summary;
  final String choiceKey;

  Map<String, Object?> toJson() => {
    'h': summary.hash,
    'c': choiceKey,
    's': summary.toJson(),
  };

  /// Null se o item não é um resumo válido: é descartado, a música é medida de
  /// novo.
  static _Stored? tryParse(Object? json) {
    try {
      if (json is! Map<String, Object?>) return null;
      final choice = json['c'];
      final summary = json['s'];
      if (choice is! String || summary is! Map<String, Object?>) return null;
      return _Stored(MusicSummary.fromJson(summary), choice);
    } on Object {
      return null;
    }
  }
}

class MusicCatalog {
  MusicCatalog({
    required this.collection,
    required this.reader,
    required this.renderer,
    SharedPreferencesAsync? prefs,
    this.parallelism = 1,
    this.sidecars = const NoMusicSummaryOutbox(),
    this.keepAlive = const NoMusicMeasuring(),
    this.storeKey = kMusicCatalogKey,
    AppBusy? busy,
  }) : _prefs = prefs ?? SharedPreferencesAsync(),
       // Sem o contador do app (os testes montam o catálogo à mão) ninguém
       // espera pela medição; o app passa o seu em `musicCatalogForApp`.
       _busy = busy ?? AppBusy();

  final MusicCollection collection;

  /// Quantas músicas se medem ao mesmo tempo em `refresh`. As leituras do
  /// Verovio (isolates; o estado de ids dele é por fio) andam em paralelo, e o
  /// trabalho em Dart de uma música se sobrepõe ao nativo da seguinte. Com 1, uma
  /// por vez, como antes.
  final int parallelism;

  /// As medidas gravadas ao lado das músicas da pasta importada (Android), ou a
  /// versão que não faz nada onde não há.
  final MusicSummaryOutbox sidecars;

  /// Segura a medição viva com a tela desligada (Android).
  final MusicMeasuring keepAlive;

  /// A chave das medidas guardadas ([kMusicCatalogKey] na coleção;
  /// [kLooseScoreCatalogKey] numa partitura avulsa).
  final String storeKey;

  /// Os hashes medidos desde a última gravação ao lado das músicas.
  final Set<String> _dirty = {};

  /// O retrato do Verovio de cada leitura (o `ScoreMusicReader`).
  final ScoreMusicReader reader;

  /// O documento renderizado, só para a numeração do plano (`planOf`).
  final ScoreRenderer renderer;

  final SharedPreferencesAsync _prefs;

  /// O contador do trabalho do app: a medição conta nele (CT02).
  final AppBusy _busy;

  /// A medida em curso ([refresh]), ou `null`.
  Future<List<MusicSummary>>? _refreshing;

  /// Se a coleção mudou desde o começo da última medida ([collectionChanged]).
  bool _changed = false;

  /// Quantos catálogos medem agora, e a fila do Verovio de antes do primeiro.
  /// A fila é uma só no app: cada catálogo que guardasse e devolvesse o valor
  /// por conta própria, com duas medidas juntas (a tela inicial e "Minhas
  /// músicas"), deixaria a fila larga para sempre.
  static int _gateUsers = 0;
  static int _gateBefore = 1;

  static void _raiseGate(int lanes) {
    if (_gateUsers++ == 0) _gateBefore = verovioGate.parallelism;
    if (lanes > verovioGate.parallelism) verovioGate.parallelism = lanes;
  }

  static void _lowerGate() {
    if (--_gateUsers == 0) verovioGate.parallelism = _gateBefore;
  }

  /// O que está guardado, por hash; lido uma vez.
  Map<String, _Stored>? _stored;

  /// O que se gera de cada música (por hash), refeito uma vez por sessão.
  final Map<String, _Derivation> _derived = {};

  /// As entradas da coleção da última leitura, e os resumos na mesma ordem.
  List<MusicEntry> _entries = const [];
  List<MusicSummary> _summaries = const [];

  /// Os resumos da última medida, na ordem da coleção.
  List<MusicSummary> get summaries => _summaries;

  /// Avisa que a coleção ganhou ou perdeu arquivos: o próximo [refresh] não se contenta
  /// com a medida que está em curso, e as listas abertas ([changes]) medem de novo.
  /// [by] é quem mudou, para não medir duas vezes.
  void collectionChanged({Object? by}) {
    _changed = true;
    _changes.add(by);
  }

  /// Cada mudança da coleção, com quem a fez (`null`: ninguém que esteja ouvindo).
  Stream<Object?> get changes => _changes.stream;

  final _changes = StreamController<Object?>.broadcast();

  /// Lê a coleção e mede o que é novo: resumo que não está guardado, de outra
  /// versão, ou medido com outra escolha. Música que saiu da coleção sai do
  /// catálogo. [onProgress] é chamado a cada música medida, com (medidas até
  /// agora, total a medir).
  ///
  /// Uma medida por vez: quem chama enquanto outra corre recebe o resultado
  /// dela (e o seu [onProgress] não é chamado). Duas medidas juntas leriam cada
  /// música duas vezes e gravariam uma por cima da outra.
  Future<List<MusicSummary>> refresh({
    void Function(int done, int total)? onProgress,
  }) {
    final running = _refreshing;
    if (running != null) {
      // A medida em curso não vê o que entrou depois: mede de novo quando acabar.
      if (!_changed) return running;
      return running.then((_) => refresh(onProgress: onProgress));
    }
    _changed = false;
    final encerrar = _busy.begin('medição da coleção');
    final started = _refresh(onProgress).whenComplete(() {
      _refreshing = null;
      encerrar();
    });
    _refreshing = started;
    return started;
  }

  Future<List<MusicSummary>> _refresh(
    void Function(int done, int total)? onProgress,
  ) async {
    final stored = await _loadStored();
    await _mergeIncoming(stored);
    final entries = await collection.list();
    final slots = List<_Stored?>.filled(entries.length, null);
    final toMeasure = <({int index, MusicEntry entry})>[];
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final old = stored[entry.hash];
      // Resumo de erro não vale: o erro pode ter sido do leitor (uma biblioteca
      // velha, um aparelho sem memória) e não do arquivo; mede-se de novo.
      if (old != null &&
          old.summary.error == null &&
          old.summary.version == kMusicMeterVersion &&
          old.choiceKey == _choiceKey) {
        // O nome pode ter mudado; o resumo é o mesmo.
        slots[i] = _Stored(_named(old.summary, entry.name), _choiceKey);
      } else {
        toMeasure.add((index: i, entry: entry));
      }
    }

    var done = 0;
    var next = 0;
    Future<void> worker() async {
      while (next < toMeasure.length) {
        final item = toMeasure[next++];
        final summary = await _measure(item.entry);
        slots[item.index] = _Stored(summary, _choiceKey);
        _dirty.add(summary.hash);
        done++;
        onProgress?.call(done, toMeasure.length);
        unawaited(keepAlive.update(done, toMeasure.length));
        // Rastro no log de bug: mostra se a medição andou com a tela apagada.
        if (done % 10 == 0 || done == toMeasure.length) {
          debugPrint('[musica] medidas $done de ${toMeasure.length}');
        }
        if (done % _saveEvery == 0) {
          for (final s in slots.nonNulls) {
            stored[s.summary.hash] = s;
          }
          await _save(stored.values);
        }
      }
    }

    await _runLanes(worker, keepingAlive: toMeasure.length);
    await _markUnwritten(slots.nonNulls);

    // O que ficou é o que a coleção tem agora: o resto (músicas que saíram) sai.
    final current = slots.nonNulls.toList();
    _stored = {for (final s in current) s.summary.hash: s};
    _entries = entries;
    _summaries = [for (final s in current) s.summary];
    await _save(current);
    return _summaries;
  }

  /// O resumo de [hash] **sem medir nada**: o da última medida desta sessão ou, se
  /// o catálogo ainda não foi medido (a tela inicial, logo ao abrir o app), o que
  /// está guardado. Serve para dizer o nome da música da vez. Com o catálogo já
  /// medido, a música que saiu da coleção dá `null`.
  Future<MusicSummary?> summaryOfStored(String hash) async {
    final live = _summaryOf(hash);
    if (live != null) return live;
    if (_summaries.isNotEmpty) return null;
    return (await _loadStored())[hash]?.summary;
  }

  /// O plano de [hash] para tocar: lê de novo a transposta, com a escolha
  /// guardada, e a numeração da rodada pelo documento renderizado. `null` se a
  /// música sumiu, se o filtro 1 recusa, ou se a numeração não liga a peça.
  ///
  /// [layer] escolhe o arquivo (LP24.4): a melodia, o baixo e a quinta usam o MEI
  /// do baixo, como no LP23; `all`, o arquivo de todas as notas
  /// ([roundBytesOf] com `layer`), transposto; `original`, o mesmo arquivo lido
  /// e numerado **sem** `transpose`.
  Future<MusicSongPlan?> planOf(
    String hash, {
    MusicItemLayer layer = MusicItemLayer.melody,
  }) async {
    var summary = _summaryOf(hash);
    if (summary == null) {
      await refresh();
      summary = _summaryOf(hash);
    }
    if (summary == null || !summary.passes) return null;
    final entry = await entryOf(hash);
    if (entry == null) return null;
    final bytes = await collection.bytesOf(entry);
    if (bytes == null) return null;

    final derivation = await _derivationFor(hash, bytes, entry.name);
    final ({Uint8List bytes, String name}) file;
    if (_playsEverything(layer)) {
      file = _everyNoteFile(derivation, bytes, entry.name);
    } else {
      final bass = derivation.bass;
      file = bass == null
          ? (bytes: bytes, name: entry.name)
          : (
              bytes: _derivedBytes(bass.withFifth),
              name: musicDerivedName(entry.name),
            );
    }
    final transpose = layer == MusicItemLayer.original
        ? null
        : summary.transpose;
    final transposed = await read(file.bytes, file.name, {
      'xmlIdSeed': 1,
      'transpose': ?transpose,
    });
    final logicalOf = await _logicalOf(file.bytes, file.name, transpose);
    return musicSongPlan(source: transposed, logicalOf: logicalOf);
  }

  /// Os bytes da música [hash] (o MusicXML da rodada), ou `null` se sumiu.
  Future<Uint8List?> bytesOf(String hash) async {
    final entry = await entryOf(hash);
    return entry == null ? null : collection.bytesOf(entry);
  }

  /// Os bytes da rodada de [hash] no [level], ou `null` se a música sumiu: o MEI
  /// com o baixo gerado. Na trilha sem níveis (LP23.8) a chamada leva sempre
  /// `kMusicFreeLevel`, e então sai só o baixo, salvo com [fifth] (a rodada da
  /// camada da quinta, LP23.9b, precisa das notas de quinta). O corte por nível
  /// (`kMusicFifthFromLevel`, de 3 a 5) só vale para um nível de 3 a 5 passado
  /// aqui, que a trilha não passa.
  /// Sem baixo a gerar (sem cifra, LP23.2c), a rodada é o original: a melodia é
  /// do aluno e a esquerda, do app.
  ///
  /// Com [layer] `all` ou `original` (LP24.4), os bytes das camadas de todas as
  /// notas: o original, se tem acompanhamento escrito; senão o MEI com a mão
  /// esquerda em acordes (um por troca de cifra); sem os dois (a Web, ou a música
  /// sem cifra), o original, que a rodada recusa. O nome do arquivo é o de
  /// [itemFileOf].
  Future<Uint8List?> roundBytesOf(
    String hash,
    int level, {
    bool fifth = false,
    MusicItemLayer? layer,
  }) async {
    final entry = await entryOf(hash);
    if (entry == null) return null;
    final bytes = await collection.bytesOf(entry);
    if (bytes == null) return null;
    final derivation = await _derivationFor(hash, bytes, entry.name);
    if (layer != null && _playsEverything(layer)) {
      return _everyNoteFile(derivation, bytes, entry.name).bytes;
    }
    final bass = derivation.bass;
    if (bass == null) return bytes;
    final withFifth =
        fifth || (level >= kMusicFifthFromLevel && level <= kMusicLevels);
    return _derivedBytes(withFifth ? bass.withFifth : bass.bassOnly);
  }

  /// O arquivo da rodada da camada [layer] de [hash] (LP24): os bytes e o nome
  /// ([roundBytesOf] com `layer`), a transposição e o modo do resumo. A melodia
  /// leva o MEI só com o baixo, e a quinta o com a quinta (como no LP23); `null`
  /// se a música sumiu ou não foi medida.
  Future<MusicRoundFile?> itemFileOf(String hash, MusicItemLayer layer) async {
    final summary = await summaryOfStored(hash);
    final entry = await entryOf(hash);
    if (summary == null || entry == null) return null;
    final bytes = await collection.bytesOf(entry);
    if (bytes == null) return null;
    final derivation = await _derivationFor(hash, bytes, entry.name);
    final ({Uint8List bytes, String name}) file;
    if (_playsEverything(layer)) {
      file = _everyNoteFile(derivation, bytes, entry.name);
    } else {
      final bass = derivation.bass;
      file = bass == null
          ? (bytes: bytes, name: entry.name)
          : (
              bytes: _derivedBytes(
                layer == MusicItemLayer.fifth ? bass.withFifth : bass.bassOnly,
              ),
              name: musicDerivedName(entry.name),
            );
    }
    return (
      bytes: file.bytes,
      fileName: file.name,
      transpose: summary.transpose,
      minor: summary.minor,
    );
  }

  /// As camadas em que o aluno toca todas as notas (LP24).
  static bool _playsEverything(MusicItemLayer layer) =>
      layer == MusicItemLayer.all || layer == MusicItemLayer.original;

  /// O arquivo das camadas de todas as notas: o original com acompanhamento
  /// escrito; sem ele, a mão esquerda gerada pelas cifras; sem as cifras (ou sem o
  /// MEI, na Web), o original, que a rodada recusa.
  static ({Uint8List bytes, String name}) _everyNoteFile(
    _Derivation derivation,
    Uint8List bytes,
    String name,
  ) {
    final chordHand = derivation.chordHand;
    if (derivation.written || chordHand == null) {
      return (bytes: bytes, name: name);
    }
    return (bytes: _derivedBytes(chordHand), name: musicDerivedName(name));
  }

  /// O que se gera de [hash] (LM16 e LP24.4), lido do original uma vez por sessão.
  Future<_Derivation> _derivationFor(
    String hash,
    Uint8List bytes,
    String name,
  ) async {
    final cached = _derived[hash];
    if (cached != null) return cached;
    final original = await read(bytes, name, {
      'xmlIdSeed': 1,
      kMusicDerivationOption: true,
    });
    return _derived[hash] = _derivationOf(original);
  }

  static Uint8List _derivedBytes(String mei) =>
      Uint8List.fromList(utf8.encode(mei));

  /// Mede uma música: as duas leituras (a original, para o tom, e a transposta)
  /// e o resumo, com a convenção de cada pauta. Uma exceção vira o resumo de erro.
  Future<MusicSummary> _measure(MusicEntry entry) async {
    const choice = MusicPartChoice();
    final bytes = await collection.bytesOf(entry);
    if (bytes == null) {
      return MusicSummary.error(
        entry.name,
        entry.hash,
        'o arquivo sumiu da coleção',
      );
    }
    try {
      final original = await read(bytes, entry.name, {
        'xmlIdSeed': 1,
        kMusicDerivationOption: true,
      });
      final transpose = musicTranspositionOfMusic(original, choice: choice);
      final derivation = _derivationOf(original);
      _derived[entry.hash] = derivation;
      final bass = derivation.bass;
      // Sem baixo gerado (sem cifra, ou lido sem o MEI), mede-se o original: a
      // melodia serve, e a camada do baixo fica fechada (LP23.2c).
      final derived = bass == null ? bytes : _derivedBytes(bass.withFifth);
      final name = bass == null ? entry.name : musicDerivedName(entry.name);
      final transposed = await read(derived, name, {
        'xmlIdSeed': 1,
        'transpose': transpose.verovio,
      });
      var summary = musicSummaryOf(
        name: entry.name,
        hash: entry.hash,
        original: original,
        transposed: transposed,
        choice: choice,
        title: musicTitleOfMei(original.mei),
      );
      if (bass == null) summary = summary.withBassBlock(musicNoBassBlock);
      return await _numbered(summary, transposed);
    } on Object catch (error) {
      // O texto da tela é genérico; o motivo vai para o log (Reportar bug).
      debugPrint('[musica] não mediu ${entry.name}: $error');
      return MusicSummary.error(entry.name, entry.hash, '$error');
    }
  }

  /// A numeração da rodada (LP04) entra na medida: a música que o filtro 1 já
  /// recusou não precisa dela, e a que a numeração não liga (casas de 1.ª e 2.ª
  /// passagem, LP10) fica recusada com o motivo no resumo, e não tem plano. Sem
  /// isso a música sumia da trilha sem aviso. A conta é uma vez por música (o
  /// resumo fica guardado), não a cada abertura.
  Future<MusicSummary> _numbered(
    MusicSummary summary,
    MusicVerovio transposed,
  ) async {
    if (!summary.passes) return summary;
    // A numeração sai do retrato que já se leu (cena e timemap): sem desenhar a
    // música de novo, que era um quinto do tempo da medida.
    final logicalOf = logicalMeasureNumbersOfBridge(transposed.bridge());
    final refusal = musicNumberingRefusal(
      readMusic(transposed).piece,
      logicalOf,
    );
    if (refusal == null) return summary;
    return summary.withRejection(musicNumberingRejection(refusal));
  }

  /// Uma leitura do Verovio pelo leitor, já como `MusicVerovio`.
  Future<SnapshotMusicVerovio> read(
    Uint8List bytes,
    String name,
    Map<String, Object> options,
  ) async {
    final result = await reader.read(bytes, fileName: name, options: options);
    return SnapshotMusicVerovio.fromJson(result.json);
  }

  /// O número lógico (LP04) de cada compasso da cena, pelo documento renderizado
  /// com a mesma semente e transposição da leitura do plano. O layout é o do
  /// EX22 (`score_measures.dart`), para a numeração bater com a da rodada.
  Future<Map<String, int>> _logicalOf(
    Uint8List bytes,
    String name,
    String? transpose,
  ) async {
    final layout = lessonScoreLayout(kDefaultPaperWidthPx);
    final rendered = await renderer.render(
      ScoreRenderRequest(
        source: bytes,
        fileName: name,
        pageWidth: layout.pageWidth,
        pageHeight: layout.pageHeight,
        options: {...layout.options, 'xmlIdSeed': 1, 'transpose': ?transpose},
      ),
    );
    return logicalMeasureNumbers(ScoreTimeline(rendered.document));
  }

  /// O resumo de [hash] na última medida, ou null.
  MusicSummary? _summaryOf(String hash) {
    for (final summary in _summaries) {
      if (summary.hash == hash) return summary;
    }
    return null;
  }

  /// A entrada de [hash] na última leitura da coleção; se não está, relê a
  /// coleção uma vez.
  Future<MusicEntry?> entryOf(String hash) async {
    for (final entry in _entries) {
      if (entry.hash == hash) return entry;
    }
    _entries = await collection.list();
    for (final entry in _entries) {
      if (entry.hash == hash) return entry;
    }
    return null;
  }

  Future<Map<String, _Stored>> _loadStored() async {
    final cached = _stored;
    if (cached != null) return cached;
    final loaded = <String, _Stored>{};
    final text = await _prefs.getString(storeKey);
    if (text != null && text.isNotEmpty) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is List) {
          for (final item in decoded) {
            final stored = _Stored.tryParse(item);
            if (stored != null) loaded[stored.summary.hash] = stored;
          }
        }
      } on FormatException {
        // JSON estragado: catálogo vazio, mede tudo de novo.
        loaded.clear();
      }
    }
    return _stored = loaded;
  }

  Future<void> _save(Iterable<_Stored> items) async {
    await _prefs.setString(
      storeKey,
      jsonEncode([for (final item in items) item.toJson()]),
    );
    await _writeSidecars(items);
  }

  /// Roda os [parallelism] trabalhadores com a fila do Verovio aberta e, se há
  /// o que medir ([keepingAlive] > 0), o serviço que segura a medição viva com
  /// a tela desligada.
  Future<void> _runLanes(
    Future<void> Function() worker, {
    required int keepingAlive,
  }) async {
    final lanes = parallelism.clamp(1, 8);
    _raiseGate(lanes);
    if (keepingAlive > 0) {
      await keepAlive.askPermission();
      await keepAlive.update(0, keepingAlive);
    }
    try {
      await Future.wait([for (var i = 0; i < lanes; i++) worker()]);
    } finally {
      _lowerGate();
      if (keepingAlive > 0) await keepAlive.stop();
    }
  }

  /// Medida que veio das preferências e ainda não tem arquivo ao lado da música
  /// entra na próxima gravação.
  Future<void> _markUnwritten(Iterable<_Stored> items) async {
    final pending = await sidecars.unwritten();
    for (final s in items) {
      if (pending.contains(s.summary.hash)) _dirty.add(s.summary.hash);
    }
  }

  /// Grava ao lado das músicas da pasta importada as medidas feitas desde a
  /// última vez. Uma falha não atrapalha a medição.
  Future<void> _writeSidecars(Iterable<_Stored> items) async {
    if (_dirty.isEmpty) return;
    final dirty = {..._dirty};
    _dirty.clear();
    final texts = <String, String>{};
    for (final item in items) {
      final hash = item.summary.hash;
      // Resumo de erro não vale (é medido de novo), então não vira arquivo.
      if (dirty.contains(hash) && item.summary.error == null) {
        texts[hash] = jsonEncode(item.toJson());
      }
    }
    await sidecars.write(texts);
  }

  /// As medidas que a importação achou ao lado das músicas (de antes de os
  /// dados do app serem apagados) entram no catálogo no lugar do que falta ou
  /// não vale. Uma medida com outra escolha (LP08) é medida de novo, na convenção.
  Future<void> _mergeIncoming(Map<String, _Stored> stored) async {
    final incoming = await sidecars.takeIncoming();
    if (incoming.isEmpty) return;
    var merged = 0;
    for (final entry in incoming.entries) {
      _Stored? side;
      try {
        side = _Stored.tryParse(jsonDecode(entry.value));
      } on FormatException {
        side = null;
      }
      if (side == null ||
          side.summary.hash != entry.key ||
          side.summary.error != null ||
          side.summary.version != kMusicMeterVersion) {
        continue;
      }
      final old = stored[entry.key];
      final oldValid =
          old != null &&
          old.summary.error == null &&
          old.summary.version == kMusicMeterVersion;
      if (oldValid) continue;
      stored[entry.key] = side;
      merged++;
    }
    debugPrint('[musica] $merged medidas lidas ao lado das músicas');
  }

  /// O resumo com outro nome (o arquivo foi renomeado; o conteúdo é o mesmo).
  static MusicSummary _named(MusicSummary summary, String name) {
    if (summary.name == name) return summary;
    return MusicSummary.fromJson({...summary.toJson(), 'n': name});
  }
}
