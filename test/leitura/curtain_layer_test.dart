// EX22 — a cortina do `play-score` em tempo real (lib/leitura/course/ui/curtain_layer.dart)
// sobre uma partitura de verdade: o compasso já tocado some, e o seguinte só
// aparece no último tempo do atual. Uma partitura por arquivo de teste de widget.
import 'package:zywny_clock/zywny_clock.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/leitura/course/ui/curtain_layer.dart';

import 'support/render_helper.dart';

final _twinkle = File(
  'test/leitura/fixtures/cursos/repertorio/media/twinkle.musicxml',
);

void main() {
  testWidgets('o compasso 1 some quando o cursor passa ao 2, e o 3 só aparece '
      'no último tempo do 2', (tester) async {
    final bytes = _twinkle.readAsBytesSync();
    final doc = await tester.runAsync(
      () => renderBytes(bytes, 'twinkle.musicxml'),
    );
    final controller = ScoreCubit(document: doc!);
    final player = ScorePlayer(document: doc, controller: controller);
    final timeline = player.timeline;
    final measures = timeline.measures;
    expect(measures.length, greaterThanOrEqualTo(3));

    // Os compassos cobertos (índices), como a cortina os pinta.
    var covered = <int>{};
    await tester.pumpWidget(
      MaterialApp(
        home: CurtainLayer(
          player: player,
          timeline: timeline,
          builder: (ids, overlay) => Builder(
            builder: (context) {
              final hidden = <int>{};
              var index = 0;
              for (final id in ids) {
                if (overlay != null &&
                    overlay(context, id, Rect.zero) != null) {
                  hidden.add(index);
                }
                index++;
              }
              covered = hidden;
              return const SizedBox.shrink();
            },
          ),
          clock: SystemClock(),
        ),
      ),
    );

    // Um instante do compasso [index] (base 0), a [frac] do caminho dele.
    Future<void> at(int index, double frac) async {
      final m = measures[index];
      final ms = m.startMs + (m.endMs - m.startMs) * frac;
      player.seek(Duration(microseconds: (ms * 1000).round()));
      // Os destaques do player são animados: deixa acabar antes de checar.
      await tester.pump(const Duration(seconds: 1));
    }

    // No começo do 1, o 2 já fica coberto até o último tempo do 1.
    await at(0, 0.1);
    expect(covered, {1});

    // No meio do 2 (antes do último tempo): o 1 some, e o 3 fica coberto.
    await at(1, 0.3);
    expect(covered, {0, 2}, reason: 'o 1 já tocado; o 3 espera o tempo forte');

    // No último tempo do 2: o 3 aparece, e o 2 (o atual) segue à vista.
    await at(1, 0.9);
    expect(covered, {0}, reason: 'só o 1 continua coberto');
    expect(covered, isNot(contains(1)));
    // Os destaques do player são animados por um `Ticker`: solta o player antes
    // de desmontar a árvore, senão a animação fica pendente no fim do teste.
    player.close();
    controller.close();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }, skip: !verovioAvailable);
}
