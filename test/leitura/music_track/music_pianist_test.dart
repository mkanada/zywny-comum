// LP13: o pianista simulado com o Verovio de verdade, de ponta a ponta, na
// trilha "Leitura pela música" (T18). O plano sai do MusicXML pelo mesmo caminho
// do app (`readMusicBytes`, com `xmlIdSeed: 1` e a transposição do medidor); a
// rodada é a de `musicRound`, desenhada pelo `ScoreRoundRunner`; o pianista toca
// as notas do aluno no tempo e nada do app. Prova três coisas: os ids da leitura
// e do desenho batem, o aluno que toca a parte dele sai limpo (e o que pula uma
// nota não), e o trecho cai nos compassos certos (contando a introdução).
//
// Sem a `libverovio.so` (`just native`), os testes são pulados (`musicVerovioSkip`).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/course/exercise/score_measures.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';
import 'package:zywny_comum/leitura/music_reading/music_bass.dart';
import 'package:zywny_comum/leitura/music_reading/music_key.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_song_plan.dart';
import 'package:zywny_comum/leitura/music_reading/music_summary.dart';
import 'package:zywny_comum/leitura/music_track/music_catalog.dart';
import 'package:zywny_comum/leitura/music_track/music_collection_memory.dart';
import 'package:zywny_comum/leitura/music_track/music_hash.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/music_track/music_round.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_comum/practice/practice_controller.dart'
    show kRepeatNoticeDuration;
import 'package:zywny_comum/practice/practice_colors.dart';
import 'package:zywny_comum/practice/repeat_ladder.dart';
import 'package:zywny_course_format/course_model.dart' show PlayMode;
import 'package:zywny_clock/zywny_clock.dart';

import '../music_reading/music_support.dart';
import '../support/fila_de_eventos.dart';
import '../support/passage_player.dart';
import '../support/practice_fakes.dart';
import '../support/render_helper.dart';
import 'support/fixture_reader.dart';
import 'support/real_plan.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

/// Carrega [round] num executor de teste (Verovio de verdade, relógio falso),
/// sem tocar.
Future<ScoreRoundRunner> _load(ScoreRound round) async {
  final midi = FakeMidiInput();
  addTearDown(midi.dispose);
  final runner = ScoreRoundRunner(
    clock: SystemClock(),
    midiInput: midi,
    engine: FakeSoundEngine(),
    renderer: LibverovioRenderer(),
    autoTick: false,
  );
  addTearDown(runner.dispose);
  await runner.load(round);
  return runner;
}

/// Os ids das notas do aluno da rodada (os trechos, achatados).
Set<String> _studentOf(ScoreRound round) => {
  for (final run in round.studentRuns) ...run,
};

void main() {
  // O controlador anima o destaque das notas (um `Ticker`): sem o binding, a
  // rodada quebra (como em `score_round_app_notes_test.dart`).
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LP24.3: a rodada por item (camada, trecho, etapa)', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test(
      'melodia: o modo e o andamento saem da etapa, a parte toda do aluno, a '
      'volta ligada; o pianista sai limpo e sem volta',
      () async {
        final song = await _odeItems();
        final notes = _ready(song, MusicItemLayer.melody, MusicStage.notes);
        expect(notes.mode, PlayMode.wait);
        final round = _ready(song, MusicItemLayer.melody, MusicStage.s75);
        expect(round.mode, PlayMode.realtime);
        expect(round.speed, 0.75);
        expect(round.rewindOnError, isTrue);
        expect(round.transpose, '-2');
        expect(round.keyLabel, 'Dó maior');
        // A etapa não corta a parte: é a mesma em todas.
        expect(_studentOf(round), _studentOf(notes));
        expect(_studentOf(round), song.plan.studentIdsOf(0, kMusicFreeLevel));
        expect(round.appNotes, isNotEmpty);

        final played = await playPresses(
          round,
          (runner) => pianistPresses(runner, skip: round.appNotes),
        );
        expect(played.result!.errors, 0);
        expect(played.result!.hits, played.result!.total);
        expect(played.result!.rewinds, isEmpty);
      },
      skip: musicVerovioSkip,
    );

    test(
      'música com 5/8 e mudança de tom (duas raras): o pianista sai limpo',
      () async {
        final song = await _catalogSong('corte');
        final round = _readyOf(
          musicRound(
            plan: song.plan,
            file: await song.fileOf(fifth: false),
            item: const MusicItem(
              layer: MusicItemLayer.melody,
              section: 0,
              stage: MusicStage.s50,
            ),
          ),
        );
        final played = await playPresses(
          round,
          (runner) => pianistPresses(runner, skip: round.appNotes),
        );
        expect(played.result!.total, greaterThan(0));
        expect(played.result!.errors, 0);
        expect(played.result!.hits, played.result!.total);
      },
      skip: musicVerovioSkip,
    );

    test(
      'melodia + baixo e melodia + baixo + quinta (MEI derivado): o pianista '
      'que toca a parte do aluno sai limpo',
      () async {
        final song = await _catalogSong('quinta-salto');
        for (final layer in [MusicItemLayer.bass, MusicItemLayer.fifth]) {
          final file = await song.fileOf(fifth: layer == MusicItemLayer.fifth);
          final round = _readyOf(
            musicRound(
              plan: song.plan,
              file: file,
              item: MusicItem(layer: layer, section: 0, stage: MusicStage.s50),
            ),
          );
          final student = _studentOf(round);
          // O baixo (pauta de fá) é do aluno, e na quinta há mais notas dele.
          expect(
            student.intersection(song.plan.studentIdsOf(0, kMusicFreeLevel)),
            song.plan.studentIdsOf(0, kMusicFreeLevel),
            reason: layer.name,
          );
          expect(
            student.length,
            greaterThan(song.plan.studentIdsOf(0, kMusicFreeLevel).length),
            reason: layer.name,
          );
          final played = await playPresses(
            round,
            (runner) => pianistPresses(runner, skip: round.appNotes),
          );
          expect(played.result!.errors, 0, reason: layer.name);
          expect(played.result!.hits, played.result!.total, reason: layer.name);
          expect(played.result!.rewinds, isEmpty, reason: layer.name);
        }
      },
      skip: musicVerovioSkip,
    );

    test(
      'todas as notas (transpostas): tudo é do aluno, o app não toca nada, e '
      'o pianista que toca as duas pautas sai limpo; a música inteira também',
      () async {
        final song = await _odeItems();
        expect(musicHasWrittenAccompaniment(song.plan.piece), isTrue);
        final round = _ready(song, MusicItemLayer.all, MusicStage.s100);
        expect(round.appNotes, isEmpty);
        expect(round.transpose, '-2');
        final student = _studentOf(round);
        expect(student, song.plan.everyNoteIdsOf(0));
        expect({for (final run in round.studentRuns) run.length}, isNotEmpty);
        final played = await playPresses(
          round,
          (runner) => pianistPresses(runner),
        );
        expect(played.result!.errors, 0);
        expect(played.result!.hits, played.result!.total);
        // As duas pautas cobradas: mais notas que só a melodia.
        expect(
          played.result!.total,
          greaterThan(song.plan.studentIdsOf(0, kMusicFreeLevel).length),
        );

        if (song.plan.hasWhole(kMusicFreeLevel)) {
          final whole = _readyOf(
            musicRound(
              plan: song.plan,
              file: song.file,
              item: const MusicItem(
                layer: MusicItemLayer.all,
                stage: MusicStage.s100,
              ),
            ),
          );
          expect(whole.measures!.from, song.plan.wholeBars.from);
          expect(whole.measures!.to, song.plan.wholeBars.to);
          final all = await playPresses(
            whole,
            (runner) => pianistPresses(runner),
          );
          expect(all.result!.errors, 0);
          expect(all.result!.hits, all.result!.total);
        }
      },
      skip: musicVerovioSkip,
    );

    test('o tom original: sem transpose, o nome do tom lido pelo Verovio, e o '
        'pianista sai limpo nos ids da leitura sem transpor', () async {
      final file = File('$musicFixtures/src/ode.musicxml');
      final real = await realPlan(file, transposed: false);
      final roundFile = (
        bytes: Uint8List.fromList(file.readAsBytesSync()),
        fileName: 'ode.musicxml',
        transpose: real.transpose,
        minor: real.minor,
      );
      final label = await musicOriginalKeyLabelOf(
        writtenKeyReaderOf(LibverovioRenderer()),
        roundFile,
      );
      expect(label, 'Ré maior');

      final missing = musicRound(
        plan: real.plan,
        file: roundFile,
        item: const MusicItem(
          layer: MusicItemLayer.original,
          section: 0,
          stage: MusicStage.s90,
        ),
      );
      expect(
        (missing as MusicItemRoundRefused).reason,
        MusicItemRefusal.noOriginalKey,
      );

      final round = _readyOf(
        musicRound(
          plan: real.plan,
          file: roundFile,
          item: const MusicItem(
            layer: MusicItemLayer.original,
            section: 0,
            stage: MusicStage.s90,
          ),
          originalKeyLabel: label,
        ),
      );
      expect(round.transpose, isNull);
      expect(round.keyLabel, 'Ré maior');
      expect(round.speed, 0.9);
      expect(round.appNotes, isEmpty);
      final runner = await _load(round);
      for (final id in _studentOf(round)) {
        expect(runner.document.geometry.elementOf(id), isNotNull, reason: id);
      }
      final played = await playPresses(
        round,
        (runner) => pianistPresses(runner),
      );
      expect(played.result!.errors, 0);
      expect(played.result!.hits, played.result!.total);
    }, skip: musicVerovioSkip);

    test('as recusas: o tom original sem transposição, a música inteira de um '
        'trecho só e o trecho que não existe', () async {
      final file = File('$musicFixtures/src/baixo-salto.musicxml');
      final real = await realPlan(file);
      final roundFile = (
        bytes: Uint8List.fromList(file.readAsBytesSync()),
        fileName: 'baixo-salto.musicxml',
        // A música que o medidor não transpõe (o `0`): a `original` seria a
        // `all`. (A baixo-salto o medidor leva uma oitava abaixo, `-12`.)
        transpose: const MusicTransposition(0).verovio,
        minor: real.minor,
      );
      MusicItemRefusal? refusal(MusicItem item) => switch (musicRound(
        plan: real.plan,
        file: roundFile,
        item: item,
        originalKeyLabel: 'Dó maior',
      )) {
        MusicItemRoundRefused(:final reason) => reason,
        MusicItemRoundReady() => null,
      };
      expect(
        refusal(
          const MusicItem(
            layer: MusicItemLayer.original,
            section: 0,
            stage: MusicStage.s50,
          ),
        ),
        MusicItemRefusal.untransposed,
      );
      expect(
        refusal(
          MusicItem(
            layer: MusicItemLayer.melody,
            section: real.plan.sections.length,
            stage: MusicStage.s50,
          ),
        ),
        MusicItemRefusal.noSection,
      );
      if (!real.plan.hasWhole(kMusicFreeLevel)) {
        expect(
          refusal(
            const MusicItem(
              layer: MusicItemLayer.melody,
              stage: MusicStage.s50,
            ),
          ),
          MusicItemRefusal.noWhole,
        );
      }
    }, skip: musicVerovioSkip);

    test(
      'sem acompanhamento escrito, a camada de todas as notas não se monta',
      () async {
        final song = await _catalogSong('quinta-salto');
        final file = await song.fileOf(fifth: false);
        // Um plano sem mão esquerda: o que o catálogo dá às camadas de todas
        // as notas quando a música não tem acompanhamento escrito nem cifras
        // (ou na Web, sem o MEI para gerar os acordes, LP24.4).
        final melodyOnly = MusicSongPlan.forTest(
          _withoutLeftHand(song.plan),
          song.plan.measurement,
          song.plan.allNoteIds,
          {
            for (var i = 0; i < song.plan.piece.measures.length; i++)
              song.plan.piece.measures[i].id: song.plan
                  .barsOfMeasures(i, i)
                  .from,
          },
        );
        expect(musicHasWrittenAccompaniment(melodyOnly.piece), isFalse);
        final outcome = musicRound(
          plan: melodyOnly,
          file: file,
          item: const MusicItem(
            layer: MusicItemLayer.all,
            section: 0,
            stage: MusicStage.notes,
          ),
        );
        expect(
          (outcome as MusicItemRoundRefused).reason,
          MusicItemRefusal.noWrittenAccompaniment,
        );
      },
      skip: musicVerovioSkip,
    );

    test(
      'a volta na hora, tempo real (escada até 50%): a nota errada faz o compasso '
      'parar com aviso e repetir; só notas, e acertando sobe a 50% com contagem; '
      'a passada com repetição não é limpa',
      () async {
        final song = await _odeItems();
        final round = _ready(song, MusicItemLayer.melody, MusicStage.s50);
        final played = await _playWithEscada(round, measureOffset: 1);
        final m = played.measure;
        // Um aviso para cada degrau que começa: o erro (volta às notas) e o
        // acerto das notas (sobe a 50%).
        expect(played.rewound.map((r) => r.$1), [m, m]);
        expect(
          played.rewound.first.$2,
          played.runner.timeline.measures[m].startMs.toDouble(),
        );
        expect(played.result.rewinds, {m: 2});
        expect(played.result.errors, greaterThanOrEqualTo(1));
        expect(played.result.measureErrors.keys, contains(m));
        _expectRepeatBand(played.repeatBands, played.runner, m);
        // O número que a partitura mostra é o `n` do compasso, do Verovio.
        final id = played.runner.timeline.measures[m].id;
        final label = song.plan.piece.measures
            .firstWhere((measure) => measure.id == id)
            .label;
        expect(played.runner.measureLabelOf(m), label);
      },
      skip: musicVerovioSkip,
      timeout: const Timeout(Duration(seconds: 120)),
    );

    test(
      'a volta na hora, só notas: a tecla errada faz o compasso parar e repetir '
      'só notas; certo na repetição, a rodada acaba',
      () async {
        final song = await _odeItems();
        final round = _ready(song, MusicItemLayer.melody, MusicStage.notes);
        final played = await _playWithEscada(round, measureOffset: 1);
        final m = played.measure;
        expect(played.rewound.map((r) => r.$1), [m]);
        expect(played.result.rewinds, {m: 1});
        expect(played.result.total, greaterThan(0));
        _expectRepeatBand(played.repeatBands, played.runner, m);
      },
      skip: musicVerovioSkip,
      timeout: const Timeout(Duration(seconds: 120)),
    );
  });

  group('LP24.4: as camadas de todas as notas pelo catálogo', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test(
      'com acompanhamento escrito (a Ode): a camada de todas as notas toca o '
      'original, e o plano é o dele (ids do original, sem o prefixo do MEI '
      'derivado); o pianista sai limpo',
      () async {
        final song = await _catalogItems('ode');
        expect(song.summary.hasWrittenAccompaniment, isTrue);
        final file = (await song.catalog.itemFileOf(
          song.hash,
          MusicItemLayer.all,
        ))!;
        expect(file.fileName, 'ode.musicxml');
        expect(file.bytes, _fixtureBytesOf('ode'));
        final plan = (await song.catalog.planOf(
          song.hash,
          layer: MusicItemLayer.all,
        ))!;
        expect(plan.piece.notes.any((n) => n.id.startsWith('g-')), isFalse);
        final round = _readyOf(
          musicRound(
            plan: plan,
            file: file,
            item: const MusicItem(
              layer: MusicItemLayer.all,
              section: 0,
              stage: MusicStage.s100,
            ),
          ),
        );
        final played = await playPresses(
          round,
          (runner) => pianistPresses(runner),
        );
        expect(played.result!.errors, 0);
        expect(played.result!.hits, played.result!.total);
      },
      skip: musicVerovioSkip,
    );

    test('só melodia e cifras (folha, uma pauta): todas as notas com a mão '
        'esquerda em acordes, transposta e no tom original; melodia + baixo e '
        'melodia + baixo + quinta também (a pauta de fá é criada); as cinco '
        'camadas saem limpas no pianista', () async {
      final song = await _catalogItems('folha');
      expect(song.summary.hasWrittenAccompaniment, isFalse);
      expect(song.summary.bassBlock, isNull);
      expect(musicItemLayersOf(song.summary), MusicItemLayer.values);
      for (final layer in MusicItemLayer.values) {
        final file = (await song.catalog.itemFileOf(song.hash, layer))!;
        final plan = (await song.catalog.planOf(song.hash, layer: layer))!;
        final original = layer == MusicItemLayer.original;
        final label = original
            ? await musicOriginalKeyLabelOf(
                writtenKeyReaderOf(LibverovioRenderer()),
                file,
              )
            : null;
        if (original) expect(label, 'Fá maior');
        final round = _readyOf(
          musicRound(
            plan: plan,
            file: file,
            item: MusicItem(layer: layer, section: 0, stage: MusicStage.s75),
            originalKeyLabel: label,
          ),
        );
        if (layer == MusicItemLayer.all || original) {
          expect(file.fileName, 'folha.mei', reason: layer.name);
          expect(round.appNotes, isEmpty, reason: layer.name);
          expect(
            _studentOf(round).where((id) => id.contains('chord-')),
            isNotEmpty,
            reason: '${layer.name}: os acordes gerados são do aluno',
          );
        }
        expect(round.transpose, original ? isNull : song.summary.transpose);
        final runner = await _load(round);
        for (final id in _studentOf(round)) {
          expect(
            runner.document.geometry.elementOf(id),
            isNotNull,
            reason: '${layer.name}: $id',
          );
        }
        final played = await playPresses(
          round,
          (runner) => pianistPresses(runner, skip: round.appNotes),
        );
        expect(played.result!.errors, 0, reason: layer.name);
        expect(played.result!.hits, played.result!.total, reason: layer.name);
      }
    }, skip: musicVerovioSkip);
  });

  group('ND09: notas com duração (o pianista que segura)', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test('segurando cada nota até a cápsula encher, a rodada sai limpa e sem '
        'volta; a parte do app soa enquanto o aluno segura', () async {
      final song = await _odeItems();
      final round = _ready(song, MusicItemLayer.melody, MusicStage.hold);
      expect(round.mode, PlayMode.hold);
      expect(round.speed, 0.5);
      expect(round.appNotes, isNotEmpty);

      final played = await playHeld(round);
      final result = played.result!;
      // No modo espera o resultado não tem `errors` (só o tempo real tem o
      // relatório): limpa é cada passo de primeira.
      expect(result.firstTry, isNotEmpty);
      expect(result.firstTry, everyElement(isTrue));
      expect(result.hits, result.total);
      expect(result.rewinds, isEmpty);
      expect(played.runner.practice.earlyReleases, 0);

      // O acompanhamento do app é tocado pelo motor, e alguma das suas notas
      // começa com o aluno ainda segurando uma nota da cápsula.
      final appPitches = {
        for (final e in PerformanceTrack.fromDocument(
          played.runner.document,
        ).events)
          if (round.appNotes.contains(e.id)) e.pitch,
      };
      final during = [
        for (final on in played.engine.scheduled)
          if ((on.status & 0xF0) == 0x90 &&
              on.d2 > 0 &&
              appPitches.contains(on.d1) &&
              played.holds.any((h) => on.at > h.pressAt && on.at < h.releaseAt))
            on,
      ];
      expect(during, isNotEmpty);
    }, skip: musicVerovioSkip);

    test(
      'soltando cedo de propósito nos passos 0 e 3, a rodada segue limpa: o '
      'que volta é a nota, sem erro nem volta, e a soltura é contada',
      () async {
        final song = await _odeItems();
        final round = _ready(song, MusicItemLayer.melody, MusicStage.hold);

        final played = await playHeld(round, releaseEarlyAt: {0, 3});
        final result = played.result!;
        expect(result.firstTry, everyElement(isTrue));
        expect(result.hits, result.total);
        expect(result.rewinds, isEmpty);
        expect(played.runner.practice.earlyReleases, 2);
        expect(
          [
            for (final h in played.holds)
              if (h.early) h.stepIndex,
          ],
          [0, 3],
        );
      },
      skip: musicVerovioSkip,
    );

    test('sem segurar (a tecla solta na hora), a rodada não acaba sozinha: a '
        'soltura cedo volta a música ao começo da nota e o aperto seguinte '
        'trava o relógio (o teto de voltas do _advanceTo)', () async {
      final song = await _odeItems();
      final round = _ready(song, MusicItemLayer.melody, MusicStage.hold);

      await expectLater(
        playPresses(
          round,
          (runner) => pianistPresses(runner, skip: round.appNotes),
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'mensagem',
            contains('o relógio não chegou'),
          ),
        ),
      );
    }, skip: musicVerovioSkip);
  });
}

/// A Ode lida como o pianista do LP13 lê (transposta), com o arquivo da rodada.
typedef _Items = ({MusicSongPlan plan, MusicRoundFile file});

Future<_Items> _odeItems() async {
  final file = File('$musicFixtures/src/ode.musicxml');
  final real = await realPlan(file);
  return (
    plan: real.plan,
    file: (
      bytes: Uint8List.fromList(file.readAsBytesSync()),
      fileName: 'ode.musicxml',
      transpose: real.transpose,
      minor: real.minor,
    ),
  );
}

/// A rodada montada do item ([layer], trecho 0, [stage]) de [song].
ScoreRound _ready(_Items song, MusicItemLayer layer, MusicStage stage) =>
    _readyOf(
      musicRound(
        plan: song.plan,
        file: song.file,
        item: MusicItem(layer: layer, section: 0, stage: stage),
      ),
    );

ScoreRound _readyOf(MusicItemRoundOutcome outcome) => switch (outcome) {
  MusicItemRoundReady(:final round) => round,
  MusicItemRoundRefused(:final reason) => throw StateError(
    'recusada: ${reason.text}',
  ),
};

/// A música [name] pelo catálogo (o MEI derivado do LM16, como no app): o plano
/// e o arquivo da rodada de cada camada.
Future<
  ({
    MusicSongPlan plan,
    Future<MusicRoundFile> Function({required bool fifth}) fileOf,
  })
>
_catalogSong(String name) async {
  final bytes = Uint8List.fromList(
    File('$musicFixtures/src/$name.musicxml').readAsBytesSync(),
  );
  final catalog = MusicCatalog(
    collection: MemoryMusicCollection(files: {'$name.musicxml': bytes}),
    reader: FixtureReader(),
    renderer: LibverovioRenderer(),
  );
  final hash = musicHash(bytes);
  await catalog.refresh();
  final summary = catalog.summaries.single;
  final plan = (await catalog.planOf(hash))!;
  Future<MusicRoundFile> fileOf({required bool fifth}) async => (
    bytes: (await catalog.roundBytesOf(hash, kMusicFreeLevel, fifth: fifth))!,
    fileName: musicDerivedName(summary.name),
    transpose: summary.transpose,
    minor: summary.minor,
  );
  return (plan: plan, fileOf: fileOf);
}

/// A peça de [plan] sem as notas da pauta de fá (pausas no lugar não importam:
/// o que conta é não haver nota nela).
MusicPiece _withoutLeftHand(MusicSongPlan plan) {
  final piece = plan.piece;
  return MusicPiece(
    measures: piece.measures,
    notes: [
      for (final note in piece.notes)
        if (note.staff != 2) note,
    ],
    keyFifths: piece.keyFifths,
    meters: piece.meters,
    ornamented: piece.ornamented,
    tempoBpm: piece.tempoBpm,
  );
}

/// LP25: toca [round] com o pianista simulado, errando uma vez a primeira nota do
/// aluno do compasso [measureOffset] compassos depois do primeiro da rodada. O
/// compasso então repete na escada: no degrau "só notas" o pianista toca passo a
/// passo, no modo espera; nos andamentos, as teclas no tempo. Cada aviso segura a
/// música e dura o tempo de verdade (`kRepeatNoticeDuration`): o pianista espera.
/// Depois da volta, toca certo. Devolve o resultado, as voltas (compasso e
/// instante) e o compasso do erro (a ocorrência de `ScoreTimeline.measures`).
Future<
  ({
    RoundResult result,
    List<(int, double)> rewound,
    int measure,
    ScoreRoundRunner runner,
    List<(bool, ScoreBand?)> repeatBands,
  })
>
_playWithEscada(ScoreRound round, {required int measureOffset}) async {
  final engine = FakeSoundEngine();
  final midi = FakeMidiInput();
  addTearDown(midi.dispose);
  final rewound = <(int, double)>[];
  final runner = ScoreRoundRunner(
    clock: SystemClock(),
    midiInput: midi,
    engine: engine,
    renderer: LibverovioRenderer(),
    autoTick: false,
    onRewind: (measure, startMs) => rewound.add((measure, startMs)),
  );
  addTearDown(runner.dispose);
  await runner.load(round);
  // A cada mudança da escada: se ela está ligada e a faixa amarela do compasso
  // que repete (a da partitura naquele instante, se houver).
  final repeatBands = <(bool, ScoreBand?)>[];
  runner.practice.ouvirEscadaSincrona((_) {
    final band = runner.bands!.bands.where(
      (b) => b.fill == kPracticeRepeatBandColor,
    );
    repeatBands.add((
      runner.practice.state.repeat != null,
      band.isEmpty ? null : band.single,
    ));
  });
  final timeline = runner.timeline;
  final range = runner.practice.range!;
  final first = timeline.measureIndexAt(range.startMs);
  final measure = first + measureOffset;
  final student = _studentOf(round);
  final slip = runner.track.events.firstWhere(
    (e) =>
        // Sem `studentRuns` (o Hanon), todas as notas são do aluno.
        (student.isEmpty || student.contains(e.id)) &&
        timeline.measureIndexAt(e.onMs) == measure &&
        !e.ornament,
  );
  final presses = pianistPresses(runner, skip: round.appNotes);

  final future = runner.start();
  var done = false;
  unawaited(future.whenComplete(() => done = true));

  void advanceTo(double ms) {
    final voltas = rewound.length;
    var guard = 0;
    while (!done &&
        runner.scheduler.isRunning &&
        rewound.length == voltas &&
        runner.scheduler.positionMs < ms) {
      engine.now += 0.005;
      runner.scheduler.pump();
      runner.practice.debugTick();
      if (guard++ > 1000000) throw StateError('não chegou a $ms ms');
    }
  }

  Future<void> tap(int pitch) async {
    midi.press(pitch, atSeconds: engine.now);
    await umaVoltaDaFila();
    midi.release(pitch, atSeconds: engine.now);
    await umaVoltaDaFila();
  }

  var slipped = false;
  var i = 0;
  var seen = 0;
  var guard = 0;
  while (!done) {
    if (guard++ > 100000) throw StateError('a escada não acabou');
    // Uma volta nova: as teclas recomeçam no começo do compasso que voltou.
    if (rewound.length != seen) {
      seen = rewound.length;
      final from = rewound.last.$2;
      i = presses.indexWhere((p) => p.atMs >= from - 1);
    }
    final status = runner.practice.state.repeat;
    if (status != null && status.notice != RepeatNotice.none) {
      // O aviso segura a música: o pianista espera o aviso acabar.
      await Future<void>.delayed(
        kRepeatNoticeDuration + const Duration(milliseconds: 100),
      );
      continue;
    }
    final waiting =
        round.mode == PlayMode.wait || (status?.rung.isWait ?? false);
    if (waiting) {
      final step = runner.practice.currentStep.state;
      if (step == null) {
        await umaVoltaDaFila();
        continue;
      }
      final voltas = rewound.length;
      advanceTo(step.onMs);
      if (rewound.length != voltas) continue;
      if (!slipped && step.notes.any((e) => e.id == slip.id)) {
        slipped = true;
        await tap(slip.pitch + 1);
        continue;
      }
      for (final e in step.notes) {
        midi.press(e.pitch, atSeconds: engine.now);
      }
      await umaVoltaDaFila();
      for (final e in step.notes) {
        midi.release(e.pitch, atSeconds: engine.now);
      }
      await umaVoltaDaFila();
    } else {
      if (i >= presses.length) {
        advanceTo(range.endMs + 1000);
        await umaVoltaDaFila();
        continue;
      }
      final press = presses[i];
      final voltas = rewound.length;
      advanceTo(press.atMs);
      if (rewound.length != voltas) continue;
      final scheduler = runner.scheduler;
      final at =
          engine.now +
          (press.atMs - scheduler.musicalAtDevice(engine.now)) /
              1000 /
              scheduler.speed;
      final wrong =
          !slipped &&
          press.pitch == slip.pitch &&
          (press.atMs - slip.onMs).abs() < 1;
      if (wrong) slipped = true;
      final pitch = wrong ? slip.pitch + 1 : press.pitch;
      midi.press(pitch, atSeconds: at);
      await umaVoltaDaFila();
      midi.release(pitch, atSeconds: at);
      await umaVoltaDaFila();
      i++;
    }
  }
  final result = await future;
  return (
    result: result!,
    rewound: rewound,
    measure: measure,
    runner: runner,
    repeatBands: repeatBands,
  );
}

/// LP25: a faixa amarela cobre o compasso que a escada repete, em toda volta, e
/// some na mesma mudança em que a escada acaba (a partitura volta à cor normal).
void _expectRepeatBand(
  List<(bool, ScoreBand?)> repeatBands,
  ScoreRoundRunner runner,
  int measure, {
  // O primeiro compasso do trecho que repete, quando é mais de um.
  int? from,
}) {
  final repeating = [
    for (final (on, band) in repeatBands)
      if (on) band,
  ];
  expect(repeating, isNotEmpty);
  expect(
    repeating,
    everyElement(isNotNull),
    reason: 'a escada toda tem a faixa',
  );
  expect(repeating.first!.noteIds, [
    for (var i = from ?? measure; i <= measure; i++)
      ...runner.timeline.measures[i].noteIds,
  ], reason: 'a faixa cobre o que repete');
  for (final (on, band) in repeatBands) {
    if (!on) expect(band, isNull, reason: 'acabou a escada, sem faixa');
  }
  expect(repeatBands.last.$2, isNull);
}

Uint8List _fixtureBytesOf(String name) => Uint8List.fromList(
  File('$musicFixtures/src/$name.musicxml').readAsBytesSync(),
);

/// A música [name] medida pelo catálogo (o caminho do app), com o resumo.
Future<({MusicCatalog catalog, String hash, MusicSummary summary})>
_catalogItems(String name) async {
  final bytes = _fixtureBytesOf(name);
  final catalog = MusicCatalog(
    collection: MemoryMusicCollection(files: {'$name.musicxml': bytes}),
    reader: FixtureReader(),
    renderer: LibverovioRenderer(),
  );
  await catalog.refresh();
  return (
    catalog: catalog,
    hash: musicHash(bytes),
    summary: catalog.summaries.single,
  );
}
