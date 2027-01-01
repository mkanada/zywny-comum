// LP24.6: o progresso da linha de "Minhas músicas" (`MusicSongLine`). Resumos à mão, sem o Verovio. (LP24.8: saíram o selo e os
// treinos da linha do LP23.)
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_limits.dart';
import 'package:zywny_comum/leitura/music_reading/music_summary.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';
import 'package:zywny_comum/leitura/music_track/music_line.dart';
import 'package:zywny_comum/leitura/music_track/music_track_state.dart';

void main() {
  group('LP24.6: o progresso da linha', () {
    /// Uma música de [sections] trechos, com cifras (sem `bassBlock`) e
    /// transposta (`transpose` 2): as cinco camadas.
    MusicSummary song(int sections, {String? bassBlock}) => MusicSummary(
      hash: 'p',
      name: 'p.musicxml',
      version: kMusicMeterVersion,
      transpose: '2',
      tonicPc: 0,
      minor: false,
      meters: const ['4/4'],
      measures: 8 * sections,
      rejections: const [],
      sectionLevels: [for (var i = 0; i < sections; i++) kMusicFreeLevel],
      servedLevels: const [kMusicFreeLevel],
      lacks: const {},
      lines: const [],
      bassBlock: bassBlock,
    );

    Set<String> keysOf(MusicItemLayer layer, int sections) => {
      for (final item in musicItemsOf(
        layer,
        sections: sections,
        hasWhole: sections > 1,
      ))
        item.key,
    };

    test('sem nada feito: 0 de 5 camadas, 0 de 90 etapas (2 trechos e a '
        'inteira, nas cinco camadas, seis etapas cada)', () {
      final p = musicSongProgressOf(song(2), const {})!;
      expect(p.layers, 5);
      expect(p.layersDone, 0);
      expect(p.stages, 5 * 3 * 6);
      expect(p.stagesDone, 0);
      expect(musicLayersProgressText(p), '0 de 5 camadas');
      expect(musicStagesProgressText(p), '0 de 90 etapas');
    });

    test(
      'a melodia inteira feita e uma etapa do baixo: 1 camada, 19 etapas',
      () {
        final done = {
          ...keysOf(MusicItemLayer.melody, 2),
          const MusicItem(
            layer: MusicItemLayer.bass,
            section: 0,
            stage: MusicStage.notes,
          ).key,
        };
        final p = musicSongProgressOf(song(2), done)!;
        expect(p.layersDone, 1);
        expect(p.stagesDone, 19);
        expect(p.share, closeTo(19 / 90, 1e-9));
      },
    );

    test('um trecho só não tem a música inteira; sem cifras, só a melodia', () {
      final p = musicSongProgressOf(
        song(1, bassBlock: 'sem cifras'),
        keysOf(MusicItemLayer.melody, 1),
      )!;
      expect(p.layers, 1);
      expect(p.stages, 6);
      expect(p.layersDone, 1);
      expect(musicLayersProgressText(p), '1 de 1 camada');
    });

    test('a etapa de uma camada que a música não tem não conta', () {
      final p = musicSongProgressOf(
        song(1, bassBlock: 'sem cifras'),
        keysOf(MusicItemLayer.bass, 1),
      )!;
      expect(p.stagesDone, 0);
    });

    test(
      'a música que não serve não tem progresso; as linhas leem o estado',
      () {
        final refused = MusicSummary.error('x.musicxml', 'x', 'boom');
        expect(musicSongProgressOf(refused, const {}), isNull);
        final state = const MusicTrackState().markDone(
          'p',
          const MusicItem(
            layer: MusicItemLayer.melody,
            section: 0,
            stage: MusicStage.s50,
          ),
        );
        final lines = musicSongLinesOf([song(2), refused], state);
        // A etapa s50 conta a notas e duração feita junto (ND10).
        expect(lines.first.progress!.stagesDone, 2);
        expect(lines.last.progress, isNull);
      },
    );

    test('a música que não serve não tem progresso', () {
      final refused = MusicSummary.error('x.musicxml', 'x', 'boom');
      expect(musicSongProgressOf(refused, const {}), isNull);
    });
  });
}
