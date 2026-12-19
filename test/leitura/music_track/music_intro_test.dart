// A explicação da primeira vez (`music_intro.dart`, `music_intro_store.dart`,
// `music_intro_dialog.dart`): os textos e exemplos, a conta dos compassos de
// cada figura, o desenho no Verovio de verdade, o "já vi" e o diálogo.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/course/ui/course_flow.dart';
import 'package:zywny_comum/leitura/music_track/music_intro.dart';
import 'package:zywny_comum/leitura/music_track/music_intro_dialog.dart';
import 'package:zywny_comum/leitura/music_track/music_intro_store.dart';
import 'package:zywny_comum/leitura/music_track/music_source.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_time_sink.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_midi/midi_device_manager.dart';
import 'package:zywny_clock/zywny_clock.dart';

import '../music_reading/music_support.dart';
import '../support/practice_fakes.dart';
import '../support/render_helper.dart';
import '../support/exercise_screen_support.dart';
import '../support/sementes_de_teste.dart';

/// Armazenamento que falha só na leitura, enquanto [failReads] vale.
// ignore: must_be_immutable — o falso muda de propósito no meio do teste.
class _FlakyPrefs implements SharedPreferencesAsync {
  final values = <String, String>{};
  bool failReads = true;

  @override
  Future<String?> getString(String key) async {
    if (failReads) throw StateError('leitura falhou');
    return values[key];
  }

  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// As dependências da tela do diálogo (o som do exemplo é falso).
CourseScreenDeps _introDeps() {
  final devices = MidiDeviceManager(
    midi: FakeMidiCommand(),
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

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    MusicIntroStore.debugReset();
  });

  group('os assuntos fixos', () {
    test('todo tipo de treino e toda camada têm explicação, com exemplo', () {
      for (final key in [kMusicIntroSong, kMusicIntroBass, kMusicIntroFifth]) {
        final intro = musicIntroOfKey(key);
        expect(intro, isNotNull, reason: key);
        expect(intro!.key, key);
        expect(intro.title, isNotEmpty);
        expect(intro.text, isNotEmpty);
        expect(intro.abc, startsWith('X:1'), reason: key);
        expect(intro.abc.trimRight(), endsWith('|]'), reason: key);
      }
      expect(musicIntroOfKey('nao-existe'), isNull);
    });

    test('o baixo e a quinta ficam na clave de fá', () {
      expect(musicIntroOfKey(kMusicIntroBass)!.bass, isTrue);
      expect(musicIntroOfKey(kMusicIntroFifth)!.bass, isTrue);
      expect(musicIntroOfKey(kMusicIntroSong)!.bass, isFalse);
      expect(musicIntroOfKey(kMusicIntroAll)!.bass, isFalse);
    });

    test('as camadas de todas as notas, as etapas e a volta na hora (LP24.7) '
        'têm explicação, com exemplo', () {
      for (final key in [
        kMusicIntroAll,
        kMusicIntroOriginal,
        kMusicIntroStages,
        kMusicIntroRewind,
        kMusicIntroRewindOneRung,
      ]) {
        final intro = musicIntroOfKey(key);
        expect(intro, isNotNull, reason: key);
        expect(intro!.key, key);
        expect(intro.title, isNotEmpty);
        expect(intro.text, isNotEmpty);
        expect(intro.abc, startsWith('X:1'), reason: key);
        expect(intro.abc.trimRight(), endsWith('|]'), reason: key);
      }
      // A camada no tom original mostra a armadura da música (sol maior: fá#).
      expect(musicIntroOfKey(kMusicIntroOriginal)!.abc, contains('K:G'));
      expect(musicIntroOfKey(kMusicIntroAll)!.abc, contains('K:C'));
    });

    test('a explicação de cada camada da trilha de hoje (LP24.7)', () {
      expect(musicItemLayerIntroKey(MusicItemLayer.melody), kMusicIntroSong);
      expect(musicItemLayerIntroKey(MusicItemLayer.bass), kMusicIntroBass);
      expect(musicItemLayerIntroKey(MusicItemLayer.fifth), kMusicIntroFifth);
      expect(musicItemLayerIntroKey(MusicItemLayer.all), kMusicIntroAll);
      expect(
        musicItemLayerIntroKey(MusicItemLayer.original),
        kMusicIntroOriginal,
      );
    });

    test('uma etapa pede a explicação da camada, a das etapas e a da volta, '
        'nessa ordem; a camada muda só a primeira', () {
      expect(musicItemIntroKeys(MusicItemLayer.all, MusicStage.s50), [
        'camada-todas',
        'etapas',
        'volta-na-hora',
      ]);
      expect(musicItemIntroKeys(MusicItemLayer.original, MusicStage.s50), [
        'camada-original',
        'etapas',
        'volta-na-hora',
      ]);
      expect(musicItemIntroKeys(MusicItemLayer.melody, MusicStage.s50), [
        'a-musica',
        'etapas',
        'volta-na-hora',
      ]);
    });

    test('as etapas de um degrau só (só notas e notas e duração) pedem a '
        'volta sem subir degrau; as de 50% em diante, a volta com degraus', () {
      expect(musicItemIntroKeys(MusicItemLayer.melody, MusicStage.notes), [
        'a-musica',
        'etapas',
        'volta-na-hora-um-degrau',
      ]);
      expect(musicItemIntroKeys(MusicItemLayer.melody, MusicStage.s75), [
        'a-musica',
        'etapas',
        'volta-na-hora',
      ]);
      expect(musicItemIntroKeys(MusicItemLayer.melody, MusicStage.hold), [
        'a-musica',
        'etapas',
        'notas-e-duracao',
        'volta-na-hora-um-degrau',
      ]);
    });

    test('a etapa notas e duração pede a sua explicação antes da volta na '
        'hora (ND10); as outras etapas não', () {
      for (final stage in MusicStage.values) {
        if (stage == MusicStage.hold) continue;
        expect(
          musicItemIntroKeys(MusicItemLayer.melody, stage),
          isNot(contains(kMusicIntroHold)),
          reason: stage.name,
        );
      }
    });

    test('a explicação de notas e duração existe, com exemplo e sem termo '
        'técnico', () {
      final intro = musicIntroOfKey(kMusicIntroHold)!;
      expect(intro.key, 'notas-e-duracao');
      expect(intro.title, 'Notas e duração');
      expect(intro.text, contains('barrinha'));
      expect(intro.abc, startsWith('X:1'));
      expect(intro.abc.trimRight(), endsWith('|]'));
    });
  });

  group('o registro de "já vi"', () {
    test('marca, lembra e junta com o que já havia', () async {
      final store = MusicIntroStore();
      expect(await store.seen('ritmo'), isFalse);
      expect(await store.markSeen('ritmo'), isTrue);
      expect(await store.markSeen('salto'), isTrue);
      MusicIntroStore.debugReset();
      final again = MusicIntroStore();
      expect(await again.seen('ritmo'), isTrue);
      expect(await again.seen('salto'), isTrue);
      expect(await again.seen('troca-de-posicao'), isFalse);
      expect(await again.load(), {'ritmo', 'salto'});
    });

    test(
      'sem gravar, a explicação que acabou de fechar não volta nesta execução',
      () async {
        final store = MusicIntroStore();
        await store.markSeen('ritmo');
        expect(await MusicIntroStore().seen('ritmo'), isTrue);
      },
    );

    test('leitura que falha não apaga o que já estava visto', () async {
      final prefs = _FlakyPrefs();
      prefs.values[MusicIntroStore.key] = jsonEncode(['ritmo', 'salto']);
      final store = MusicIntroStore(prefs: prefs);
      // A leitura falha: não grava, mas a sessão lembra.
      expect(await store.markSeen('pausa'), isFalse);
      expect(await store.seen('pausa'), isTrue);
      expect(jsonDecode(prefs.values[MusicIntroStore.key]!), [
        'ritmo',
        'salto',
      ]);
      prefs.failReads = false;
      // Com a leitura de volta, a gravação junta tudo.
      expect(await store.markSeen('ligadura'), isTrue);
      expect(await store.load(), {'ritmo', 'salto', 'pausa', 'ligadura'});
      expect(jsonDecode(prefs.values[MusicIntroStore.key]!), [
        'ligadura',
        'pausa',
        'ritmo',
        'salto',
      ]);
    });
  });

  group('o desenho no Verovio', () {
    test('todo exemplo desenha e soa', () async {
      final intros = [
        for (final key in [
          kMusicIntroSong,
          kMusicIntroBass,
          kMusicIntroFifth,
          kMusicIntroAll,
          kMusicIntroOriginal,
          kMusicIntroStages,
          kMusicIntroRewind,
          kMusicIntroRewindOneRung,
        ])
          musicIntroOfKey(key)!,
      ];
      for (final intro in intros) {
        final document = await renderBytes(
          Uint8List.fromList(utf8.encode(intro.abc)),
          'exemplo.abc',
        );
        final events = PerformanceTrack.fromDocument(document).events;
        expect(events, isNotEmpty, reason: '${intro.key}\n${intro.abc}');
      }
    }, skip: musicVerovioSkip);
  });

  group('o diálogo', () {
    testWidgets('abre uma vez só: a primeira vez mostra, a segunda não', (
      tester,
    ) async {
      final deps = _introDeps();
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const Scaffold();
            },
          ),
        ),
      );
      final intro = musicIntroOfKey(kMusicIntroSong)!;
      final first = showMusicIntroSheet(context, deps, [intro]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(intro.title), findsOneWidget);
      expect(find.text('Primeira vez por aqui'), findsOneWidget);
      expect(find.text('Entendi'), findsOneWidget);
      // O texto da explicação das etapas cresceu: o botão pode estar abaixo da
      // tela de teste (800x600); o diálogo rola até ele, como no aparelho.
      await tester.ensureVisible(find.text('Entendi'));
      await tester.tap(find.text('Entendi'));
      await tester.pumpAndSettle();
      await first;
      expect(find.text(intro.title), findsNothing);

      // Já visto: nada abre.
      await showMusicIntroSheet(context, deps, [intro]);
      await tester.pumpAndSettle();
      expect(find.text(intro.title), findsNothing);
      expect(await MusicIntroStore().seen(kMusicIntroSong), isTrue);
    });

    testWidgets(
      'um item abre uma folha só, com a explicação da sua camada, das '
      'etapas e da volta na hora (N11); outra etapa da camada não abre nada; a '
      'camada seguinte abre só a dela',
      (tester) async {
        final deps = _introDeps();
        late BuildContext context;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (c) {
                context = c;
                return const Scaffold();
              },
            ),
          ),
        );
        const all = MusicItem(
          layer: MusicItemLayer.all,
          section: 0,
          stage: MusicStage.s50,
        );
        final first = showMusicItemIntros(context, deps, all);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        // As três seções numa folha só, com um "Entendi" para todas.
        for (final title in ['Todas as notas', 'As etapas', 'Volta na hora']) {
          expect(find.text(title), findsOneWidget, reason: title);
        }
        expect(find.text('Entendi'), findsOneWidget);
        await tester.ensureVisible(find.text('Entendi'));
        await tester.tap(find.text('Entendi'));
        await tester.pumpAndSettle();
        await first;
        expect(find.text('Todas as notas'), findsNothing);
        expect(await MusicIntroStore().seen(kMusicIntroAll), isTrue);
        expect(await MusicIntroStore().seen(kMusicIntroStages), isTrue);
        expect(await MusicIntroStore().seen(kMusicIntroRewind), isTrue);

        // Outra etapa da mesma camada: nada abre.
        await showMusicItemIntros(context, deps, all);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Primeira vez por aqui'), findsNothing);

        // A camada no tom original: só a sua explicação (as etapas e a volta já
        // foram vistas).
        const original = MusicItem(
          layer: MusicItemLayer.original,
          section: 0,
          stage: MusicStage.s50,
        );
        final second = showMusicItemIntros(context, deps, original);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('No tom original'), findsOneWidget);
        expect(find.text('As etapas'), findsNothing);
        expect(find.text('Volta na hora'), findsNothing);
        await tester.ensureVisible(find.text('Entendi'));
        await tester.tap(find.text('Entendi'));
        await tester.pump(const Duration(milliseconds: 500));
        await second;
        expect(await MusicIntroStore().seen(kMusicIntroOriginal), isTrue);
      },
    );

    testWidgets('a folha junta só as explicações que faltam: as vistas não '
        'voltam nela (N11)', (tester) async {
      final deps = _introDeps();
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const Scaffold();
            },
          ),
        ),
      );
      await MusicIntroStore().markSeen(kMusicIntroStages);
      const hold = MusicItem(
        layer: MusicItemLayer.melody,
        section: 0,
        stage: MusicStage.hold,
      );
      final opening = showMusicItemIntros(context, deps, hold);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // A camada, a da "notas e duração" e a volta de um degrau; as etapas, não.
      expect(find.text('Tocar a música'), findsOneWidget);
      expect(find.text('Notas e duração'), findsOneWidget);
      expect(find.text('Volta na hora'), findsOneWidget);
      expect(find.text('As etapas'), findsNothing);
      await tester.ensureVisible(find.text('Entendi'));
      await tester.tap(find.text('Entendi'));
      await tester.pump(const Duration(milliseconds: 500));
      await opening;
    });
  });

  group('a volta na hora das etapas de um degrau só (N11, pendência do ND00)', () {
    test(
      'a explicação de uma etapa "só notas" ou "notas e duração" não fala em '
      '50%, 75%, 90% nem 100%',
      () {
        final text = musicIntroOfKey(kMusicIntroRewindOneRung)!.text;
        expect(text, isNot(contains('50%')));
        expect(text, isNot(contains('100%')));
        // E o item de uma etapa "só notas" pede essa versão, não a dos degraus.
        expect(
          musicItemIntroKeys(MusicItemLayer.melody, MusicStage.notes),
          contains(kMusicIntroRewindOneRung),
        );
      },
    );

    test('o aviso do "Use este exercício" lista só os degraus da etapa', () {
      expect(
        musicItemRewindCourseNoteOf(MusicStage.s50),
        contains('só notas, depois 50%, até o andamento da etapa'),
      );
      expect(
        musicItemRewindCourseNoteOf(MusicStage.s75),
        contains('só notas, depois 50% e 75%, até o andamento da etapa'),
      );
      expect(
        musicItemRewindCourseNoteOf(MusicStage.s100),
        contains('só notas, depois 50%, 75%, 90% e 100%, até o andamento'),
      );
    });
  });
}
