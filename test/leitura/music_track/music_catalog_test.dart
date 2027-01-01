// LP08: o catálogo das músicas (T18). A medida passa pelo Verovio de verdade, com
// os fixtures do medidor (`fixtures/src/`), pelo leitor de teste
// (`_FixtureReader`) e pelo renderer de teste (`LibverovioRenderer`). Sem a
// `libverovio.so`, os testes que leem a música são pulados; os de JSON, não.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_song_plan.dart';
import 'package:zywny_comum/leitura/music_reading/music_summary.dart';
import 'package:zywny_comum/leitura/music_reading/music_toolkit.dart';
import 'package:zywny_comum/leitura/music_reading/music_verovio.dart';
import 'package:zywny_comum/leitura/music_track/music_catalog.dart';
import 'package:zywny_comum/leitura/music_track/music_collection_memory.dart';
import 'package:zywny_comum/leitura/music_track/music_hash.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/music_track/music_round.dart';
import 'package:zywny_comum/leitura/music_track/music_texts.dart';
import 'package:zywny_comum/render/score_music_reader.dart';
import 'package:zywny_comum/render/verovio_gate.dart';

import '../music_reading/music_support.dart';
import '../support/render_helper.dart';

/// O leitor de teste: abre os bytes no Verovio com as opções que o catálogo
/// pede (a semente de ids e a transposição) e devolve o retrato, como o leitor
/// nativo. O que não é MusicXML é recusado, como o leitor recusaria o
/// `quebrado`. [reads] conta as leituras (o catálogo não pode repetir as que o
/// guardado já tem).
class _FixtureReader implements ScoreMusicReader {
  int reads = 0;

  @override
  Future<MusicSnapshotResult> read(
    Uint8List source, {
    required String fileName,
    Map<String, Object> options = const {},
  }) async {
    reads++;
    final text = utf8.decode(source, allowMalformed: true);
    if (!text.contains('<score-partwise') && !text.contains('<mei')) {
      throw FormatException('não é MusicXML: $fileName');
    }
    final toolkit = openMusicToolkit();
    toolkit.resetOptions();
    final derive = options[kMusicDerivationOption] == true;
    final plain = {...options}..remove(kMusicDerivationOption);
    if (!toolkit.setOptions(jsonEncode(plain))) {
      throw StateError('opções recusadas para $fileName');
    }
    if (!toolkit.loadData(text)) {
      throw StateError('o Verovio não carregou $fileName');
    }
    final live = ToolkitMusicVerovio(toolkit);
    return MusicSnapshotResult(
      (derive ? musicSnapshotWithDerivation(live) : musicSnapshotOf(live))
          .toJson(),
    );
  }
}

/// O leitor da Web: o retrato volta sem o MEI e o `music.json`, mesmo com
/// `kMusicDerivationOption` (o worker ainda não tem `getMEI`).
class _WebReader extends _FixtureReader {
  @override
  Future<MusicSnapshotResult> read(
    Uint8List source, {
    required String fileName,
    Map<String, Object> options = const {},
  }) => super.read(
    source,
    fileName: fileName,
    options: {...options}..remove(kMusicDerivationOption),
  );
}

/// Um leitor que sempre falha, como o `.so` velho do Android (sem a função
/// que o leitor chama).
class _FailingReader implements ScoreMusicReader {
  @override
  Future<MusicSnapshotResult> read(
    Uint8List source, {
    required String fileName,
    Map<String, Object> options = const {},
  }) async => throw ArgumentError('símbolo não encontrado');
}

Uint8List _fixtureBytes(String name) =>
    File('$musicFixtures/src/$name.musicxml').readAsBytesSync();

/// A coleção dos testes: as partituras do medidor de `fixtures/src/`
/// (ode, menor, corte, e um arquivo que não é música).
MemoryMusicCollection _collection() => MemoryMusicCollection(
  files: {
    'ode.musicxml': _fixtureBytes('ode'),
    'menor.musicxml': _fixtureBytes('menor'),
    'corte.musicxml': _fixtureBytes('corte'),
    'quebrado.musicxml': Uint8List.fromList(utf8.encode('isto não é música')),
  },
);

final _odeHash = musicHash(_fixtureBytes('ode'));

/// A partitura sem as cifras (`<harmony>`): a entrada de um teste, não uma leitura
/// (quem lê as cifras, quando há, é o Verovio).
Uint8List _withoutHarmony(Uint8List bytes) => Uint8List.fromList(
  utf8.encode(
    utf8.decode(bytes).replaceAll(RegExp(r'<harmony>[\s\S]*?</harmony>'), ''),
  ),
);

MusicSummary _named(List<MusicSummary> list, String name) =>
    list.firstWhere((s) => s.name == name);

/// Compara os campos de dois resumos (o JSON não pode mudar nenhum).
void _expectSame(MusicSummary actual, MusicSummary expected) {
  expect(actual.hash, expected.hash);
  expect(actual.name, expected.name);
  expect(actual.title, expected.title);
  expect(actual.version, expected.version);
  expect(actual.error, expected.error);
  expect(actual.transpose, expected.transpose);
  expect(actual.tonicPc, expected.tonicPc);
  expect(actual.minor, expected.minor);
  expect(actual.meters, expected.meters);
  expect(actual.measures, expected.measures);
  expect(actual.rejections, equals(expected.rejections));
  expect(actual.sectionLevels, expected.sectionLevels);
  expect(actual.firstLevel, expected.firstLevel);
  expect(actual.wholeLevel, expected.wholeLevel);
  expect(actual.servedLevels, expected.servedLevels);
  expect(actual.lacks, equals(expected.lacks));
  expect(_linesOf(actual), _linesOf(expected));
}

List<List<int>> _linesOf(MusicSummary summary) => [
  for (final l in summary.lines)
    [l.staff, l.layer, l.attacks, l.lowMidi, l.highMidi],
];

/// Um resumo à mão, com cada campo preenchido, para o JSON sem o Verovio.
const _handmade = MusicSummary(
  hash: 'abc123',
  name: 'Hino 12.musicxml',
  title: 'Santo, Santo, Santo!',
  version: kMusicMeterVersion,
  transpose: '-2',
  tonicPc: 2,
  minor: true,
  meters: ['4/4', '3/4'],
  measures: 16,
  rejections: [],
  sectionLevels: [5, null, 3],
  firstLevel: 3,
  wholeLevel: null,
  servedLevels: [3, 4, 5],
  lacks: {
    1: ['share', 'ending'],
    2: ['runs'],
  },
  lines: [
    MusicLineInfo(staff: 1, layer: 1, attacks: 30, lowMidi: 60, highMidi: 74),
    MusicLineInfo(staff: 2, layer: 2, attacks: 28, lowMidi: 40, highMidi: 55),
  ],
);

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('o título da música', () {
    test('musicTitleOf: o título da partitura, ou o arquivo sem extensão', () {
      expect(musicTitleOf(_handmade), 'Santo, Santo, Santo!');
      final json = _handmade.toJson()..remove('ti');
      final noTitle = MusicSummary.fromJson(json);
      expect(noTitle.title, isNull);
      expect(musicTitleOf(noTitle), 'Hino 12');
    });

    test('summaryOfStored: o título da música da vez vem do guardado, sem '
        'medir nada (o cartão da tela inicial, numa sessão nova)', () async {
      final prefs = SharedPreferencesAsync();
      await prefs.setString(
        kMusicCatalogKey,
        jsonEncode([
          {'h': _handmade.hash, 'c': '{}', 's': _handmade.toJson()},
        ]),
      );
      final reader = _FixtureReader();
      final catalog = MusicCatalog(
        collection: _collection(),
        reader: reader,
        renderer: LibverovioRenderer(),
        prefs: prefs,
      );
      final summary = await catalog.summaryOfStored(_handmade.hash);
      expect(summary, isNotNull);
      expect(musicTitleOf(summary!), 'Santo, Santo, Santo!');
      expect(await catalog.summaryOfStored('outro'), isNull);
      expect(reader.reads, 0);
    });

    test(
      'a partitura avulsa (storeKey) não apaga as medidas da coleção',
      () async {
        final prefs = SharedPreferencesAsync();
        final colecao = jsonEncode([
          {'h': _handmade.hash, 'c': '{}', 's': _handmade.toJson()},
        ]);
        await prefs.setString(kMusicCatalogKey, colecao);
        final catalog = MusicCatalog(
          collection: MemoryMusicCollection(
            files: {'avulsa.musicxml': Uint8List.fromList(utf8.encode('x'))},
          ),
          reader: _FixtureReader(),
          renderer: LibverovioRenderer(),
          prefs: prefs,
          storeKey: kLooseScoreCatalogKey,
        );
        expect(await catalog.refresh(), hasLength(1));
        expect(await prefs.getString(kMusicCatalogKey), colecao);
        expect(await prefs.getString(kLooseScoreCatalogKey), isNotNull);
      },
    );

    test('musicTitleOfMei: o title do titleStmt, sem espaço sobrando', () {
      const mei =
          '<mei xmlns="http://www.music-encoding.org/ns/mei"><meiHead>'
          '<fileDesc><titleStmt><title>  SANTO,\n  SANTO!  </title></titleStmt>'
          '</fileDesc></meiHead><music/></mei>';
      expect(musicTitleOfMei(mei), 'SANTO, SANTO!');
      expect(
        musicTitleOfMei(
          '<mei><meiHead><fileDesc><titleStmt><title> </title></titleStmt>'
          '</fileDesc></meiHead></mei>',
        ),
        isNull,
      );
      expect(musicTitleOfMei(null), isNull);
      expect(musicTitleOfMei('<mei'), isNull);
    });
  });

  group('a medida com o Verovio', () {
    test('refresh em paralelo dá os mesmos resumos que um por vez', () async {
      Future<(List<MusicSummary>, List<(int, int)>)> run(int lanes) async {
        // Armazenamento limpo: o segundo refresh não pode reaproveitar o do
        // primeiro.
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();
        final catalog = MusicCatalog(
          collection: _collection(),
          reader: _FixtureReader(),
          renderer: LibverovioRenderer(),
          prefs: SharedPreferencesAsync(),
          parallelism: lanes,
        );
        final progress = <(int, int)>[];
        final list = await catalog.refresh(
          onProgress: (done, total) => progress.add((done, total)),
        );
        return (list, progress);
      }

      final (one, _) = await run(1);
      final (three, progress) = await run(3);
      expect(three.map((s) => s.name), one.map((s) => s.name));
      for (var i = 0; i < one.length; i++) {
        _expectSame(three[i], one[i]);
      }
      expect(progress, [for (var i = 1; i <= one.length; i++) (i, one.length)]);
    });

    test('música que entra durante a medida entra na lista', () async {
      final collection = MemoryMusicCollection();
      await collection.add('ode.musicxml', _fixtureBytes('ode'));
      final catalog = MusicCatalog(
        collection: collection,
        reader: _FixtureReader(),
        renderer: LibverovioRenderer(),
        prefs: SharedPreferencesAsync(),
      );

      // A primeira música chega a ser medida depois de a coleção já ter sido lida:
      // é aí que entra a segunda.
      Future<List<MusicSummary>>? second;
      final first = catalog.refresh(
        onProgress: (_, _) {
          second ??= () async {
            await collection.add('menor.musicxml', _fixtureBytes('menor'));
            catalog.collectionChanged();
            return catalog.refresh();
          }();
        },
      );
      expect(await first, hasLength(1));

      expect(await second, hasLength(2));
      await first;
    }, skip: musicVerovioSkip);

    test('refresh: ode, menor, corte e quebrado', () async {
      final reader = _FixtureReader();
      final renderer = LibverovioRenderer();
      final catalog = MusicCatalog(
        collection: _collection(),
        reader: reader,
        renderer: renderer,
        prefs: SharedPreferencesAsync(),
      );
      final progress = <(int, int)>[];
      final list = await catalog.refresh(
        onProgress: (done, total) => progress.add((done, total)),
      );

      expect(list.map((s) => s.name), [
        'corte.musicxml',
        'menor.musicxml',
        'ode.musicxml',
        'quebrado.musicxml',
      ]);
      expect(catalog.summaries, same(list));

      final ode = _named(list, 'ode.musicxml');
      expect(ode.passes, isTrue);
      expect(ode.transpose, '-2');
      expect(ode.firstLevel, 1);
      expect(ode.servesAt(1), isTrue);
      expect(ode.servesAt(5), isTrue);
      expect(ode.bassBlock, isNull, reason: 'a ode tem cifras: o baixo sai');

      // O título vem do Verovio (o `work-title` da partitura), não do arquivo.
      expect(ode.title, 'Ode à Alegria (ré maior, teste do medidor)');
      expect(musicTitleOf(ode), ode.title);

      final menor = _named(list, 'menor.musicxml');
      expect(menor.passes, isTrue);
      expect(menor.transpose, '5');
      expect(menor.minor, isTrue);
      expect(menor.firstLevel, 1);

      final corte = _named(list, 'corte.musicxml');
      expect(corte.passes, isTrue, reason: 'duas raras não tiram a música');
      expect(corte.rares, hasLength(2));

      final quebrado = _named(list, 'quebrado.musicxml');
      expect(quebrado.error, isNotNull);
      expect(quebrado.passes, isFalse);

      // Duas leituras por música lida (ode, menor, corte) e uma no quebrado,
      // que o leitor recusa na primeira.
      expect(reader.reads, 7);
      expect(progress, [(1, 4), (2, 4), (3, 4), (4, 4)]);
    });

    test('dois refresh ao mesmo tempo medem uma vez só', () async {
      final reader = _FixtureReader();
      final catalog = MusicCatalog(
        collection: _collection(),
        reader: reader,
        renderer: LibverovioRenderer(),
        parallelism: 2,
      );
      final gateBefore = verovioGate.parallelism;
      final both = await Future.wait([catalog.refresh(), catalog.refresh()]);
      expect(identical(both[0], both[1]), isTrue);
      final once = reader.reads;
      expect(verovioGate.parallelism, gateBefore);

      // A conta de uma medida só: a mesma coleção num catálogo novo.
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final alone = _FixtureReader();
      await MusicCatalog(
        collection: _collection(),
        reader: alone,
        renderer: LibverovioRenderer(),
      ).refresh();
      expect(once, alone.reads);

      // Terminada a medida, outra pode começar (e lê do guardado).
      await catalog.refresh();
    }, skip: musicVerovioSkip);

    test('o segundo refresh não lê nada: o resumo veio do guardado', () async {
      final prefs = SharedPreferencesAsync();
      final reader = _FixtureReader();
      final first = await MusicCatalog(
        collection: _collection(),
        reader: reader,
        renderer: LibverovioRenderer(),
        prefs: prefs,
      ).refresh();
      final before = reader.reads;

      final second = await MusicCatalog(
        collection: _collection(),
        reader: reader,
        renderer: LibverovioRenderer(),
        prefs: prefs,
      ).refresh();

      // Só o `quebrado` (resumo de erro) é medido de novo: o erro pode ter sido
      // do leitor, não do arquivo; o leitor o recusa na primeira leitura.
      expect(reader.reads - before, 1);
      expect(second.length, first.length);
      for (var i = 0; i < first.length; i++) {
        _expectSame(second[i], first[i]);
      }
    });

    test(
      'um resumo de erro é medido de novo e o erro some se o leitor passa',
      () async {
        final prefs = SharedPreferencesAsync();
        final bytes = _fixtureBytes('ode');
        final failing = _FailingReader();
        final collection = MemoryMusicCollection(
          files: {'ode.musicxml': bytes},
        );
        final first = await MusicCatalog(
          collection: collection,
          reader: failing,
          renderer: LibverovioRenderer(),
          prefs: prefs,
        ).refresh();
        expect(first.single.error, isNotNull);

        final second = await MusicCatalog(
          collection: collection,
          reader: _FixtureReader(),
          renderer: LibverovioRenderer(),
          prefs: prefs,
        ).refresh();
        expect(second.single.error, isNull);
        expect(second.single.passes, isTrue);
      },
    );

    test('um resumo de outra versão é medido de novo', () async {
      final prefs = SharedPreferencesAsync();
      final reader = _FixtureReader();
      await MusicCatalog(
        collection: _collection(),
        reader: reader,
        renderer: LibverovioRenderer(),
        prefs: prefs,
      ).refresh();

      // O guardado, com a versão 0 em cada resumo (escrito à mão).
      final text = (await prefs.getString(kMusicCatalogKey))!;
      final edited = [
        for (final item in jsonDecode(text) as List)
          {
            ...item as Map<String, Object?>,
            's': {...(item['s'] as Map<String, Object?>), 'v': 0},
          },
      ];
      await prefs.setString(kMusicCatalogKey, jsonEncode(edited));

      final before = reader.reads;
      final list = await MusicCatalog(
        collection: _collection(),
        reader: reader,
        renderer: LibverovioRenderer(),
        prefs: prefs,
      ).refresh();

      // Tudo de novo: ode, menor e corte (duas leituras cada) e o quebrado (uma).
      expect(reader.reads - before, 7);
      expect(list.every((s) => s.version == kMusicMeterVersion), isTrue);
    });

    test('JSON estragado no guardado: catálogo vazio, mede tudo', () async {
      final prefs = SharedPreferencesAsync();
      await prefs.setString(kMusicCatalogKey, 'isto não é json [');
      final reader = _FixtureReader();
      final list = await MusicCatalog(
        collection: _collection(),
        reader: reader,
        renderer: LibverovioRenderer(),
        prefs: prefs,
      ).refresh();
      expect(list, hasLength(4));
      expect(reader.reads, 7);
    });

    test('o resumo guardado volta igual, campo a campo', () async {
      final prefs = SharedPreferencesAsync();
      final first = await MusicCatalog(
        collection: _collection(),
        reader: _FixtureReader(),
        renderer: LibverovioRenderer(),
        prefs: prefs,
      ).refresh();

      // Um catálogo novo, sem leitura, lê o JSON de volta.
      final reread = await MusicCatalog(
        collection: _collection(),
        reader: _FixtureReader(),
        renderer: LibverovioRenderer(),
        prefs: prefs,
      ).refresh();
      for (var i = 0; i < first.length; i++) {
        _expectSame(reread[i], first[i]);
      }
    });

    test('planOf: a ode tem o trecho do aluno no nível 5', () async {
      final renderer = LibverovioRenderer();
      final catalog = MusicCatalog(
        collection: _collection(),
        reader: _FixtureReader(),
        renderer: renderer,
        prefs: SharedPreferencesAsync(),
      );
      await catalog.refresh();
      // A medida também numera (LP10: a casa se recusa na medida, uma vez por
      // música); aqui se conta só o que o planOf renderiza.
      renderer.renders = 0;

      final plan = await catalog.planOf(_odeHash);
      expect(plan, isNotNull);
      expect(plan!.studentIdsOf(0, 5), isNotEmpty);
      expect(
        renderer.renders,
        1,
        reason: 'a numeração sai de uma renderização',
      );

      // A música com duas raras também tem plano; a que não existe, não.
      expect(
        await catalog.planOf(musicHash(_fixtureBytes('corte'))),
        isNotNull,
      );
      expect(await catalog.planOf('0' * 40), isNull);
    });
  }, skip: musicVerovioSkip);

  group('as medidas ao lado das músicas (Android)', () {});

  group('o JSON e as escolhas (sem o Verovio)', () {
    test('MusicSummary: JSON vai e volta, campo a campo', () {
      final back = MusicSummary.fromJson(
        jsonDecode(jsonEncode(_handmade.toJson())) as Map<String, Object?>,
      );
      _expectSame(back, _handmade);
      expect(back.servesAt(3), isTrue);
      expect(back.servesAt(2), isFalse);
    });

    test('MusicSummary com corte: a regra e o detalhe voltam', () {
      const refused = MusicSummary(
        hash: 'def456',
        name: 'corte.musicxml',
        version: kMusicMeterVersion,
        transpose: '0',
        tonicPc: 0,
        minor: false,
        meters: ['6/8'],
        measures: 8,
        rejections: [(rule: 'meter', detail: '6/8')],
        sectionLevels: [],
        servedLevels: [],
        lacks: {},
        lines: [],
      );
      final back = MusicSummary.fromJson(
        jsonDecode(jsonEncode(refused.toJson())) as Map<String, Object?>,
      );
      _expectSame(back, refused);
      expect(back.passes, isFalse);
    });

    test('MusicSummary.error: JSON vai e volta, e não passa', () {
      final failed = MusicSummary.error(
        'x.musicxml',
        'h1',
        'o Verovio recusou',
      );
      final back = MusicSummary.fromJson(
        jsonDecode(jsonEncode(failed.toJson())) as Map<String, Object?>,
      );
      _expectSame(back, failed);
      expect(back.error, 'o Verovio recusou');
      expect(back.passes, isFalse);
    });

    test('JSON sem versão lê como versão 0 (manda medir de novo)', () {
      final json = _handmade.toJson()..remove('v');
      final back = MusicSummary.fromJson(json);
      expect(back.version, 0);
      expect(back.version, isNot(kMusicMeterVersion));
    });
  });

  group('sem cifras (LP23.2c)', () {
    test(
      'MusicSummary.withBassBlock: o motivo vai e volta, e a música passa',
      () {
        final closed = _handmade.withBassBlock(musicNoBassBlock);
        expect(closed.passes, isTrue);
        expect(closed.bassBlock, musicNoBassBlock);
        expect(_handmade.bassBlock, isNull);

        final back = MusicSummary.fromJson(closed.toJson());
        expect(back.bassBlock, musicNoBassBlock);
        expect(back.passes, isTrue);
        expect(back.servedLevels, _handmade.servedLevels);
      },
    );

    test(
      'a música sem cifras entra no modo livre; a camada do baixo fica fechada',
      skip: musicVerovioSkip,
      () async {
        final catalog = MusicCatalog(
          collection: MemoryMusicCollection(
            files: {
              'sem-cifras.musicxml': _withoutHarmony(_fixtureBytes('ode')),
            },
          ),
          reader: _FixtureReader(),
          renderer: LibverovioRenderer(),
          prefs: SharedPreferencesAsync(),
        );
        final list = await catalog.refresh();
        expect(list, hasLength(1));
        final song = list.single;

        // Sem recusa: a melodia serve no nível livre. Só o baixo fica fechado,
        // com o motivo que o LP23.9 vai mostrar.
        expect(song.error, isNull);
        expect(song.rejections, isEmpty);
        expect(song.passes, isTrue);
        expect(song.servesAt(kMusicFreeLevel), isTrue);
        expect(song.bassBlock, musicNoBassBlock);

        // A rodada e o plano da melodia existem (o original, com a esquerda do
        // app), mesmo sem o baixo gerado.
        expect(
          await catalog.roundBytesOf(song.hash, kMusicFreeLevel),
          isNotNull,
        );
        final plan = await catalog.planOf(song.hash);
        expect(plan, isNotNull);
        expect(plan!.studentIdsOf(0, kMusicFreeLevel), isNotEmpty);

        // O motivo sobrevive ao guardado: o segundo refresh não lê nada.
        final reader = _FixtureReader();
        final again = await MusicCatalog(
          collection: MemoryMusicCollection(
            files: {
              'sem-cifras.musicxml': _withoutHarmony(_fixtureBytes('ode')),
            },
          ),
          reader: reader,
          renderer: LibverovioRenderer(),
          prefs: SharedPreferencesAsync(),
        ).refresh();
        expect(reader.reads, 0);
        expect(again.single.bassBlock, musicNoBassBlock);
      },
    );
  });

  group('LP24.4: as camadas de todas as notas', () {
    MusicCatalog catalogOf(
      Map<String, Uint8List> files, {
      ScoreMusicReader? reader,
    }) => MusicCatalog(
      collection: MemoryMusicCollection(files: files),
      reader: reader ?? _FixtureReader(),
      renderer: LibverovioRenderer(),
      prefs: SharedPreferencesAsync(),
    );

    test('a versão do medidor subiu (o resumo guarda o acompanhamento '
        'escrito) e o campo vai e volta no JSON', () {
      expect(kMusicMeterVersion, 16);
      final written = MusicSummary.fromJson({
        ..._handmade.toJson(),
        'wa': true,
      });
      expect(written.hasWrittenAccompaniment, isTrue);
      expect(
        MusicSummary.fromJson(written.toJson()).hasWrittenAccompaniment,
        isTrue,
      );
      expect(_handmade.hasWrittenAccompaniment, isFalse);
      expect(_handmade.toJson().containsKey('wa'), isFalse);
      expect(
        written.withBassBlock(musicNoBassBlock).hasWrittenAccompaniment,
        isTrue,
      );
    });

    test(
      'com acompanhamento escrito (a Ode): os bytes são os do original, e o '
      'plano da original é o da leitura sem transpor',
      skip: musicVerovioSkip,
      () async {
        final catalog = catalogOf({'ode.musicxml': _fixtureBytes('ode')});
        final song = (await catalog.refresh()).single;
        expect(song.hasWrittenAccompaniment, isTrue);
        expect(musicItemLayersOf(song), MusicItemLayer.values);
        for (final layer in [MusicItemLayer.all, MusicItemLayer.original]) {
          expect(
            await catalog.roundBytesOf(
              song.hash,
              kMusicFreeLevel,
              layer: layer,
            ),
            _fixtureBytes('ode'),
          );
        }
        final all = (await catalog.planOf(
          song.hash,
          layer: MusicItemLayer.all,
        ))!;
        final original = (await catalog.planOf(
          song.hash,
          layer: MusicItemLayer.original,
        ))!;
        expect(musicHasWrittenAccompaniment(all.piece), isTrue);
        // O mesmo arquivo, os mesmos ids; a original soa no tom escrito (a Ode
        // está em ré: a medida a leva 2 semitons abaixo).
        expect(
          [for (final n in original.piece.notes) n.id],
          [for (final n in all.piece.notes) n.id],
        );
        expect(
          original.piece.notes.first.midi! - all.piece.notes.first.midi!,
          -int.parse(song.transpose),
        );
        expect(original.sections.length, all.sections.length);
      },
    );

    test(
      'só melodia e cifras: o MEI com os acordes; sem cifras nem '
      'acompanhamento, o filtro 1 recusa a música (sem baixo)',
      skip: musicVerovioSkip,
      () async {
        final catalog = catalogOf({
          'folha.musicxml': _fixtureBytes('folha'),
          'nua.musicxml': _withoutHarmony(_fixtureBytes('folha')),
        });
        final list = await catalog.refresh();
        final folha = _named(list, 'folha.musicxml');
        final nua = _named(list, 'nua.musicxml');

        expect(folha.hasWrittenAccompaniment, isFalse);
        expect(musicItemLayersOf(folha), MusicItemLayer.values);
        final file = (await catalog.itemFileOf(
          folha.hash,
          MusicItemLayer.all,
        ))!;
        expect(file.fileName, 'folha.mei');
        expect(
          await catalog.roundBytesOf(
            folha.hash,
            kMusicFreeLevel,
            layer: MusicItemLayer.original,
          ),
          file.bytes,
        );
        final plan = (await catalog.planOf(
          folha.hash,
          layer: MusicItemLayer.all,
        ))!;
        expect(musicHasWrittenAccompaniment(plan.piece), isTrue);

        expect(nua.hasWrittenAccompaniment, isFalse);
        // Sem cifras e sem acompanhamento escrito não há mão esquerda nenhuma: a
        // música tem só a camada da melodia, e ela toca.
        expect(nua.error, isNull);
        expect(nua.passes, isTrue);
        expect(nua.bassBlock, musicNoBassBlock);
        expect(musicItemLayersOf(nua), [MusicItemLayer.melody]);
        final melody = (await catalog.planOf(nua.hash))!;
        expect(melody.sectionsFor(kMusicFreeLevel), isNotEmpty);
        expect(melody.studentIdsOf(0, kMusicFreeLevel), isNotEmpty);
      },
    );

    test(
      'sem o MEI do Verovio (a Web): a folha de melodia e cifras não ganha mão '
      'esquerda (nem o baixo), mas a melodia toca; a música '
      'com acompanhamento escrito toca o original',
      skip: musicVerovioSkip,
      () async {
        final catalog = catalogOf({
          'folha.musicxml': _fixtureBytes('folha'),
          'ode.musicxml': _fixtureBytes('ode'),
        }, reader: _WebReader());
        final list = await catalog.refresh();
        final folha = _named(list, 'folha.musicxml');
        expect(folha.error, isNull);
        expect(folha.bassBlock, musicNoBassBlock);
        expect(folha.passes, isTrue);
        expect(musicItemLayersOf(folha), [MusicItemLayer.melody]);
        final everything = (await catalog.planOf(
          folha.hash,
          layer: MusicItemLayer.all,
        ))!;
        expect(
          musicHasWrittenAccompaniment(everything.piece),
          isFalse,
          reason: 'a rodada de todas as notas a recusa',
        );
        expect(
          MusicItemRefusal.noWrittenAccompaniment.text,
          contains('ainda não as lê'),
        );

        final ode = _named(list, 'ode.musicxml');
        expect(ode.hasWrittenAccompaniment, isTrue);
        expect(musicItemLayersOf(ode), [
          MusicItemLayer.melody,
          MusicItemLayer.all,
          MusicItemLayer.original,
        ]);
        final file = (await catalog.itemFileOf(ode.hash, MusicItemLayer.all))!;
        expect(file.fileName, 'ode.musicxml');
        final plan = (await catalog.planOf(
          ode.hash,
          layer: MusicItemLayer.all,
        ))!;
        expect(
          musicRound(
            plan: plan,
            file: file,
            item: const MusicItem(
              layer: MusicItemLayer.all,
              section: 0,
              stage: MusicStage.notes,
            ),
          ),
          isA<MusicItemRoundReady>(),
        );
      },
    );
  });

  group('casas de 1.ª e 2.ª passagem (LP10)', () {
    test(
      'a música com casas é recusada com o motivo, e não tem plano',
      skip: musicVerovioSkip,
      () async {
        final catalog = MusicCatalog(
          collection: MemoryMusicCollection(
            files: {'casas.musicxml': _fixtureBytes('casas')},
          ),
          reader: _FixtureReader(),
          renderer: LibverovioRenderer(),
          prefs: SharedPreferencesAsync(),
        );
        final list = await catalog.refresh();
        expect(list, hasLength(1));
        final casas = list.single;

        // O filtro 1 passa (a música é boa), mas a numeração não liga a peça:
        // a recusa fica no resumo com o motivo para a tela.
        expect(casas.error, isNull);
        expect(casas.passes, isFalse);
        expect(casas.servesAt(5), isFalse);
        expect(casas.rejections.map((r) => r.rule), ['casas']);
        expect(
          casas.rejections.single.detail,
          'tem casas de 1.ª e 2.ª passagem; ainda não dá para numerar',
        );

        // Sem plano, e sem ler a música de novo para a rodada.
        expect(await catalog.planOf(casas.hash), isNull);

        // O motivo sobrevive ao guardado: o segundo refresh não mede de novo.
        final reader = _FixtureReader();
        final again = await MusicCatalog(
          collection: MemoryMusicCollection(
            files: {'casas.musicxml': _fixtureBytes('casas')},
          ),
          reader: reader,
          renderer: LibverovioRenderer(),
          prefs: SharedPreferencesAsync(),
        ).refresh();
        expect(reader.reads, 0);
        expect(again.single.rejections.map((r) => r.rule), ['casas']);
      },
    );

    test('withRejection acrescenta a recusa e não mexe no resto', () {
      final refused = _handmade.withRejection(
        musicNumberingRejection(MusicNumberingRefusal.salto),
      );
      expect(refused.passes, isFalse);
      expect(refused.rejections.map((r) => r.rule), ['numeracao']);
      expect(refused.firstLevel, _handmade.firstLevel);
      expect(refused.lines.length, _handmade.lines.length);
      expect(refused.transpose, _handmade.transpose);
    });
  });
}
