// JZ13b: o casamento sem janela (`student_follow.dart`) e o medidor `rubato`,
// com partituras montadas à mão (sem Verovio).

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_comum/practice/meters.dart';
import 'package:zywny_comum/practice/performance_capture.dart';
import 'package:zywny_comum/practice/student_follow.dart';

SoundEvent _note(
  String id,
  int pitch,
  double on, {
  int staff = 1,
  bool ornament = false,
  bool byApp = false,
}) => SoundEvent(
  id: id,
  pitch: pitch,
  onMs: on,
  offMs: on + 500,
  staff: staff,
  channel: 0,
  program: 0,
  velocity: 80,
  ornament: ornament,
  byApp: byApp,
);

List<FollowGroup> _groups(List<SoundEvent> events) =>
    FollowGroup.fromEvents(events, staves: {1, 2});

/// Quatro semínimas por compasso de 2000 ms, alturas sempre subindo.
List<SoundEvent> _piece(int measures) => [
  for (var i = 0; i < measures * 4; i++) _note('n$i', 40 + i, i * 500.0),
];

List<(int, int)?> _shape(FollowResult r) => [
  for (final m in r.played) m == null ? null : (m.group, m.pitch),
];

/// O aluno toca [events] na hora que [at] dá a cada ataque escrito (ms).
MeterResult _rubato(
  List<SoundEvent> events,
  double Function(double onMs) at, {
  double speed = 1,
  List<({double startMs, double endMs})> jumps = const [],
  double bar = 2000,
  int Function(double ms)? measureAt,
}) {
  final capture = PerformanceCapture();
  final matches = [
    for (final e in events)
      MatchedNote(
        written: e,
        played: capture.noteAt(capture.noteOn(e.pitch, 80, at(e.onMs) * speed)),
      ),
  ];
  return meterRubato(
    MeterInput(
      track: PerformanceTrack.fromEvents(events),
      staves: {1, 2},
      capture: capture,
      matches: matches,
      speed: speed,
      measureAt: measureAt ?? (ms) => ms ~/ bar,
      measureSpanOf: (m) => (startMs: m * bar, endMs: (m + 1) * bar),
      beatsMs: [for (var i = 0; i < 40; i++) i * 500.0],
      jumps: jumps,
    ),
    range: (80, 130),
  );
}

/// A hora de cada ataque quando o compasso [slow] dura [factor] vezes mais.
double Function(double) _slower(int slow, double factor) => (on) {
  final start = slow * 2000.0;
  if (on <= start) return on;
  final inside = on < start + 2000 ? on - start : 2000.0;
  return on + inside * (factor - 1);
};

void main() {
  group('o casamento', () {
    final line = _groups([
      _note('a', 60, 0),
      _note('b', 62, 500),
      _note('c', 64, 1000),
      _note('d', 65, 1500),
    ]);

    test('na ordem, sem hora nenhuma', () {
      final r = followStudent(line, [60, 62, 64, 65]);
      expect(_shape(r), [(0, 60), (1, 62), (2, 64), (3, 65)]);
      expect(r.missed, isEmpty);
    });

    test('nota errada e a mais não desalinham o resto', () {
      final r = followStudent(line, [60, 61, 62, 62, 64, 90, 65]);
      expect(r.played.where((m) => m == null), hasLength(3));
      expect([for (final m in r.played) m?.group]..remove(null), [
        0,
        1,
        null,
        2,
        null,
        3,
      ]);
      expect(r.missed, isEmpty);
    });

    test('nota faltante: o resto casa', () {
      final r = followStudent(line, [60, 64, 65]);
      expect(_shape(r), [(0, 60), (2, 64), (3, 65)]);
      expect([for (final e in r.missed) e.id], ['b']);
    });

    test('o acorde arpejado, em qualquer ordem, casa inteiro', () {
      final chords = _groups([
        _note('e', 48, 0, staff: 2),
        _note('g', 64, 0),
        _note('c', 67, 0),
        _note('x', 72, 500),
      ]);
      for (final order in const [
        [48, 64, 67, 72],
        [67, 48, 64, 72],
        [64, 67, 48, 72],
      ]) {
        final r = followStudent(chords, order);
        expect(r.missed, isEmpty, reason: '$order');
        expect(r.played.whereType<Object>(), hasLength(4));
      }
      // Uma errada no meio do arpejo, e uma do acorde que faltou.
      final r = followStudent(chords, [48, 50, 67, 72]);
      expect([for (final e in r.missed) e.id], ['g']);
      expect(r.played[1], isNull);
    });

    test('a mesma altura repetida: uma tecla para cada ataque', () {
      final same = _groups([
        for (var i = 0; i < 4; i++) _note('$i', 60, i * 5),
      ]);
      expect(followStudent(same, [60, 60, 60, 60]).missed, isEmpty);
      expect(followStudent(same, [60, 60]).missed, hasLength(2));
    });

    test('o cursor anda com quem toca, e uma errada não o leva longe', () {
      final follower = StudentFollower(_groups(_piece(3)));
      expect(follower.cursor, 0);
      follower.add(40);
      follower.add(41);
      expect(follower.cursor, 2);
      // A altura de uma nota lá na frente, tocada por engano.
      follower.add(49);
      expect(follower.cursor, 2);
      follower.add(42);
      expect(follower.cursor, 3);
      expect(follower.complete, isFalse);
      for (var p = 43; p < 52; p++) {
        follower.add(p);
      }
      expect(follower.complete, isTrue);
    });

    test('quem pula um compasso inteiro é achado', () {
      final follower = StudentFollower(_groups(_piece(4)));
      for (var p = 40; p < 44; p++) {
        follower.add(p);
      }
      for (var p = 48; p < 52; p++) {
        follower.add(p);
      }
      expect(follower.cursor, 12);
    });

    test('uma tecla sozinha não salta duas notas; a sequência confirma o '
        'salto', () {
      final groups = _groups(_piece(4));
      final follower = StudentFollower(groups);
      for (var p = 40; p < 53; p++) {
        follower.add(p);
      }
      // A altura da última, por engano, com e, d pelo meio.
      follower.add(55);
      expect(follower.cursor, 13);
      expect(follower.complete, isFalse);
      follower.add(53);
      follower.add(54);
      follower.add(55);
      expect(follower.completeWithoutSkips, isTrue);
      expect(follower.matches[13], isNull);
    });

    test('pular uma nota até o fim completa, mas não sem saltos, e dá para '
        'voltar', () {
      final follower = StudentFollower(line)..add(60);
      follower
        ..add(62)
        ..add(65);
      expect(follower.complete, isTrue);
      expect(follower.completeWithoutSkips, isFalse);
      follower
        ..add(64)
        ..add(65);
      expect(follower.completeWithoutSkips, isTrue);
    });

    test('o baixo do tempo 1 depois da 2ª nota da melodia vira uma errada e '
        'uma perdida', () {
      final groups = _groups([
        _note('baixo', 40, 0, staff: 2),
        _note('m1', 60, 0),
        _note('m2', 62, 500),
        _note('m3', 64, 1000),
      ]);
      final r = followStudent(groups, [60, 62, 40, 64]);
      expect(r.played.where((m) => m == null), hasLength(1));
      expect(r.missed, hasLength(1));
    });

    test('a repetição se toca as duas vezes (ataques desdobrados)', () {
      final twice = _groups([
        for (var i = 0; i < 4; i++) _note('a$i', 60 + i, i * 500.0),
        for (var i = 0; i < 4; i++) _note('b$i', 60 + i, 2000 + i * 500.0),
      ]);
      final r = followStudent(twice, [60, 61, 62, 63, 60, 61, 62, 63]);
      expect(r.missed, isEmpty);
      expect([for (final m in r.played) m!.group], [0, 1, 2, 3, 4, 5, 6, 7]);
    });

    test('o ornamento é perdoado, e a nota do app não é alvo', () {
      final groups = _groups([
        _note('a', 60, 0),
        _note('o', 62, 490, ornament: true),
        _note('b', 64, 500),
        _note('app', 30, 500, byApp: true, ornament: true),
      ]);
      expect(groups, hasLength(2));
      expect(groups[1].pitches, [64]);
      final follower = StudentFollower(groups)..add(60);
      expect(follower.forgives(62), isTrue);
      expect(follower.forgives(63), isFalse);
    });
  });

  group('o medidor rubato', () {
    test('no tempo, ou todo 30% mais devagar: passa', () {
      for (final factor in const [1.0, 1.3, 0.7]) {
        final r = _rubato(_piece(8), (on) => on * factor);
        expect(r.passed, isTrue, reason: '$factor');
        expect(r.value, closeTo(100, 0.01));
      }
    });

    test('um compasso 20% mais longo passa; 40% reprova', () {
      final ok = _rubato(_piece(8), _slower(3, 1.2));
      expect(ok.passed, isTrue);
      expect(ok.value, closeTo(120, 0.01));
      final bad = _rubato(_piece(8), _slower(3, 1.4));
      expect(bad.passed, isFalse);
      expect(bad.value, closeTo(140, 0.01));
      expect(bad.measures, [3]);
      expect(bad.range, (80, 130));
      expect(bad.sentence, contains('compasso 4 durou 2,8 s, 140% da média'));
    });

    test('o compasso corrido demais também reprova', () {
      final r = _rubato(_piece(8), _slower(2, 0.6));
      expect(r.passed, isFalse);
      expect(r.measures, [2]);
    });

    test('a duração dita é a de relógio em qualquer andamento', () {
      final r = _rubato(_piece(8), _slower(3, 1.4), speed: 0.5);
      expect(r.value, closeTo(140, 0.01));
      expect(r.sentence, contains('durou 2,8 s'));
    });

    test('com 3 compassos medidos, 20% passa e 40% reprova: o próprio não '
        'entra na média', () {
      // O 4º compasso tem um ataque só: não se mede (como o c27a).
      final events = [..._piece(3), _note('fim', 90, 6000)];
      final ok = _rubato(events, _slower(1, 1.2));
      expect((ok.passed, ok.value.round()), (true, 120));
      final bad = _rubato(events, _slower(1, 1.4));
      expect((bad.passed, bad.value.round()), (false, 140));
      expect(bad.measures, [1]);
    });

    test('a anacruse se mede contra o escrito dela', () {
      // Um compasso de um tempo (500 ms) e quatro inteiros.
      final events = [
        _note('p', 60, 0),
        for (var i = 0; i < 16; i++) _note('n$i', 61 + i, 500 + i * 500.0),
      ];
      int measureAt(double ms) => ms < 500 ? 0 : 1 + (ms - 500) ~/ 2000;
      final r = _rubato(events, (on) => on, measureAt: measureAt);
      expect(r.passed, isTrue);
      expect(r.value, closeTo(100, 0.01));
    });

    test('o compasso sem ataque no começo usa os que tiver', () {
      // O 2º compasso começa ligado: o primeiro ataque dele é o do tempo 2.
      final events = [
        for (final e in _piece(5))
          if (e.onMs != 2000) e,
      ];
      final r = _rubato(events, (on) => on * 1.2);
      expect(r.passed, isTrue);
      expect(r.value, closeTo(100, 0.01));
    });

    test('o salto do caminho não conta no escrito', () {
      // O 3º compasso escrito (casa descartada) se pula.
      final events = [
        for (final e in _piece(5))
          if (e.onMs < 4000 || e.onMs >= 6000) e,
      ];
      final r = _rubato(
        events,
        (on) => on < 6000 ? on : on - 2000,
        jumps: [(startMs: 4000, endMs: 6000)],
      );
      expect(r.passed, isTrue);
      expect(r.value, closeTo(100, 0.01));
    });

    test('menos de 3 compassos medidos: não mediu, e não reprova', () {
      final r = _rubato(_piece(2), (on) => on);
      expect(r.value, isNaN);
      expect(r.passed, isNull);
      expect(_rubato(const [], (on) => on).passed, isNull);
    });
  });
}
