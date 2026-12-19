// LP24.5: a fonte de um item da trilha da música (`MusicTrainingSource`). A música
// passa pelo catálogo com o Verovio de verdade (a folha, só melodia e cifras, e a
// Ode); os resultados das passadas são montados à mão para o veredito e a conta,
// e o pianista simulado toca uma etapa inteira de cada música. Sem a
// `libverovio.so`, os testes são pulados (`musicVerovioSkip`).
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_midi_command/flutter_midi_command.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_round.dart';
import 'package:zywny_comum/leitura/course/ui/course_flow.dart';
import 'package:zywny_comum/leitura/course/ui/exercise_screen.dart';
import 'package:zywny_comum/leitura/course/ui/exercise_source.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_summary.dart';
import 'package:zywny_comum/leitura/music_track/music_catalog.dart';
import 'package:zywny_comum/leitura/music_track/music_celebration.dart';
import 'package:zywny_comum/leitura/music_track/music_collection_memory.dart';
import 'package:zywny_comum/leitura/music_track/music_intro.dart';
import 'package:zywny_comum/leitura/music_track/music_intro_store.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/music_track/music_source.dart';
import 'package:zywny_comum/leitura/music_track/music_track_state.dart';
import 'package:zywny_comum/leitura/music_track/music_layers_progress.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_time_sink.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_course_format/course_model.dart' show PlayMode;
import 'package:zywny_midi/midi_device_manager.dart';
import 'package:zywny_clock/zywny_clock.dart';

import '../music_reading/music_support.dart';
import '../support/passage_player.dart';
import '../support/practice_fakes.dart';
import '../support/render_helper.dart';
import '../support/exercise_screen_support.dart';
import 'support/fixture_reader.dart';
import '../support/sementes_de_teste.dart';

/// Uma passada limpa do tempo real (nenhum erro, no andamento escrito).
const _clean = RoundResult(hits: 4, total: 4, errors: 0);

/// Uma passada limpa do modo espera (todo passo de primeira; sem `errors`).
const _cleanWait = RoundResult(hits: 4, total: 4);

/// O catálogo de uma música só ([name], de `fixtures/src/`), medido.
Future<({MusicCatalog catalog, MusicSummary summary})> _song(
  String name,
) async {
  final catalog = MusicCatalog(
    collection: MemoryMusicCollection(
      files: {
        '$name.musicxml': Uint8List.fromList(
          File('$musicFixtures/src/$name.musicxml').readAsBytesSync(),
        ),
      },
    ),
    reader: FixtureReader(),
    renderer: LibverovioRenderer(),
  );
  await catalog.refresh();
  return (catalog: catalog, summary: catalog.summaries.single);
}

/// A fonte do [item] da música [song], com o estado e o progresso guardados (a
/// tela abre assim: cada abertura é uma fonte nova).
Future<MusicTrainingSource> _open(
  ({MusicCatalog catalog, MusicSummary summary}) song,
  MusicItem item, {
  CourseScreenDeps? deps,
}) async {
  final store = MusicLayersStore();
  final items = MusicTrackStore();
  final source = MusicTrainingSource(
    catalog: song.catalog,
    summary: song.summary,
    item: item,
    store: store,
    progress: await store.load(),
    itemsStore: items,
    state: await items.load(),
    deps: deps,
  );
  addTearDown(source.dispose);
  expect(await source.prepare(), isNull, reason: item.key);
  return source;
}

/// Grava [result] como a tela faz: o veredito antes, a gravação depois.
Future<PassVerdictLike> _pass(
  MusicTrainingSource source,
  RoundResult result,
) async {
  final verdict = source.verdict([result]);
  await source.recordRound(result);
  return (
    passed: verdict.roundPassed,
    streak: verdict.streak,
    done: verdict.exercisePassed,
    reason: verdict.reason,
    measures: verdict.measures,
  );
}

typedef PassVerdictLike = ({
  bool passed,
  int streak,
  bool done,
  String reason,
  List<int> measures,
});

/// As dependências da tela (o teclado e o som são falsos).
CourseScreenDeps _deps() {
  final devices = MidiDeviceManager(
    midi: FakeMidiCommand()
      ..list = [
        MidiDevice('id-1', 'Teclado Falso', MidiDeviceType.serial, false),
      ],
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

/// Fecha a camada da melodia de [song] pela fonte (todas as etapas, duas passadas
/// limpas cada) e devolve a última fonte, que leva o parabéns.
Future<MusicTrainingSource> _closeMelody(
  ({MusicCatalog catalog, MusicSummary summary}) song,
  CourseScreenDeps deps,
) async {
  final plan = (await song.catalog.planOf(song.summary.hash))!;
  final items = musicItemsOf(
    MusicItemLayer.melody,
    sections: plan.sections.length,
    hasWhole: plan.hasWhole(kMusicFreeLevel),
  );
  MusicTrainingSource? last;
  for (final item in items) {
    final source = await _open(song, item, deps: deps);
    final result = item.stage == MusicStage.notes ? _cleanWait : _clean;
    await _pass(source, result);
    await _pass(source, result);
    last = source;
  }
  return last!;
}

const _melody75 = MusicItem(
  layer: MusicItemLayer.melody,
  section: 0,
  stage: MusicStage.s75,
);

const _melodyNotes = MusicItem(
  layer: MusicItemLayer.melody,
  section: 0,
  stage: MusicStage.notes,
);

const _melodyHold = MusicItem(
  layer: MusicItemLayer.melody,
  section: 0,
  stage: MusicStage.hold,
);

/// Uma passada limpa da "notas e duração": sem erro, no andamento de 50% (o
/// `RoundResult.speed` é o da rodada, ND04).
const _holdClean = RoundResult(hits: 4, total: 4, speed: 0.5);

/// As chaves que [item] deixa feitas: ela, e a `hold` do mesmo trecho se for de
/// tempo real (quem já fez uma etapa de tempo real tem a `hold` contada, ND10).
Set<String> _doneWith(MusicItem item) => {
  item.key,
  if (item.stage.mode == PlayMode.realtime)
    MusicItem(
      layer: item.layer,
      section: item.section,
      stage: MusicStage.hold,
    ).key,
};

Future<Set<String>> _doneOf(String hash) async =>
    (await MusicTrackStore().load()).doneOf(hash);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    MusicTrackStore.debugReset();
    MusicIntroStore.debugReset();
    await MusicLayersStore().save(const MusicLayersProgress());
  });

  group('o veredito da passada', () {
    test('a passada limpa: nenhum erro, nenhuma volta, no andamento', () {
      expect(musicItemPassClean(_clean, MusicStage.s75), isTrue);
      expect(musicItemPassClean(_cleanWait, MusicStage.notes), isTrue);
    });

    test('tempo real: nota errada ou faltando não é limpa; fora do tempo '
        'dentro da janela (hits < total, errors 0) é', () {
      const wrong = RoundResult(hits: 3, total: 4, errors: 1);
      expect(musicItemPassClean(wrong, MusicStage.s100), isFalse);
      const late = RoundResult(hits: 3, total: 4, errors: 0);
      expect(musicItemPassClean(late, MusicStage.s100), isTrue);
    });

    test('modo espera: sem `errors`, a tecla errada (passo que não saiu de '
        'primeira) tira a limpeza', () {
      const slip = RoundResult(hits: 3, total: 4);
      expect(musicItemPassClean(slip, MusicStage.notes), isFalse);
    });

    test('a passada com volta não é limpa, nos dois modos, mesmo com o '
        'compasso certo na volta', () {
      const rewoundTimed = RoundResult(
        hits: 4,
        total: 4,
        errors: 0,
        rewinds: {2: 1},
      );
      const rewoundWait = RoundResult(hits: 4, total: 4, rewinds: {1: 2});
      expect(musicItemPassClean(rewoundTimed, MusicStage.s50), isFalse);
      expect(musicItemPassClean(rewoundWait, MusicStage.notes), isFalse);
    });

    test('abaixo do andamento da etapa não é limpa; o "só notas" não tem '
        'andamento', () {
      const slow = RoundResult(hits: 4, total: 4, errors: 0, speed: 0.6);
      expect(musicItemPassClean(slow, MusicStage.s75), isFalse);
      expect(musicItemPassClean(slow, MusicStage.s50), isTrue);
      expect(musicItemPassClean(slow, MusicStage.notes), isTrue);
    });
  });

  group('a fonte, com o Verovio', skip: musicVerovioSkip, () {
    test('a rodada é a do item: modo, andamento, compassos e a volta ligada; '
        '"Outra rodada" repete a mesma etapa', () async {
      final song = await _song('folha');
      final source = await _open(song, _melody75);
      final first = await source.nextRound(Random(1)) as ScoreRound;
      expect(first.mode, PlayMode.realtime);
      expect(first.speed, 0.75);
      expect(first.rewindOnError, isTrue);
      expect(first.measures, isNotNull);
      expect(source.isRealtime, isTrue);
      expect(source.goal, contains('Melodia'));
      expect(source.goal, contains('75%'));

      await _pass(source, _clean);
      expect(source.streak, 1);
      final again = await source.nextRound(Random(2)) as ScoreRound;
      expect(source.item, _melody75);
      expect(again.measures.toString(), first.measures.toString());
      expect(again.studentRuns, first.studentRuns);
      expect(source.streak, 1, reason: 'a conta segue na mesma tela');

      final wait = await _open(song, _melodyNotes);
      final notes = await wait.nextRound(Random(1)) as ScoreRound;
      expect(notes.mode, PlayMode.wait);
      expect(wait.isRealtime, isFalse);
    });

    test('2 limpas seguidas fecham a etapa e só ela é gravada; erro ou volta '
        'no meio zera a conta', () async {
      final song = await _song('folha');
      final hash = song.summary.hash;
      final source = await _open(song, _melody75);

      final one = await _pass(source, _clean);
      expect((one.passed, one.streak, one.done), (true, 1, false));
      expect(await _doneOf(hash), isEmpty, reason: 'a 1.ª limpa não grava');

      final rewound = await _pass(
        source,
        const RoundResult(hits: 4, total: 4, errors: 0, rewinds: {1: 1}),
      );
      expect((rewound.passed, rewound.streak), (false, 0));
      expect(rewound.reason, contains('repetiu'));
      expect(source.streak, 0);

      await _pass(source, _clean);
      final wrong = await _pass(
        source,
        const RoundResult(hits: 3, total: 4, errors: 1, measureErrors: {0: 1}),
      );
      expect((wrong.passed, wrong.streak), (false, 0));
      expect(await _doneOf(hash), isEmpty);

      await _pass(source, _clean);
      final two = await _pass(source, _clean);
      expect((two.passed, two.streak, two.done), (true, 2, true));
      expect(two.reason, startsWith('Etapa feita'));
      expect(await _doneOf(hash), _doneWith(_melody75));
      expect(source.streak, 0, reason: 'depois da etapa feita, recomeça');
    });

    test(
      'notas e duração: a rodada segura, no modo hold e no andamento de 50%; '
      'não é de tempo real; 2 limpas seguidas a fecham',
      () async {
        final song = await _song('folha');
        final hash = song.summary.hash;
        final source = await _open(song, _melodyHold);
        expect(source.goal, contains('notas e duração'));
        expect(source.isRealtime, isFalse);
        final round = await source.nextRound(Random(1)) as ScoreRound;
        expect(round.mode, PlayMode.hold);
        expect(round.speed, 0.5);

        final one = await _pass(source, _holdClean);
        expect((one.passed, one.streak, one.done), (true, 1, false));
        expect(await _doneOf(hash), isEmpty, reason: 'a 1.ª limpa não grava');
        final two = await _pass(source, _holdClean);
        expect((two.passed, two.done), (true, true));
        expect(two.reason, startsWith('Etapa feita'));
        expect(await _doneOf(hash), contains(_melodyHold.key));
      },
    );

    test('notas e duração: uma nota errada ou um andamento abaixo de 50% tiram '
        'a limpeza', () async {
      final song = await _song('folha');
      final source = await _open(song, _melodyHold);
      final wrong = await _pass(
        source,
        const RoundResult(hits: 3, total: 4, speed: 0.5),
      );
      expect(wrong.passed, isFalse);
      expect(wrong.reason, contains('1 nota errada'));
      final slow = await _pass(
        source,
        const RoundResult(hits: 4, total: 4, speed: 0.4),
      );
      expect(slow.passed, isFalse);
      expect(slow.reason, contains('notas e duração'));
      expect(source.streak, 0);
    });

    test(
      'modo espera: a tecla errada e a volta zeram; 2 limpas gravam',
      () async {
        final song = await _song('folha');
        final source = await _open(song, _melodyNotes);
        await _pass(source, _cleanWait);
        final slip = await _pass(
          source,
          const RoundResult(hits: 4, total: 4, rewinds: {0: 1}),
        );
        expect(slip.passed, isFalse);
        final key = await _pass(source, const RoundResult(hits: 3, total: 4));
        expect(key.passed, isFalse);
        expect(key.reason, contains('1 nota errada'));
        await _pass(source, _cleanWait);
        final done = await _pass(source, _cleanWait);
        expect(done.done, isTrue);
        expect(await _doneOf(song.summary.hash), {_melodyNotes.key});
      },
    );

    test('sair do exercício zera a conta: a limpa de antes não vale na tela '
        'nova', () async {
      final song = await _song('folha');
      final before = await _open(song, _melody75);
      await _pass(before, _clean);
      before.dispose();

      final after = await _open(song, _melody75);
      expect(after.streak, 0);
      final one = await _pass(after, _clean);
      expect(one.done, isFalse);
      expect(await _doneOf(song.summary.hash), isEmpty);
    });

    test('a última etapa da camada fecha a camada: conta para N, grava o '
        'progresso e prepara o parabéns com outra camada da música', () async {
      final song = await _song('folha');
      final hash = song.summary.hash;
      final plan = (await song.catalog.planOf(hash))!;
      final items = musicItemsOf(
        MusicItemLayer.melody,
        sections: plan.sections.length,
        hasWhole: plan.hasWhole(kMusicFreeLevel),
      );
      expect(items, isNotEmpty);
      MusicTrainingSource? last;
      for (final item in items) {
        final source = await _open(song, item);
        final result = item.stage == MusicStage.notes ? _cleanWait : _clean;
        await _pass(source, result);
        final verdict = await _pass(source, result);
        expect(verdict.done, isTrue, reason: item.key);
        if (item != items.last) {
          expect(source.pendingCelebration, isNull, reason: item.key);
          expect(verdict.reason, isNot(contains('camada feita')));
        } else {
          expect(verdict.reason, contains('camada feita: 1 de 3'));
        }
        last = source;
      }
      final celebration = last!.pendingCelebration!;
      expect(celebration.layer, MusicItemLayer.melody);
      expect(celebration.next, MusicItemLayer.bass);
      expect(celebration.milestone, isNull);
      expect(celebration.nextLabel, contains('Melodia + baixo'));
      expect((await MusicLayersStore().load()).clean, 1);
      expect(
        musicLayerDone(
          await _doneOf(hash),
          MusicItemLayer.melody,
          sections: plan.sections.length,
          hasWhole: plan.hasWhole(kMusicFreeLevel),
        ),
        isTrue,
      );

      // Refazer uma etapa da camada feita não conta de novo para N.
      final again = await _open(song, items.first);
      final r = items.first.stage == MusicStage.notes ? _cleanWait : _clean;
      await _pass(again, r);
      final redo = await _pass(again, r);
      expect(redo.reason, contains('refeita'));
      expect(again.pendingCelebration, isNull);
      expect((await MusicLayersStore().load()).clean, 1);

      // "Ir para a camada": a fonte passa à primeira etapa que falta nela.
      last.goToLayer(MusicItemLayer.bass);
      expect(
        last.item,
        const MusicItem(
          layer: MusicItemLayer.bass,
          section: 0,
          stage: MusicStage.notes,
        ),
      );
      final bass = await last.nextRound(Random(1)) as ScoreRound;
      expect(bass.mode, PlayMode.wait);
    });

    test('a comemoração: na camada que fecha as três, é a comemoração, e a conta recomeça', () async {
      await MusicLayersStore().save(
        const MusicLayersProgress(clean: kMusicLayersToCelebrate - 1),
      );
      final song = await _song('folha');
      final plan = (await song.catalog.planOf(song.summary.hash))!;
      final items = musicItemsOf(
        MusicItemLayer.melody,
        sections: plan.sections.length,
        hasWhole: plan.hasWhole(kMusicFreeLevel),
      );
      MusicTrainingSource? last;
      for (final item in items) {
        final source = await _open(song, item);
        final result = item.stage == MusicStage.notes ? _cleanWait : _clean;
        await _pass(source, result);
        await _pass(source, result);
        last = source;
      }
      expect(
        last!.pendingCelebration!.milestone,
        'Comemoração: $kMusicLayersToCelebrate camadas feitas',
      );
      expect((await MusicLayersStore().load()).clean, 0);
    });

    test(
      'a camada original: sem transpose e com o tom lido pelo Verovio',
      () async {
        final song = await _song('folha');
        final source = await _open(
          song,
          const MusicItem(
            layer: MusicItemLayer.original,
            section: 0,
            stage: MusicStage.s100,
          ),
        );
        final round = await source.nextRound(Random(1)) as ScoreRound;
        expect(round.transpose, isNull);
        expect(round.keyLabel, 'Fá maior');
        expect(round.appNotes, isEmpty);
      },
    );

    test('o item que não existe é recusado com o motivo', () async {
      final song = await _song('folha');
      final store = MusicLayersStore();
      final source = MusicTrainingSource(
        catalog: song.catalog,
        summary: song.summary,
        item: const MusicItem(
          layer: MusicItemLayer.melody,
          section: 40,
          stage: MusicStage.s50,
        ),
        store: store,
        progress: await store.load(),
        itemsStore: MusicTrackStore(),
        state: const MusicTrackState(),
      );
      addTearDown(source.dispose);
      expect(await source.prepare(), contains('trecho'));
    });

    for (final (name, item) in [
      ('folha', _melody75),
      (
        'ode',
        const MusicItem(
          layer: MusicItemLayer.melody,
          section: 0,
          stage: MusicStage.s100,
        ),
      ),
    ]) {
      test('o pianista simulado na $name (${item.key}): duas passadas limpas '
          'fecham a etapa e a gravam', () async {
        final song = await _song(name);
        final source = await _open(song, item);
        for (var pass = 1; pass <= 2; pass++) {
          final round = await source.nextRound(Random(pass)) as ScoreRound;
          final played = await playPresses(
            round,
            (runner) => pianistPresses(runner, skip: round.appNotes),
          );
          final result = played.result!;
          expect(result.errors, 0, reason: 'passada $pass');
          expect(result.rewinds, isEmpty, reason: 'passada $pass');
          final verdict = await _pass(source, result);
          expect(verdict.passed, isTrue, reason: 'passada $pass');
          expect(verdict.done, pass == 2, reason: 'passada $pass');
        }
        expect(await _doneOf(song.summary.hash), _doneWith(item));
      });
    }
  });

  test('o texto do parabéns do item: a camada seguinte, ou outra música', () {
    const next = MusicItemCelebration(
      layer: MusicItemLayer.melody,
      songTitle: 'Folha',
      next: MusicItemLayer.all,
    );
    expect(next.title, 'Parabéns!');
    expect(next.headline, contains('Melodia'));
    expect(next.nextLabel, contains('Todas as notas'));
    const last = MusicItemCelebration(
      layer: MusicItemLayer.original,
      songTitle: 'Folha',
    );
    expect(last.title, 'Música completa!');
    expect(last.nextLabel, isNull);
    expect(last.question, contains('outra música'));
  });

  group('as explicações da primeira vez (LP24.7)', () {
    testWidgets('"Ir para" a camada seguinte mostra a explicação dela, a das '
        'etapas e a da volta, antes da rodada', (tester) async {
      final deps = _deps();
      final song = (await tester.runAsync(() => _song('folha')))!;
      final source = (await tester.runAsync(() => _closeMelody(song, deps)))!;
      expect(source.pendingCelebration!.next, MusicItemLayer.bass);

      ExerciseAfter? after;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => after = await source.celebrate(context),
              child: const Text('fim da rodada'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('fim da rodada'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Parabéns!'), findsOneWidget);

      const next = 'Ir para “Melodia + baixo”';
      await tester.ensureVisible(find.text(next));
      await tester.tap(find.text(next));
      // As explicações da camada, das etapas e da volta, numa folha só (N11).
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      for (final title in ['A camada do baixo', 'As etapas', 'Volta na hora']) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      await tester.ensureVisible(find.text('Entendi'));
      await tester.tap(find.text('Entendi'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      expect(after, ExerciseAfter.nextRound);
      expect(source.item.layer, MusicItemLayer.bass);
      expect(await MusicIntroStore().seen(kMusicIntroBass), isTrue);
      expect(await MusicIntroStore().seen(kMusicIntroStages), isTrue);
      // A etapa é "só notas" (um degrau só): a explicação da volta é a dela.
      expect(await MusicIntroStore().seen(kMusicIntroRewindOneRung), isTrue);
    }, skip: musicVerovioSkip != null);

    testWidgets('abrir uma etapa mostra as explicações antes da rodada', (
      tester,
    ) async {
      final deps = _deps();
      final song = (await tester.runAsync(() => _song('folha')))!;
      const item = MusicItem(
        layer: MusicItemLayer.melody,
        section: 0,
        stage: MusicStage.notes,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => openMusicItem(
                context,
                (
                  deps: deps,
                  store: MusicLayersStore(),
                  catalog: song.catalog,
                  onOtherSong: null,
                ),
                song.summary,
                item,
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      // A abertura lê a música em tempo real (o `prepare`): dá tempo a ela.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      // As três explicações numa folha só, antes da rodada (N11).
      for (final title in ['Tocar a música', 'As etapas', 'Volta na hora']) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      expect(find.byType(ExerciseScreen), findsNothing);
      await tester.ensureVisible(find.text('Entendi'));
      await tester.tap(find.text('Entendi'));
      // Fechada a folha, a tela da etapa abre depois de uma leitura assíncrona.
      for (
        var i = 0;
        i < 20 && find.byType(ExerciseScreen).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(ExerciseScreen), findsOneWidget);
    }, skip: musicVerovioSkip != null);
  });
}
