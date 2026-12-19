// O parabéns de uma camada feita (`music_celebration.dart`): o texto e as escolhas
// de cada camada, e a tela cheia com o confete.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_track/music_celebration.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';

const _melody = MusicItemCelebration(
  layer: MusicItemLayer.melody,
  songTitle: 'Ode',
  next: MusicItemLayer.bass,
);

Future<MusicCelebrationChoice?> _open(
  WidgetTester tester,
  MusicItemCelebration celebration,
  String button,
) async {
  MusicCelebrationChoice? result;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              result = await showMusicCelebration(context, celebration),
          child: const Text('abrir'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pump(const Duration(milliseconds: 500));
  // O confete e o troféu andam; a tela já mostra o texto e os botões.
  await tester.pump(const Duration(seconds: 2));
  await tester.ensureVisible(find.text(button));
  await tester.tap(find.text(button));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  group('o texto', () {
    test(
      'a melodia feita: parabéns, a música e o baixo como próxima camada',
      () {
        expect(_melody.title, 'Parabéns!');
        expect(_melody.headline, contains('Melodia'));
        expect(_melody.headline, contains('“Ode”'));
        expect(_melody.question, contains('Melodia + baixo'));
        expect(_melody.nextLabel, 'Ir para “Melodia + baixo”');
      },
    );

    test('o baixo feito oferece a quinta', () {
      const c = MusicItemCelebration(
        layer: MusicItemLayer.bass,
        songTitle: 'Ode',
        next: MusicItemLayer.fifth,
      );
      expect(c.title, 'Parabéns!');
      expect(c.headline, contains('Melodia + baixo'));
      expect(c.nextLabel, 'Ir para “Melodia + baixo + quinta”');
    });

    test('a última camada feita é a música completa, sem próxima camada', () {
      const c = MusicItemCelebration(
        layer: MusicItemLayer.original,
        songTitle: 'Ode',
      );
      expect(c.title, 'Música completa!');
      expect(c.nextLabel, isNull);
      expect(c.question, contains('outra música'));
    });

    test('a comemoração aparece no texto quando a camada a fechou', () {
      const c = MusicItemCelebration(
        layer: MusicItemLayer.melody,
        songTitle: 'Ode',
        milestone: 'Comemoração: 3 camadas feitas',
      );
      expect(c.milestone, 'Comemoração: 3 camadas feitas');
    });
  });

  group('a tela', () {
    testWidgets('"Ir para" a próxima camada devolve a próxima camada', (
      tester,
    ) async {
      final result = await _open(tester, _melody, 'Ir para “Melodia + baixo”');
      expect(result, MusicCelebrationChoice.nextLayer);
    });

    testWidgets('"Escolher outra música" devolve a outra música', (
      tester,
    ) async {
      final result = await _open(tester, _melody, 'Escolher outra música');
      expect(result, MusicCelebrationChoice.otherSong);
    });

    testWidgets('sem próxima camada, "Ficar aqui" volta ao painel', (
      tester,
    ) async {
      const c = MusicItemCelebration(
        layer: MusicItemLayer.original,
        songTitle: 'Ode',
      );
      final result = await _open(tester, c, 'Ficar aqui');
      expect(result, MusicCelebrationChoice.stay);
    });

    testWidgets('mostra a comemoração quando a camada a fechou', (
      tester,
    ) async {
      const c = MusicItemCelebration(
        layer: MusicItemLayer.melody,
        songTitle: 'Ode',
        next: MusicItemLayer.bass,
        milestone: 'Comemoração: 3 camadas feitas',
      );
      await tester.pumpWidget(
        const MaterialApp(home: MusicCelebrationScreen(celebration: c)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Comemoração: 3 camadas feitas'), findsOneWidget);
      expect(find.text('Parabéns!'), findsOneWidget);
      // O confete para sozinho: nada de animação infinita.
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
    });
  });
}
