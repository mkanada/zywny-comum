// LP24.6: a tela da música (`music_song_screen.dart`): a lista camada → trecho →
// etapa e a linha de "Minhas músicas" que a abre. Quase tudo sem o Verovio: o
// formato da música (`shapeOf`) e a abertura da etapa (`openItem`) entram por
// parâmetro, e as etapas feitas vão a prefs em memória. Dois testes leem uma
// música escrita no teste (MEI) pelo Verovio de verdade (`musicVerovioSkip`).
import 'package:flutter/material.dart';
import 'package:flutter_midi_command/flutter_midi_command.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/course/ui/course_flow.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_summary.dart';
import 'package:zywny_comum/leitura/music_track/music_catalog.dart';
import 'package:zywny_comum/leitura/music_track/music_collection_memory.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/music_track/music_track_state.dart';
import 'package:zywny_comum/leitura/music_track/music_song_screen.dart';
import 'package:zywny_comum/leitura/music_track/music_layers_progress.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_time_sink.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_midi/midi_device_manager.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../music_reading/music_support.dart';
import '../support/practice_fakes.dart';
import '../support/render_helper.dart';
import '../support/exercise_screen_support.dart';
import 'support/fixture_reader.dart';
import 'support/mei_catalog.dart';
import '../support/sementes_de_teste.dart';

/// Uma semínima de letra [pname] (oitava 4).
String _note(String id, String pname) =>
    '<note xml:id="$id" dur="4" oct="4" pname="$pname"/>';

/// Uma música de quatro compassos, com a pauta de fá escrita e sem cifras.
final _song = meiOfStaves(
  [
    for (var m = 0; m < 4; m++)
      [
        for (final (i, p) in ['c', 'd', 'e', 'f'].indexed) _note('n$m$i', p),
      ].join(),
  ],
  [
    for (var i = 0; i < 4; i++)
      '<note xml:id="bass$i" dur="1" oct="2" pname="c"/>',
  ],
);

CourseScreenDeps _deps() {
  final device = MidiDevice(
    'id-1',
    'Teclado Falso',
    MidiDeviceType.serial,
    false,
  );
  final fake = FakeMidiCommand()..list = [device];
  final devices = MidiDeviceManager(
    midi: fake,
    prefs: SharedPreferencesAsync(),
  );
  return CourseScreenDeps(
    timeSink: const NoExerciseTimeSink(),
    seeds: SementesDeTeste(7),
    clock: SystemClock(),
    settings: SettingsCubit(),
    deviceManager: devices,
    midiInput: FakeMidiInput(),
    ensureEngine: () async => FakeSoundEngine(),
    rendererFactory: () => LibverovioRenderer(),
  );
}

/// Um resumo à mão: [chords] diz se a música tem cifras (o baixo, a quinta e
/// "todas as notas"), [transpose] a transposição (a camada do tom original).
MusicSummary _summary({
  bool chords = true,
  String transpose = '2',
  bool accompaniment = false,
}) => MusicSummary(
  hash: 'h1',
  name: 'h1.musicxml',
  title: 'Santo, Santo!',
  version: kMusicMeterVersion,
  transpose: transpose,
  tonicPc: 0,
  minor: false,
  meters: const ['4/4'],
  measures: 16,
  rejections: const [],
  sectionLevels: const [kMusicFreeLevel, kMusicFreeLevel],
  servedLevels: const [kMusicFreeLevel],
  lacks: const {},
  lines: const [],
  bassBlock: chords ? null : 'sem cifras',
  hasWrittenAccompaniment: accompaniment,
);

/// Dois trechos (compassos 1 a 8 e 9 a 16) e a música inteira.
const MusicSongShape _shape = (
  sections: [(from: 1, to: 8), (from: 9, to: 16)],
  hasWhole: true,
);

MusicCatalog _emptyCatalog() => MusicCatalog(
  collection: MemoryMusicCollection(),
  reader: FixtureReader(),
  renderer: LibverovioRenderer(),
);

/// A tela de [summary] com as etapas feitas [done]; as etapas que o aluno abre
/// vão para [opened], e cada abertura devolve [refusal].
Future<void> _pump(
  WidgetTester tester, {
  MusicSummary? summary,
  Set<MusicItem> done = const {},
  List<MusicItem>? opened,
  String? refusal,
}) async {
  final song = summary ?? _summary();
  final store = MusicTrackStore();
  var state = const MusicTrackState();
  for (final item in done) {
    state = state.markDone(song.hash, item);
  }
  await tester.runAsync(() => store.save(state));
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MusicSongScreen(
        catalog: _emptyCatalog(),
        summary: song,
        deps: _deps(),
        store: MusicLayersStore(),
        itemsStore: store,
        shapeOf: () async => _shape,
        openItem: (context, item) async {
          opened?.add(item);
          return refusal;
        },
      ),
    ),
  );
  await _settle(tester, () => find.text('Melodia').evaluate().isNotEmpty);
}

Future<void> _settle(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 300 && !ready(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  await tester.pump();
}

const _melody0 = 'Trecho 1 · compassos 1 a 8';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    MusicTrackStore.debugReset();
  });

  testWidgets('com cifras e transposta: as cinco camadas, na ordem', (
    tester,
  ) async {
    await _pump(tester);
    final names = [
      'Melodia',
      'Melodia + baixo',
      'Melodia + baixo + quinta',
      'Todas as notas',
      'Todas as notas, no tom original',
    ];
    for (final name in names) {
      expect(find.text(name), findsOneWidget);
    }
    final tops = [for (final n in names) tester.getTopLeft(find.text(n)).dy];
    expect(tops, [...tops]..sort());
    // 5 camadas × (2 trechos + a inteira) × 6 etapas.
    expect(find.text('0 de 5 camadas · 0 de 90 etapas'), findsOneWidget);
  });

  testWidgets(
    'a camada e o trecho têm o próprio Material: o fundo não vai para '
    'o do Scaffold, que a deixava por cima do cabeçalho ao rolar',
    (tester) async {
      await _pump(tester);
      for (final key in const [
        ValueKey('camada-melody'),
        ValueKey('trecho-melody-0'),
      ]) {
        final tile = tester.widget<ListTile>(find.byKey(key));
        expect(tile.tileColor, isNull);
        final material =
            find
                    .ancestor(
                      of: find.byKey(key),
                      matching: find.byType(Material),
                    )
                    .evaluate()
                    .first
                    .widget
                as Material;
        expect(material.color, ZClassicPalette.surface);
        expect(material.clipBehavior, Clip.antiAlias);
      }
    },
  );

  testWidgets('sem cifras e sem acompanhamento escrito, só a melodia', (
    tester,
  ) async {
    await _pump(tester, summary: _summary(chords: false));
    expect(find.text('Melodia'), findsOneWidget);
    expect(find.text('Melodia + baixo'), findsNothing);
    expect(find.text('Melodia + baixo + quinta'), findsNothing);
    expect(find.text('Todas as notas'), findsNothing);
    expect(find.text('Todas as notas, no tom original'), findsNothing);
  });

  testWidgets('sem cifras, com acompanhamento escrito e sem transposição: a '
      'melodia e todas as notas, sem o tom original', (tester) async {
    await _pump(
      tester,
      summary: _summary(chords: false, transpose: '0', accompaniment: true),
    );
    expect(find.text('Melodia'), findsOneWidget);
    expect(find.text('Todas as notas'), findsOneWidget);
    expect(find.text('Melodia + baixo'), findsNothing);
    expect(find.text('Todas as notas, no tom original'), findsNothing);
  });

  testWidgets('a primeira camada vem aberta; tocar nela recolhe e expande, sem '
      'abrir exercício', (tester) async {
    final opened = <MusicItem>[];
    await _pump(tester, opened: opened);
    expect(find.text(_melody0), findsOneWidget);
    expect(find.text('Trecho 2 · compassos 9 a 16'), findsOneWidget);
    expect(find.text('A música inteira'), findsOneWidget);

    await tester.tap(find.text('Melodia'));
    await tester.pump();
    expect(find.text(_melody0), findsNothing);
    expect(opened, isEmpty);

    await tester.tap(find.text('Melodia + baixo'));
    await tester.pump();
    expect(find.text(_melody0), findsOneWidget);
    expect(opened, isEmpty);
  });

  testWidgets('tocar num trecho mostra as etapas; tocar numa etapa abre aquela '
      'etapa', (tester) async {
    final opened = <MusicItem>[];
    await _pump(tester, opened: opened);
    expect(find.text('75%'), findsNothing);
    await tester.tap(find.text('Trecho 2 · compassos 9 a 16'));
    await tester.pump();
    for (final stage in ['só notas', '50%', '75%', '90%', '100%']) {
      expect(find.text(stage), findsOneWidget);
    }
    expect(opened, isEmpty);

    await tester.tap(find.text('75%'));
    await _settle(tester, () => opened.isNotEmpty);
    expect(opened, [
      const MusicItem(
        layer: MusicItemLayer.melody,
        section: 1,
        stage: MusicStage.s75,
      ),
    ]);

    // A música inteira de outra camada.
    await tester.tap(find.text('Todas as notas'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('trecho-all-inteira')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('etapa-all/inteira/notes')));
    await _settle(tester, () => opened.length > 1);
    expect(
      opened.last,
      const MusicItem(layer: MusicItemLayer.all, stage: MusicStage.notes),
    );
  });

  testWidgets('a etapa feita aparece com ✔, nos pontos e na conta, e se abre '
      'de novo', (tester) async {
    final opened = <MusicItem>[];
    const item = MusicItem(
      layer: MusicItemLayer.melody,
      section: 0,
      stage: MusicStage.notes,
    );
    await _pump(tester, done: {item}, opened: opened);
    expect(find.text('0 de 5 camadas · 1 de 90 etapas'), findsOneWidget);
    expect(find.text('1 de 18 etapas'), findsOneWidget);
    expect(find.text('✔ · · · · ·'), findsOneWidget);

    await tester.tap(find.text(_melody0));
    await tester.pump();
    await tester.tap(find.text('✔ só notas'));
    await _settle(tester, () => opened.isNotEmpty);
    expect(opened, [item]);
  });

  testWidgets('a camada feita diz "feita" e conta para as camadas', (
    tester,
  ) async {
    final done = musicItemsOf(
      MusicItemLayer.melody,
      sections: 2,
      hasWhole: true,
    ).toSet();
    await _pump(tester, done: done);
    expect(find.text('feita · 18 de 18 etapas'), findsOneWidget);
    expect(find.text('1 de 5 camadas · 18 de 90 etapas'), findsOneWidget);
    // A primeira camada por fazer é a que vem aberta.
    expect(find.text('✔ ✔ ✔ ✔ ✔'), findsNothing);
    expect(find.text('· · · · · ·'), findsNWidgets(3));
  });

  testWidgets('a etapa que não abre: a tela diz o motivo', (tester) async {
    await _pump(tester, refusal: 'o arquivo sumiu da coleção');
    await tester.tap(find.text(_melody0));
    await tester.pump();
    await tester.tap(find.text('50%'));
    await _settle(
      tester,
      () => find.textContaining('o arquivo sumiu').evaluate().isNotEmpty,
    );
    expect(
      find.text('Não dá para abrir esta etapa: o arquivo sumiu da coleção'),
      findsOneWidget,
    );
  });

  test('os textos do trecho e das etapas', () {
    expect(musicSectionText(0, (from: 1, to: 8)), _melody0);
    expect(musicSectionText(2, (from: 3, to: 3)), 'Trecho 3 · compasso 3');
    expect(musicSectionText(null, null), 'A música inteira');
    expect(musicLayerStagesText(3, 15), '3 de 15 etapas');
    expect(
      musicStageDots(
        {
          const MusicItem(
            layer: MusicItemLayer.bass,
            stage: MusicStage.s90,
          ).key,
        },
        MusicItemLayer.bass,
        null,
      ),
      '· · · · ✔ ·',
    );
  });

  testWidgets('com o Verovio: o formato vem do plano da música', (
    tester,
  ) async {
    final catalog = meiCatalog(_song).catalog;
    await tester.runAsync(() => catalog.refresh());
    final summary = catalog.summaries.single;
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MusicSongScreen(
          catalog: catalog,
          summary: summary,
          deps: _deps(),
          store: MusicLayersStore(),
          itemsStore: MusicTrackStore(),
          openItem: (context, item) async => null,
        ),
      ),
    );
    await _settle(
      tester,
      () => find.textContaining('Trecho 1').evaluate().isNotEmpty,
    );
    expect(find.text('Melodia'), findsOneWidget);
    expect(find.text('Trecho 1 · compassos 1 a 4'), findsOneWidget);
    // Um trecho só: sem a música inteira.
    expect(find.text('A música inteira'), findsNothing);
  }, skip: musicVerovioSkip != null);
}
