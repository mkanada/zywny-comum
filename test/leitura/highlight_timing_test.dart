// O destaque das notas na leitura em tempo real, reproduzido a partir de um
// relatório de bug (2026-11-06, Leitura 1b, "o tempo de destaque das notas
// não é consistente"): a mesma partitura e as mesmas teclas, nos mesmos
// instantes, pelo `ScoreRoundRunner` e um `ScorePlayer` ligados como na
// `ExerciseScreen` (`_buildPlayer` e `followRound`). A cada quadro (16 ms) o teste
// lê a cor de cada nota e monta a linha do tempo do destaque.
//
// Os dados ficam em test/fixtures/destaque/: o MusicXML do relatório
// (`anexos/exercicio.musicxml`) e os toques do log (`[nota] on/off`), em ms
// musicais (0 = o 1.º tempo).
//
// `ZYWNY_DESTAQUE=1 flutter test test/leitura/highlight_timing_test.dart` imprime a
// linha do tempo de cada nota.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';
import 'package:zywny_audio/audio_playback_clock.dart';
import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_comum/practice/practice_colors.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'support/practice_fakes.dart';
import 'support/render_helper.dart';

/// Um toque do log: [ms] musical, tecla, apertou ou soltou.
typedef Touch = ({double ms, int pitch, bool on, int velocity});

/// Um trecho em que a nota ficou numa cor ([kind]: o nome da cor mais perto).
typedef Span = ({String kind, double from, double to});

/// As cores que a pauta usa no treino, para dar nome à cor lida.
const _named = <String, Color>{
  'azul': kPracticePendingColor,
  'verde': kPracticeCorrectColor,
  'ambar': kPracticeOffBeatColor,
  'cinza': kPracticeMissedColor,
  'vermelho': kPracticeWrongColor,
};

/// O nome da cor de destaque em que [c] está: o fade vai em linha reta da
/// base (o preto da nota) até a cor de destaque, então vale a cor cuja reta
/// passa mais perto de [c]. Abaixo de metade do caminho conta como apagada.
String? _kind(Color? c) {
  if (c == null) return null;
  String? best;
  var bestD = double.infinity;
  var bestT = 0.0;
  for (final e in _named.entries) {
    final n = e.value;
    final len = n.r * n.r + n.g * n.g + n.b * n.b;
    final t = ((c.r * n.r + c.g * n.g + c.b * n.b) / len).clamp(0.0, 1.0);
    final dr = c.r - t * n.r, dg = c.g - t * n.g, db = c.b - t * n.b;
    final d = dr * dr + dg * dg + db * db;
    if (d < bestD) {
      bestD = d;
      best = e.key;
      bestT = t;
    }
  }
  return bestT >= 0.5 ? best : null;
}

/// O resultado da reprodução: os trechos de cor de cada nota, os veredictos
/// e a posição musical de cada nota.
class HighlightTrace {
  final Map<String, List<Span>> spans = {};
  final Map<String, double> onMs = {};
  final Map<String, int> pitch = {};

  String describe() {
    final ids = onMs.keys.toList()
      ..sort((a, b) => onMs[a]!.compareTo(onMs[b]!));
    final out = StringBuffer();
    for (final id in ids) {
      final parts = [
        for (final s in spans[id] ?? const <Span>[])
          '${s.kind} ${s.from.toStringAsFixed(0)}–${s.to.toStringAsFixed(0)} '
              '(${(s.to - s.from).toStringAsFixed(0)} ms)',
      ];
      out.writeln(
        '$id (${pitch[id]}, ${onMs[id]!.toStringAsFixed(0)} ms): '
        '${parts.isEmpty ? 'nada' : parts.join(', ')}',
      );
    }
    return out.toString();
  }
}

List<Touch> _touches(String path) {
  final json = jsonDecode(File(path).readAsStringSync()) as Map;
  return [
    for (final t in json['toques'] as List)
      (
        ms: (t['ms'] as num).toDouble(),
        pitch: t['pitch'] as int,
        on: t['on'] as bool,
        velocity: t['velocity'] as int,
      ),
  ];
}

/// Toca [touches] na rodada de [xmlPath] e devolve a linha do tempo do
/// destaque. [frameMs]: o intervalo entre quadros.
Future<HighlightTrace> replayHighlights(
  WidgetTester tester, {
  required String xmlPath,
  required List<Touch> touches,
  double frameMs = 16,
  double rhythmToleranceMs = 200,
}) async {
  final round = ScoreRound(
    bytes: Uint8List.fromList(File(xmlPath).readAsBytesSync()),
    fileName: 'leitura.musicxml',
    mode: PlayMode.realtime,
    hand: Hand.ambas,
  );
  final engine = FakeSoundEngine()..now = 10;
  final midi = FakeMidiInput();
  addTearDown(midi.dispose);
  final runner = ScoreRoundRunner(
    clock: SystemClock(),
    midiInput: midi,
    engine: engine,
    renderer: LibverovioRenderer(),
    autoTick: false,
    rhythmToleranceMs: rhythmToleranceMs,
  );
  addTearDown(runner.dispose);
  await tester.runAsync(() => runner.load(round));

  // Como `_buildPlayer` (tempo real, as duas mãos: sem cor por mão).
  final player = ScorePlayer(
    document: runner.document,
    controller: runner.controller,
    highlightColor: kPracticePendingColor,
    mergeTies: true,
  )..clock = AudioPlaybackClock(runner.scheduler);
  addTearDown(player.close);

  final trace = HighlightTrace();
  for (final e in runner.track.events) {
    trace.onMs[e.id] = e.onMs;
    trace.pitch[e.id] = e.pitch;
  }

  final scheduler = runner.scheduler;
  final pending = runner.start();
  var done = false;
  pending.whenComplete(() => done = true);

  // O mesmo caminho do play na tela: o player espera a contagem acabar
  // (conferida pelo timer de 16 ms, que o `tester.pump` faz andar).
  final follow = followRound(player, runner, 0);

  double musical() => scheduler.musicalAtDevice(engine.now);
  final open = <String, ({String kind, double from})>{};
  var next = 0;
  var guard = 0;
  final endMs = trace.onMs.values.fold(0.0, (a, b) => a > b ? a : b) + 2000;
  while (!done && musical() < endMs) {
    if (guard++ > 100000) throw StateError('a rodada não terminou');
    final target = musical() + frameMs;
    // Os toques dentro deste quadro, cada um no seu instante.
    while (next < touches.length && touches[next].ms <= target) {
      final t = touches[next++];
      engine.now += (t.ms - musical()).clamp(0, double.infinity) / 1000;
      scheduler.pump();
      if (t.on) {
        midi.press(t.pitch, atSeconds: engine.now, velocity: t.velocity);
      } else {
        midi.release(t.pitch, atSeconds: engine.now);
      }
      await tester.pump(Duration.zero);
    }
    final rest = target - musical();
    if (rest > 0) engine.now += rest / 1000;
    scheduler.pump();
    await tester.pump(Duration(microseconds: (frameMs * 1000).round()));

    final now = musical();
    for (final id in trace.onMs.keys) {
      final kind = _kind(runner.controller.colorOf(id));
      final was = open[id];
      if (was?.kind == kind) continue;
      if (was != null) {
        (trace.spans[id] ??= []).add((kind: was.kind, from: was.from, to: now));
        open.remove(id);
      }
      if (kind != null) open[id] = (kind: kind, from: now);
    }
  }
  for (final e in open.entries) {
    (trace.spans[e.key] ??= []).add((
      kind: e.value.kind,
      from: e.value.from,
      to: musical(),
    ));
  }
  follow?.cancel();
  player.pause();
  runner.controller.clearAll();
  return trace;
}

void main() {
  const dir = 'test/leitura/fixtures/destaque';

  testWidgets(
    'Leitura 1b (relatório de 2026-11-06): a nota certa acende verde, '
    'por um tempo parecido em todas',
    (tester) async {
      final trace = await replayHighlights(
        tester,
        xmlPath: '$dir/leitura-1b-20261106.musicxml',
        touches: _touches('$dir/leitura-1b-20261106.json'),
      );
      if (Platform.environment['ZYWNY_DESTAQUE'] == '1') {
        // ignore: avoid_print
        print(trace.describe());
      }
      // As notas que o log dá como certas (`[veredito] correct`).
      const correct = [
        's1-m1-n1',
        's1-m1-n4',
        's2-m2-n1',
        's2-m2-n2',
        's2-m2-n3',
        's2-m2-n4',
        's1-m3-n1',
        's1-m3-n2',
        's1-m3-n3',
        's1-m3-n4',
        's2-m4-n1',
        's2-m4-n2',
        's2-m4-n3',
        's2-m4-n4',
      ];
      final problems = <String>[];
      for (final id in correct) {
        final spans = trace.spans[id] ?? const <Span>[];
        final green = spans.where((s) => s.kind == 'verde').toList();
        final lit = green.fold(0.0, (a, s) => a + s.to - s.from);
        if (lit < 400) {
          problems.add('$id: verde só ${lit.toStringAsFixed(0)} ms');
        }
        // Depois de ficar verde, a nota não volta a "toque agora".
        if (green.isNotEmpty &&
            spans.any((s) => s.kind == 'azul' && s.from >= green.first.from)) {
          problems.add('$id: azul depois do verde');
        }
      }
      expect(problems, isEmpty, reason: trace.describe());
    },
    skip: !verovioAvailable,
  );

  testWidgets(
    'as notas do primeiro tempo acendem depois da contagem (relatório de '
    '2026-11-12: o seek de antes da contagem as consumia e o '
    'clearHighlights apagava)',
    (tester) async {
      final trace = await replayHighlights(
        tester,
        xmlPath: '$dir/leitura-1b-20261106.musicxml',
        touches: const [],
      );
      final first = [
        for (final e in trace.onMs.entries)
          if (e.value < 1) e.key,
      ];
      final later = [
        for (final e in trace.onMs.entries)
          if (e.value >= 1) e.key,
      ];
      expect(first, isNotEmpty);
      expect(later, isNotEmpty);
      bool lit(String id) => (trace.spans[id] ?? const <Span>[]).any(
        (s) => s.kind == 'azul' && s.from < trace.onMs[id]! + 100,
      );
      expect(
        [
          for (final id in first)
            if (!lit(id)) id,
        ],
        isEmpty,
        reason: trace.describe(),
      );
      // A conferência do teste: as notas de depois acendem do mesmo jeito.
      expect(
        [
          for (final id in later)
            if (!lit(id)) id,
        ],
        isEmpty,
        reason: trace.describe(),
      );
    },
    skip: !verovioAvailable,
  );
}
