// LP24.1: o estado novo da trilha (a música da vez, as tocadas e os itens feitos
// por música), com a leitura tolerante do JSON do LP23. Dart puro.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/music_track/music_track_state.dart';

const _melodyS50 = MusicItem(
  layer: MusicItemLayer.melody,
  section: 0,
  stage: MusicStage.s50,
);

/// O JSON que o LP23 (`MusicTrackState`) grava: tem música da vez, tocadas,
/// trecho, etapa, feitas por nível, andamentos e camadas.
const _lp23Json = {
  'hash': 'abc',
  'section': 2,
  'stage': 'q50',
  'done': {
    '1': ['abc', 'def'],
  },
  'played': ['abc', 'def'],
  'speeds': {'abc': 0.8, 'abc/bass': 0.7},
  'layers': {
    'abc': ['melody', 'bass'],
  },
};

void main() {
  group('a leitura', () {
    test('nulo, texto e lista não dão erro: o estado vazio', () {
      for (final json in [null, 'texto', 3, <Object?>[]]) {
        final state = MusicTrackState.fromJson(json);
        expect(state.hash, isNull);
        expect(state.played, isEmpty);
        expect(state.done, isEmpty);
      }
    });

    test('o JSON do LP23: a música da vez e as tocadas passam; o progresso '
        'cai, sem erro', () {
      final state = MusicTrackState.fromJson(_lp23Json);
      expect(state.hash, 'abc');
      expect(state.played, {'abc', 'def'});
      expect(state.done, isEmpty);
      expect(state.isDone('abc', _melodyS50), isFalse);
    });

    test('campos de tipo errado caem um a um', () {
      final state = MusicTrackState.fromJson({
        'hash': 3,
        'played': 'abc',
        'feitos': 'nada',
      });
      expect(state.hash, isNull);
      expect(state.played, isEmpty);
      expect(state.done, isEmpty);
    });

    test('só entram os itens que leem como item; hash vazio e lista '
        'estragada caem', () {
      final state = MusicTrackState.fromJson({
        'feitos': {
          'abc': [
            'melody/0/notes',
            'q25/0/notes',
            'melody/0/s50',
            7,
            'melody/01/s50',
            '',
          ],
          '': ['melody/0/notes'],
          'xyz': 'nope',
          'vazia': <Object?>[],
        },
      });
      expect(state.done.keys, ['abc']);
      // A `hold` aparece em `doneOf` por causa do s50 (ND10).
      expect(state.doneOf('abc'), {
        'melody/0/notes',
        'melody/0/s50',
        'melody/0/hold',
      });
    });

    test('o JSON guardado pelo próprio estado volta igual', () {
      final state = const MusicTrackState()
          .choose('abc')
          .markDone('abc', _melodyS50)
          .markDone('def', _melodyS50);
      final again = MusicTrackState.fromJson(
        jsonDecode(jsonEncode(state.toJson())),
      );
      expect(again.hash, 'abc');
      expect(again.played, {'abc'});
      expect(again.doneOf('abc'), {_melodyS50.key, 'melody/0/hold'});
      expect(again.doneOf('def'), {_melodyS50.key, 'melody/0/hold'});
    });
  });

  group('as trocas', () {
    test('escolher a música põe a da vez e a entrega às tocadas', () {
      final state = const MusicTrackState().choose('abc');
      expect(state.hash, 'abc');
      expect(state.played, {'abc'});
      expect(state.choose('def').played, {'abc', 'def'});
    });

    test('a última música treinada não conta como tocada', () {
      final state = const MusicTrackState().withLast('abc');
      expect(state.hash, 'abc');
      expect(state.played, isEmpty);
      expect(state.withLast('def').hash, 'def');
    });

    test(
      'marcar um item feito é por música, e marcar de novo não muda nada',
      () {
        final state = const MusicTrackState()
            .markDone('abc', _melodyS50)
            .markDone('abc', _melodyS50);
        expect(state.isDone('abc', _melodyS50), isTrue);
        expect(state.doneOf('abc'), {_melodyS50.key, 'melody/0/hold'});
        expect(state.isDone('def', _melodyS50), isFalse);
      },
    );

    test('largar a música da vez não apaga o que foi feito nem as tocadas', () {
      final state = const MusicTrackState()
          .choose('abc')
          .markDone('abc', _melodyS50)
          .drop();
      expect(state.hash, isNull);
      expect(state.played, {'abc'});
      expect(state.isDone('abc', _melodyS50), isTrue);
    });

    test('marcar um item não muda a música da vez', () {
      final state = const MusicTrackState()
          .choose('abc')
          .markDone('def', _melodyS50);
      expect(state.hash, 'abc');
    });
  });

  group('a notas e duração (ND10): quem já fez uma etapa de tempo real', () {
    const hold = MusicItem(
      layer: MusicItemLayer.melody,
      section: 0,
      stage: MusicStage.hold,
    );

    MusicTrackState withDone(List<String> keys) => MusicTrackState.fromJson({
      'feitos': {'abc': keys},
    });

    test('com o trecho feito só em 75%, a notas e duração também está feita, '
        'e o JSON não ganha a chave', () {
      final state = withDone(['melody/0/s75']);
      expect(state.isDone('abc', hold), isTrue);
      expect(state.doneOf('abc'), {'melody/0/s75', 'melody/0/hold'});
      expect(state.toJson()['feitos'], {
        'abc': ['melody/0/s75'],
      }, reason: 'a chave implícita é só para quem pergunta');
    });

    test('só com o "só notas" feito, a notas e duração não está feita', () {
      final state = withDone(['melody/0/notes']);
      expect(state.isDone('abc', hold), isFalse);
      expect(state.doneOf('abc'), {'melody/0/notes'});
    });

    test('a música inteira também: a "inteira" de tempo real conta a hold da '
        'inteira', () {
      final state = withDone(['melody/inteira/s50']);
      const wholeHold = MusicItem(
        layer: MusicItemLayer.melody,
        stage: MusicStage.hold,
      );
      expect(state.isDone('abc', wholeHold), isTrue);
    });

    test('um progresso antigo, com as etapas de tempo real e o só notas, '
        'deixa o trecho feito', () {
      final state = withDone([
        'melody/0/notes',
        'melody/0/s50',
        'melody/0/s75',
        'melody/0/s90',
        'melody/0/s100',
      ]);
      expect(
        musicSectionDone(state.doneOf('abc'), MusicItemLayer.melody, 0),
        isTrue,
      );
      expect(
        musicSectionDone(state.doneOf('abc'), MusicItemLayer.melody, 1),
        isFalse,
      );
    });

    test('fazer a notas e duração grava a chave de verdade, só quando o aluno '
        'a fez', () {
      final state = withDone(['melody/0/s75']).markDone('abc', hold);
      expect(state.toJson()['feitos'], {
        'abc': ['melody/0/hold', 'melody/0/s75'],
      });
      expect(state.isDone('abc', hold), isTrue);
    });
  });

  test('a gravação não tem os campos do LP23', () {
    final json = const MusicTrackState().choose('abc').toJson();
    expect(json.keys, containsAll(['hash', 'played', 'feitos']));
    for (final old in ['section', 'stage', 'done', 'speeds', 'layers']) {
      expect(json.containsKey(old), isFalse, reason: old);
    }
  });

  group('o store (LP24.5)', () {
    setUp(() {
      MusicTrackStore.debugReset();
    });

    test(
      'grava e lê de volta, na chave nova; o estado do LP23 não é lido',
      () async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'music_track_state': jsonEncode(_lp23Json),
            });
        final store = MusicTrackStore();
        expect((await store.load()).done, isEmpty);
        final state = const MusicTrackState().markDone('abc', _melodyS50);
        expect(await store.save(state), isTrue);
        MusicTrackStore.debugReset();
        final again = await MusicTrackStore().load();
        expect(again.isDone('abc', _melodyS50), isTrue);
        expect(MusicTrackStore.key, 'music_items_state');
      },
    );

    test(
      'JSON estragado volta ao vazio, e a gravação seguinte o troca',
      () async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              MusicTrackStore.key: '{não é json',
            });
        final store = MusicTrackStore();
        expect((await store.load()).done, isEmpty);
        expect(await store.save(const MusicTrackState()), isTrue);
      },
    );
  });
}
