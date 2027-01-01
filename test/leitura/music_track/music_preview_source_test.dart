// LP23.8d: o "Ouvir" da lista (`MusicPreviewSource`, `musicListenOf`): a música da
// própria linha, na tela do exercício, só ouvindo. A coleção é a da Ode, do
// "menor", da introdução e da recusa (o corte), medidas pelo Verovio de verdade
// (com `FixtureReader`); sem a `libverovio.so` esses testes são pulados.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_summary.dart';
import 'package:zywny_comum/leitura/music_track/music_catalog.dart';
import 'package:zywny_comum/leitura/music_track/music_collection_memory.dart';
import 'package:zywny_comum/leitura/music_track/music_preview_source.dart';
import 'package:zywny_comum/leitura/music_track/music_texts.dart';
import 'package:zywny_comum/leitura/music_track/music_track_state.dart';
import 'package:zywny_course_format/course_model.dart' show PlayMode;

import '../music_reading/music_support.dart';
import '../support/render_helper.dart';
import 'support/fixture_reader.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';
import 'package:zywny_comum/leitura/music_track/music_layers_progress.dart';

Uint8List _fixtureBytes(String name) =>
    File('$musicFixtures/src/$name.musicxml').readAsBytesSync();

/// A coleção dos testes, medida pelo Verovio (o `refresh` do catálogo).
Future<MusicCatalog> _catalog() async {
  final catalog = MusicCatalog(
    collection: MemoryMusicCollection(
      files: {
        'ode.musicxml': _fixtureBytes('ode'),
        'intro.musicxml': _fixtureBytes('intro'),
        'menor.musicxml': _fixtureBytes('menor'),
        'corte.musicxml': _fixtureBytes('corte'),
      },
    ),
    reader: FixtureReader(),
    renderer: LibverovioRenderer(),
  );
  await catalog.refresh();
  return catalog;
}

MusicSummary _songNamed(MusicCatalog catalog, String name) =>
    catalog.summaries.firstWhere((s) => s.name == name);

/// A fonte do "Ouvir" de [name] (a música tem de poder tocar).
Future<MusicPreviewSource> _listenOf(MusicCatalog catalog, String name) async {
  final listen = await musicListenOf(_songNamed(catalog, name), catalog);
  expect(listen.refusal, isNull);
  return listen.source! as MusicPreviewSource;
}

/// O nome do arquivo de uma rodada da prévia (é a música da linha).
String _fileOf(ExerciseRound round) => (round as ScoreRound).fileName;

void main() {
  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('o motivo de não tocar, pelo resumo: o arquivo que não lê', () {
    final summary = MusicSummary.error('quebrado.musicxml', 'h-q', 'x');
    expect(
      musicListenRefusalOf(summary),
      'Não dá para ouvir esta música: não deu para ler o arquivo.',
    );
  });

  group('o "Ouvir", com o Verovio', () {
    test('a música da linha vira a fonte, só ouvindo, sem teclado', () async {
      final catalog = await _catalog();
      final song = _songNamed(catalog, 'intro.musicxml');
      final source = await _listenOf(catalog, 'intro.musicxml');
      final round = await source.nextRound(Random(1));

      expect(source.title, musicTitleOf(song));
      expect(source.listenOnly, isTrue);
      expect(source.needsMidi, isFalse);
      expect(source.canViewWithoutKeyboard, isTrue);
      expect(source.isRealtime, isTrue);
      expect(source.isQuestion, isFalse);
      expect(source.nextRoundLabel, 'Reiniciar');
      expect(source.canRepeatRound, isTrue);
      expect(source.courseUseOf(round), isNotNull);
    }, skip: musicVerovioSkip);

    test('a rodada é a música inteira, no andamento escrito, com a parte do '
        'aluno em azul', () async {
      final catalog = await _catalog();
      final source = await _listenOf(catalog, 'intro.musicxml');
      final round = await source.nextRound(Random(1)) as ScoreRound;
      final plan = (await catalog.planOf(
        _songNamed(catalog, 'intro.musicxml').hash,
      ))!;

      expect(round.mode, PlayMode.realtime);
      expect(round.speed, 1.0);
      expect(round.measures!.from, plan.wholeBars.from);
      expect(round.measures!.to, plan.wholeBars.to);
      expect({
        for (final run in round.studentRuns) ...run,
      }, plan.wholeStudentIds(kMusicFreeLevel));
    }, skip: musicVerovioSkip);

    test('"Reiniciar" e "Ouvir de novo" tocam a mesma música', () async {
      final catalog = await _catalog();
      final source = await _listenOf(catalog, 'menor.musicxml');
      final first = _fileOf(await source.nextRound(Random(1)));
      expect(first, 'menor.mei');
      expect(_fileOf(await source.nextRound(Random(2))), first);
      expect(_fileOf(await source.repeatRound()), first);
    }, skip: musicVerovioSkip);

    test(
      'a prévia não grava nada: nem o progresso, nem a música da vez',
      () async {
        final catalog = await _catalog();
        final source = await _listenOf(catalog, 'ode.musicxml');
        final trackBefore = jsonEncode(
          (await MusicTrackStore().load()).toJson(),
        );
        final progressBefore = await MusicLayersStore().load();
        await source.nextRound(Random(1));
        await source.repeatRound();
        await source.recordRound(const RoundResult(hits: 4, total: 4));
        expect(
          jsonEncode((await MusicTrackStore().load()).toJson()),
          trackBefore,
        );
        expect(await MusicLayersStore().load(), progressBefore);
      },
      skip: musicVerovioSkip,
    );

    test('a música com duas dificuldades raras também toca', () async {
      final catalog = await _catalog();
      final listen = await musicListenOf(
        _songNamed(catalog, 'corte.musicxml'),
        catalog,
      );
      expect(listen.refusal, isNull);
      final round = await listen.source!.nextRound(Random(1)) as ScoreRound;
      expect(round.studentRuns, isNotEmpty);
    }, skip: musicVerovioSkip);
  });
}
