// LP24.1: o modelo novo da trilha (camadas, etapas, o item e a chave, as regras de
// "feito" e as camadas da música). Dart puro, sem Verovio: o resumo é à mão.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_summary.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_course_format/course_model.dart';

MusicSummary _summary({
  String? bassBlock,
  String transpose = '0',
  bool written = false,
}) => MusicSummary(
  hash: 'h',
  name: 'h.musicxml',
  version: kMusicMeterVersion,
  bassBlock: bassBlock,
  transpose: transpose,
  tonicPc: 0,
  minor: false,
  meters: const ['4/4'],
  measures: 8,
  rejections: const [],
  sectionLevels: const [kMusicFreeLevel],
  firstLevel: 1,
  servedLevels: const [kMusicFreeLevel],
  lacks: const {},
  lines: const [],
  hasWrittenAccompaniment: written,
);

void main() {
  group('camadas e etapas', () {
    test('as cinco camadas e as seis etapas, na ordem', () {
      expect(MusicItemLayer.values.map((l) => l.name), [
        'melody',
        'bass',
        'fifth',
        'all',
        'original',
      ]);
      expect(MusicStage.values.map((s) => s.name), [
        'notes',
        'hold',
        's50',
        's75',
        's90',
        's100',
      ]);
    });

    test('o andamento: 50, 75, 90 e 100%; o só notas não tem; a notas e '
        'duração tem o de 50%', () {
      expect(kMusicStageSpeeds, [0.5, 0.75, 0.9, 1.0]);
      expect(MusicStage.notes.speed, isNull);
      expect(MusicStage.hold.speed, 0.5);
      expect(
        [
          for (final stage in MusicStage.values)
            if (stage.speed != null) stage.speed,
        ],
        [0.5, 0.5, 0.75, 0.9, 1.0],
      );
    });

    test('o modo da rodada: só notas espera, notas e duração segura, as '
        'outras tocam', () {
      expect(MusicStage.notes.mode, PlayMode.wait);
      expect(MusicStage.hold.mode, PlayMode.hold);
      expect([
        for (final stage in MusicStage.values)
          if (stage != MusicStage.notes && stage != MusicStage.hold) stage.mode,
      ], everyElement(PlayMode.realtime));
    });

    test('duas passadas limpas seguidas', () {
      expect(kMusicCleanStreak, 2);
    });
  });

  group('o item e a chave de gravação', () {
    test('a chave é camada/trecho/etapa; a música inteira é inteira', () {
      const first = MusicItem(
        layer: MusicItemLayer.melody,
        section: 0,
        stage: MusicStage.s50,
      );
      expect(first.key, 'melody/0/s50');
      const whole = MusicItem(
        layer: MusicItemLayer.original,
        stage: MusicStage.s100,
      );
      expect(whole.key, 'original/inteira/s100');
    });

    test('a chave lê o próprio item de volta, e só a forma canônica', () {
      final items = [
        for (final layer in MusicItemLayer.values)
          for (final section in [0, 1, 12, null])
            for (final stage in MusicStage.values)
              MusicItem(layer: layer, section: section, stage: stage),
      ];
      for (final item in items) {
        expect(MusicItem.tryParse(item.key), item, reason: item.key);
      }
      for (final bad in [
        'melody/0',
        'melody/0/s25',
        'melody/0/q25',
        'nada/0/notes',
        'melody/-1/notes',
        'melody/x/notes',
        'melody/01/notes',
        'melody/+1/notes',
        'melody/inteira/full',
        '',
      ]) {
        expect(MusicItem.tryParse(bad), isNull, reason: bad);
      }
    });

    test('itens iguais são iguais, e a chave é o que os diferencia', () {
      const a = MusicItem(
        layer: MusicItemLayer.bass,
        section: 2,
        stage: MusicStage.notes,
      );
      final b = MusicItem.tryParse('bass/2/notes');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(
        a,
        isNot(
          const MusicItem(
            layer: MusicItemLayer.bass,
            section: 2,
            stage: MusicStage.s50,
          ),
        ),
      );
    });
  });

  test('a chave da etapa notas e duração lê como item', () {
    final hold = MusicItem.tryParse('melody/0/hold');
    expect(hold, isNotNull);
    expect(hold!.stage, MusicStage.hold);
    expect(hold.section, 0);
    expect(hold.stage.mode, PlayMode.hold);
  });

  group('os itens de uma camada', () {
    test('cada trecho com as seis etapas, e a música inteira no fim', () {
      final items = musicItemsOf(
        MusicItemLayer.fifth,
        sections: 2,
        hasWhole: true,
      );
      expect(items, hasLength(18));
      expect(items.first.key, 'fifth/0/notes');
      expect(items[1].key, 'fifth/0/hold');
      expect(items[5].key, 'fifth/0/s100');
      expect(items[6].key, 'fifth/1/notes');
      expect(items.last.key, 'fifth/inteira/s100');
    });

    test('sem a música inteira, só os trechos; sem trecho, nenhum item', () {
      expect(
        musicItemsOf(MusicItemLayer.melody, sections: 3, hasWhole: false),
        hasLength(18),
      );
      expect(
        musicItemsOf(MusicItemLayer.melody, sections: 0, hasWhole: false),
        isEmpty,
      );
    });
  });

  group('o que está feito', () {
    const s50 = MusicItem(
      layer: MusicItemLayer.melody,
      section: 0,
      stage: MusicStage.s50,
    );

    test('uma etapa feita não faz o trecho, nem a camada', () {
      final done = {s50.key};
      expect(musicItemDone(done, s50), isTrue);
      expect(musicSectionDone(done, MusicItemLayer.melody, 0), isFalse);
      expect(
        musicLayerDone(
          done,
          MusicItemLayer.melody,
          sections: 1,
          hasWhole: false,
        ),
        isFalse,
      );
    });

    test('o trecho está feito com as suas seis etapas, e só com elas', () {
      final sixOfSection0 = {
        for (final stage in MusicStage.values)
          MusicItem(layer: MusicItemLayer.melody, section: 0, stage: stage).key,
      };
      expect(musicSectionDone(sixOfSection0, MusicItemLayer.melody, 0), isTrue);
      expect(
        musicSectionDone(sixOfSection0, MusicItemLayer.melody, 1),
        isFalse,
      );
      // As etapas de outra camada não contam para esta.
      expect(musicSectionDone(sixOfSection0, MusicItemLayer.bass, 0), isFalse);
    });

    test('a música inteira é um trecho a mais, com as suas seis etapas', () {
      final sectionsDone = {
        for (final item in musicItemsOf(
          MusicItemLayer.melody,
          sections: 2,
          hasWhole: false,
        ))
          item.key,
      };
      expect(
        musicLayerDone(
          sectionsDone,
          MusicItemLayer.melody,
          sections: 2,
          hasWhole: true,
        ),
        isFalse,
        reason: 'a inteira entra na camada e ainda não foi feita',
      );
      expect(
        musicSectionDone(sectionsDone, MusicItemLayer.melody, null),
        isFalse,
      );
      final all = {
        for (final item in musicItemsOf(
          MusicItemLayer.melody,
          sections: 2,
          hasWhole: true,
        ))
          item.key,
      };
      expect(
        musicLayerDone(all, MusicItemLayer.melody, sections: 2, hasWhole: true),
        isTrue,
      );
    });

    test('sem a inteira, a camada se fecha só com os trechos', () {
      final done = {
        for (final item in musicItemsOf(
          MusicItemLayer.bass,
          sections: 2,
          hasWhole: false,
        ))
          item.key,
      };
      expect(
        musicLayerDone(done, MusicItemLayer.bass, sections: 2, hasWhole: false),
        isTrue,
      );
      expect(
        musicLayerDone(done, MusicItemLayer.bass, sections: 0, hasWhole: false),
        isFalse,
        reason: 'sem trecho não há camada feita',
      );
    });
  });

  group('as camadas que a música tem', () {
    test(
      'com cifras, acompanhamento escrito e transposição: todas as cinco',
      () {
        expect(musicItemLayersOf(_summary(transpose: '-2', written: true)), [
          MusicItemLayer.melody,
          MusicItemLayer.bass,
          MusicItemLayer.fifth,
          MusicItemLayer.all,
          MusicItemLayer.original,
        ]);
      },
    );

    test('sem transposição não há a camada original', () {
      expect(
        musicItemLayersOf(_summary(transpose: '0', written: true)),
        isNot(contains(MusicItemLayer.original)),
      );
    });

    test('só melodia e cifras: baixo, quinta e todas (geradas)', () {
      expect(musicItemLayersOf(_summary(transpose: '3', written: false)), [
        MusicItemLayer.melody,
        MusicItemLayer.bass,
        MusicItemLayer.fifth,
        MusicItemLayer.all,
        MusicItemLayer.original,
      ]);
    });

    test('sem cifras e com acompanhamento escrito: melodia e todas', () {
      expect(
        musicItemLayersOf(
          _summary(bassBlock: 'sem cifras', transpose: '1', written: true),
        ),
        [MusicItemLayer.melody, MusicItemLayer.all, MusicItemLayer.original],
      );
    });

    test('sem cifras nem acompanhamento escrito: só a melodia, mesmo '
        'transposta', () {
      expect(
        musicItemLayersOf(
          _summary(bassBlock: 'sem cifras', transpose: '1', written: false),
        ),
        [MusicItemLayer.melody],
      );
    });
  });
}
