// EX07: os nove medidores (lib/practice/meters.dart), cada um com uma
// gravação montada à mão (sem MIDI). Os números são os da tabela do EX07.

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_comum/practice/expression_marks.dart';
import 'package:zywny_comum/practice/meters.dart';
import 'package:zywny_comum/practice/performance_capture.dart';
import 'package:zywny_comum/practice/practice_report.dart';
import 'package:zywny_comum/practice/practice_session.dart';

/// Uma partitura e o que o aluno tocou dela, em ms musicais.
class _Scene {
  final _written = <SoundEvent>[];
  final capture = PerformanceCapture();
  final _pairs = <({SoundEvent written, int index})>[];

  /// Uma nota escrita de [on] a [off], na pauta [staff].
  SoundEvent note(
    String id,
    int pitch,
    double on,
    double off, {
    int staff = 1,
  }) {
    final event = SoundEvent(
      id: id,
      pitch: pitch,
      onMs: on,
      offMs: off,
      staff: staff,
      channel: 0,
      program: 0,
      velocity: 80,
      ornament: false,
    );
    _written.add(event);
    return event;
  }

  /// O aluno toca [event]: a tecla vai de [on] a [off] (o padrão é a hora
  /// escrita); sem [off], fica presa.
  void play(SoundEvent event, {double? on, double? off, int velocity = 80}) {
    final index = capture.noteOn(event.pitch, velocity, on ?? event.onMs);
    if (off != null) capture.noteOff(event.pitch, off);
    _pairs.add((written: event, index: index));
  }

  MeterInput input({
    ExpressionMarks marks = ExpressionMarks.empty,
    double speed = 1,
    bool legato = false,
    bool pedal = false,
    List<double> changes = const [],
    List<double> beats = const [],
    PracticeReport? report,
    List<int> chorusStarts = const [],
    bool roundDone = false,
    BalanceVoice? voice,
    Set<int>? hand,
  }) => MeterInput(
    track: PerformanceTrack.fromEvents(_written),
    staves: {1, 2},
    capture: capture,
    matches: [
      for (final p in _pairs)
        MatchedNote(written: p.written, played: capture.noteAt(p.index)),
    ],
    marks: marks,
    speed: speed,
    measureAt: (ms) => (ms / 1000).floor(),
    legatoRequested: legato,
    pedalRequested: pedal,
    harmonyChangesMs: changes,
    beatsMs: beats,
    report: report,
    chorusStarts: chorusStarts,
    roundDone: roundDone,
    balanceVoice: voice,
    steadinessStaves: hand,
  );
}

/// Quatro semínimas seguidas a 120 bpm (500 ms), alturas 60 a 63.
List<SoundEvent> _quarters(_Scene s) => [
  for (var i = 0; i < 4; i++) s.note('n$i', 60 + i, i * 500.0, i * 500.0 + 500),
];

/// Uma fileira de [forces] em semínimas, uma nota por ataque.
_Scene _row(List<int> forces, {Set<int> skip = const {}}) {
  final s = _Scene();
  for (var i = 0; i < forces.length; i++) {
    final n = s.note('n$i', 60 + i % 8, i * 500.0, i * 500.0 + 500);
    if (!skip.contains(i)) s.play(n, velocity: forces[i]);
  }
  return s;
}

/// Dois acordes de três notas na pauta 1, cada nota com o seu atraso.
_Scene _chords(List<double> delays) {
  final s = _Scene();
  for (var c = 0; c < 2; c++) {
    for (var i = 0; i < delays.length; i++) {
      final on = c * 1000.0;
      final n = s.note('c$c-$i', 60 + i * 4, on, on + 1000);
      s.play(n, on: on + delays[i], velocity: 70 + i);
    }
  }
  return s;
}

void main() {
  group('evenness', () {
    test('a mesma força em todas dá zero', () {
      // Uma tecla de força diferente, para o teclado não parecer mudo.
      final s = _row(List.filled(12, 70))..capture.noteOn(30, 71, 0);
      final r = meterEvenness(s.input(), target: 5);
      expect(r.value, 0);
      expect(r.passed, isTrue);
    });

    test('um dedo 15 mais fraco reprova e a frase diz o dedo', () {
      // Dedilhado 1 2 3 4 5 repetido; o dedo 4 sai fraco.
      final s = _row([for (var i = 0; i < 20; i++) i % 5 == 3 ? 55 : 70]);
      final marks = ExpressionMarks(
        fingers: {for (var i = 0; i < 20; i++) 'n$i': '${i % 5 + 1}'},
      );
      final r = meterEvenness(s.input(marks: marks), target: 5);
      expect(r.passed, isFalse);
      expect(r.sentence, contains('as do dedo 4 saem 15 mais fracas'));
      expect(r.measures, isNotEmpty);
    });

    test('um crescendo liso passa', () {
      final s = _row([for (var i = 0; i < 16; i++) 40 + i * 4]);
      expect(meterEvenness(s.input(), target: 5).passed, isTrue);
    });

    test('o acento escrito não conta', () {
      final s = _row([for (var i = 0; i < 16; i++) i % 4 == 0 ? 100 : 70]);
      expect(meterEvenness(s.input(), target: 5).passed, isFalse);
      final marks = ExpressionMarks(
        accents: {for (var i = 0; i < 16; i += 4) 'n$i'},
      );
      expect(meterEvenness(s.input(marks: marks), target: 5).value, 0);
    });

    test('a troca de dinâmica escrita começa outro trecho', () {
      final s = _row([for (var i = 0; i < 16; i++) i < 8 ? 50 : 90]);
      const marks = ExpressionMarks(
        dynamics: [
          DynamicMark(atMs: 0, level: DynamicLevel.p),
          DynamicMark(atMs: 4000, level: DynamicLevel.f),
        ],
      );
      expect(meterEvenness(s.input(marks: marks), target: 5).value, 0);
    });

    test('menos de oito notas não se mede; teclado sem força, também não', () {
      final few = _row([60, 90, 60, 90, 60, 90, 70]);
      expect(meterEvenness(few.input(), target: 5).passed, isNull);
      final flat = _row(List.filled(12, 90));
      final r = meterEvenness(flat.input(), target: 5);
      expect(r.passed, isNull);
      expect(r.sentence, 'seu teclado não manda a força da tecla');
    });
  });

  group('together', () {
    test('o acorde tocado junto dá zero', () {
      final r = meterTogether(_chords([0, 0, 0]).input(), target: 40);
      expect(r.value, 0);
      expect(r.passed, isTrue);
    });

    test('80 ms de espalhamento reprova um alvo de 40', () {
      final r = meterTogether(_chords([0, 40, 80]).input(), target: 40);
      expect(r.value, 80);
      expect(r.passed, isFalse);
      expect(r.measures, [0, 1]);
    });

    test('a metade do andamento mede os mesmos ms de relógio', () {
      // Os atrasos são musicais: 40 ms a meio andamento são 80 de parede.
      final r = meterTogether(_chords([0, 20, 40]).input(speed: 0.5));
      expect(r.value, 80);
    });

    test('o acorde arpejado fica de fora', () {
      const marks = ExpressionMarks(arpeggios: {'c0-0', 'c1-0'});
      final r = meterTogether(
        _chords([0, 40, 80]).input(marks: marks),
        target: 40,
      );
      expect(r.value, isNaN);
      expect(r.passed, isNull);
    });

    test('as duas mãos não se comparam entre si', () {
      final s = _Scene();
      final a = s.note('a', 60, 0, 500);
      final b = s.note('b', 40, 0, 500, staff: 2);
      s
        ..play(a)
        ..play(b, on: 200);
      expect(meterTogether(s.input(), target: 40).value, isNaN);
    });
  });

  group('balance-voice', () {
    /// Dó-Mi-Sol na direita e um Dó na esquerda, com a força de cada um.
    _Scene chord(List<int> forces) {
      final s = _Scene();
      for (var c = 0; c < 3; c++) {
        for (final (i, pitch) in const [60, 64, 67, 36].indexed) {
          final n = s.note(
            '$c-$pitch',
            pitch,
            c * 500.0,
            c * 500.0 + 500,
            staff: i == 3 ? 2 : 1,
          );
          s.play(n, velocity: forces[i]);
        }
      }
      return s;
    }

    test('cada voz mede a sua nota contra as outras', () {
      final s = chord([60, 90, 60, 50]);
      double of(BalanceVoice? voice) =>
          meterBalance(s.input(voice: voice)).value;
      // As outras são 60, 60 e 50: mediana 60.
      // Do meio são o Dó e o Mi (75), contra o Sol e o baixo (55).
      expect(of(BalanceVoice.middle), 20);
      expect(of(BalanceVoice.top), 0);
      expect(of(BalanceVoice.bottom), -10);
      expect(of(BalanceVoice.right), 10);
      expect(of(BalanceVoice.left), -10);
    });

    test('a frase diz a voz', () {
      final s = chord([67, 67, 60, 60]);
      final r = meterBalance(s.input(voice: BalanceVoice.middle), target: 10);
      expect(r.passed, isFalse);
      expect(r.sentence, startsWith('a nota do meio sai 7 de força acima'));
    });

    test('sem a voz, continua a melodia: a pauta de cima', () {
      expect(meterBalance(chord([80, 80, 80, 50]).input()).value, 30);
    });
  });

  group('legato', () {
    test('ligações sem buraco nem borrão passam: 100%', () {
      final s = _Scene();
      final n = _quarters(s);
      for (var i = 0; i < 4; i++) {
        s.play(n[i], off: i < 3 ? n[i + 1].onMs + 10 : n[i].offMs);
      }

      final r = meterLegato(s.input(legato: true), target: 85);

      expect(r.value, 100);
      expect(r.passed, isTrue);
      expect(r.sentence, '3 de 3 ligações limpas.');
    });

    test('um buraco de 50 ms tira uma ligação e a frase cita o compasso', () {
      final s = _Scene();
      final n = _quarters(s);
      s.play(n[0], off: 510);
      s.play(n[1], off: 950);
      s.play(n[2], off: 1510);
      s.play(n[3], off: 2000);

      final r = meterLegato(s.input(legato: true), target: 85);

      expect(r.value, closeTo(66.67, 0.01));
      expect(r.passed, isFalse);
      expect(r.sentence, '2 de 3 ligações limpas; 1 com buraco (c. 2).');
      expect(r.measures, [1]);
    });

    test('uma sobreposição de 200 ms é borrão e a frase cita o compasso', () {
      final s = _Scene();
      final n = _quarters(s);
      s.play(n[0], off: 700);
      s.play(n[1], off: 1010);
      s.play(n[2], off: 1510);
      s.play(n[3], off: 2000);

      final r = meterLegato(s.input(legato: true));

      expect(r.value, closeTo(66.67, 0.01));
      expect(r.sentence, '2 de 3 ligações limpas; 1 borradas (c. 1).');
    });

    test('sem ligadura escrita e sem pedido de legato, não há o que medir', () {
      final s = _Scene();
      final n = _quarters(s);
      for (final e in n) {
        s.play(e);
      }

      final r = meterLegato(s.input());

      expect(r.value.isNaN, isTrue);
      expect(r.passed, isNull);
      expect(r.sentence, 'nada para medir aqui');
    });

    test('a ligadura de expressão vale mesmo sem o pedido de legato', () {
      final s = _Scene();
      final n = _quarters(s);
      s.play(n[0], off: 510);
      s.play(n[1], off: 500);

      final r = meterLegato(
        s.input(marks: const ExpressionMarks(slurs: [('n0', 'n1')])),
      );

      expect(r.value, 100);
    });
  });

  group('staccato', () {
    test('semínima de 1000 ms tocada com 200 ms passa; com 800 ms, não', () {
      const marks = ExpressionMarks(staccato: {'a'});

      final curta = _Scene();
      curta.play(curta.note('a', 60, 0, 1000), off: 200);
      final passa = meterStaccato(curta.input(marks: marks), target: 50);

      final longa = _Scene();
      longa.play(longa.note('a', 60, 0, 1000), off: 800);
      final falha = meterStaccato(longa.input(marks: marks), target: 50);

      expect(passa.value, 100);
      expect(passa.passed, isTrue);
      expect(falha.value, 0);
      expect(falha.passed, isFalse);
      expect(
        falha.sentence,
        '0 de 1 staccatos soaram curtos; 1 soaram longos '
        '(c. 1).',
      );
    });

    test('sem marcas de staccato, nada para medir', () {
      final s = _Scene();
      s.play(s.note('a', 60, 0, 1000), off: 200);

      final r = meterStaccato(s.input());

      expect(r.value.isNaN, isTrue);
      expect(r.sentence, 'nada para medir aqui');
    });
  });

  group('dynamics', () {
    const marks = ExpressionMarks(
      dynamics: [
        DynamicMark(atMs: 0, level: DynamicLevel.p),
        DynamicMark(atMs: 1000, level: DynamicLevel.f),
      ],
    );

    _Scene pianoThenForte(int piano, int forte) {
      final s = _Scene();
      s.play(s.note('a', 60, 0, 500), velocity: piano);
      s.play(s.note('b', 60, 500, 1000), velocity: piano);
      s.play(s.note('c', 60, 1000, 1500), velocity: forte);
      s.play(s.note('d', 60, 1500, 2000), velocity: forte);
      return s;
    }

    test('um trecho p a 40 e um f a 90 passam', () {
      final r = meterDynamics(
        pianoThenForte(40, 90).input(marks: marks),
        target: 100,
      );

      expect(r.value, 100);
      expect(r.passed, isTrue);
    });

    test('p a 70 e f a 75 não passam: a diferença é menor que 12', () {
      final r = meterDynamics(
        pianoThenForte(70, 75).input(marks: marks),
        target: 100,
      );

      expect(r.value, 0);
      expect(r.passed, isFalse);
      expect(r.measures, [1]);
    });

    test('velocities todas iguais dão o aviso do teclado, sem reprovar', () {
      final r = meterDynamics(
        pianoThenForte(80, 80).input(marks: marks),
        target: 100,
      );

      expect(r.value.isNaN, isTrue);
      expect(r.passed, isNull);
      expect(r.sentence, 'seu teclado não manda a força da tecla');
    });

    test('o crescendo sobe a velocity: a inclinação tem o sinal certo', () {
      final s = _Scene();
      s.play(s.note('a', 60, 0, 500), velocity: 60);
      s.play(s.note('b', 60, 2000, 2300), velocity: 40);
      s.play(s.note('c', 60, 2333, 2600), velocity: 55);
      s.play(s.note('d', 60, 2666, 2900), velocity: 70);
      s.play(s.note('e', 60, 2999, 3200), velocity: 85);

      final r = meterDynamics(
        s.input(
          marks: const ExpressionMarks(
            dynamics: [DynamicMark(atMs: 0, level: DynamicLevel.p)],
            wedges: [WedgeMark(startMs: 2000, endMs: 3000, crescendo: true)],
          ),
        ),
        target: 100,
      );

      expect(r.value, 100);
    });

    test('o diminuendo que sobe a velocity está errado', () {
      final s = _Scene();
      s.play(s.note('a', 60, 0, 500), velocity: 60);
      s.play(s.note('b', 60, 2000, 2300), velocity: 40);
      s.play(s.note('c', 60, 2333, 2600), velocity: 55);
      s.play(s.note('d', 60, 2666, 2900), velocity: 70);
      s.play(s.note('e', 60, 2999, 3200), velocity: 85);

      final r = meterDynamics(
        s.input(
          marks: const ExpressionMarks(
            dynamics: [DynamicMark(atMs: 0, level: DynamicLevel.p)],
            wedges: [WedgeMark(startMs: 2000, endMs: 3000, crescendo: false)],
          ),
        ),
        target: 100,
      );

      expect(r.value, 0);
    });
  });

  group('balance', () {
    test('melodia a 90 e acompanhamento a 60 dão 30', () {
      final s = _Scene();
      s.play(s.note('m', 72, 0, 500, staff: 1), velocity: 90);
      s.play(s.note('b', 48, 0, 500, staff: 2), velocity: 60);

      final r = meterBalance(s.input(), target: 10);

      expect(r.value, 30);
      expect(r.passed, isTrue);
      expect(
        r.sentence,
        'a melodia sai 30 de força acima do acompanhamento '
        '(alvo 10).',
      );
    });

    test('num acorde de uma pauta só, a nota mais aguda é a melodia', () {
      final s = _Scene();
      s.play(s.note('alta', 72, 0, 500), velocity: 90);
      s.play(s.note('baixa', 60, 0, 500), velocity: 60);

      final r = meterBalance(s.input());

      expect(r.value, 30);
    });

    test('o acompanhamento mais forte aparece com sinal de quem manda', () {
      final s = _Scene();
      s.play(s.note('m', 72, 0, 500, staff: 1), velocity: 60);
      s.play(s.note('b', 48, 0, 500, staff: 2), velocity: 90);

      final r = meterBalance(s.input(), target: 10);

      expect(r.value, -30);
      expect(r.passed, isFalse);
      expect(
        r.sentence,
        'o acompanhamento sai 30 acima da melodia (alvo 10) (c. 1).',
      );
    });

    test('velocities iguais dão o aviso do teclado', () {
      final s = _Scene();
      s.play(s.note('m', 72, 0, 500, staff: 1));
      s.play(s.note('b', 48, 0, 500, staff: 2));

      final r = meterBalance(s.input());

      expect(r.value.isNaN, isTrue);
      expect(r.sentence, 'seu teclado não manda a força da tecla');
    });
  });

  group('pedal', () {
    /// Dois acordes (em 0 e em 1000 ms), tocados e com o pedal que [pedal]
    /// monta.
    _Scene chords(
      void Function(_Scene) pedal, {
      List<double> at = const [0, 1000],
    }) {
      final s = _Scene();
      for (final t in at) {
        s.play(s.note('a$t', 60, t, t + 500, staff: 1));
      }
      pedal(s);
      return s;
    }

    test('a troca 100 ms depois do acorde passa', () {
      final s = chords((s) {
        s.capture.pedal(127, 0);
        s.capture.pedal(0, 1100);
        s.capture.pedal(127, 1120);
      });

      final r = meterPedal(s.input(changes: const [0, 1000]), target: 100);

      expect(r.value, 100);
      expect(r.passed, isTrue);
    });

    test('o pedal preso por dois acordes é borrão', () {
      final s = chords((s) => s.capture.pedal(127, 0), at: const [1000, 2000]);

      final r = meterPedal(s.input(changes: const [1000, 2000]), target: 100);

      expect(r.value, 0);
      expect(r.passed, isFalse);
      expect(
        r.sentence,
        '0 de 2 trocas de pedal limpas; 2 borradas (c. 2, 3).',
      );
    });

    test('o pedal que sobe antes do acorde e desce tarde é buraco', () {
      final s = chords((s) {
        s.capture.pedal(0, 500);
        s.capture.pedal(127, 1600);
      }, at: const [1000]);

      final r = meterPedal(s.input(changes: const [1000]));

      expect(r.value, 0);
      expect(r.sentence, '0 de 1 trocas de pedal limpas; 1 com buraco (c. 2).');
    });

    test('pedal ausente dá o aviso se o pass pede pedal', () {
      final s = chords((_) {});

      final pedido = meterPedal(s.input(changes: const [0], pedal: true));
      final semPedido = meterPedal(s.input(changes: const [0]));

      expect(pedido.value.isNaN, isTrue);
      expect(
        pedido.sentence,
        'nenhum pedal chegou do teclado; ele está ligado?',
      );
      expect(semPedido.sentence, 'nada para medir aqui');
    });
  });

  group('steadiness', () {
    _Scene steady(List<double> offsets) {
      final s = _Scene();
      for (var i = 0; i < offsets.length; i++) {
        final e = s.note('n$i', 60, i * 1000.0, i * 1000.0 + 500);
        s.play(e, on: e.onMs + offsets[i]);
      }
      return s;
    }

    test('atrasos de 0, 10, -10 e 0 ms: desvio de 7 ms passa a meta de 40', () {
      final r = meterSteadiness(steady([0, 10, -10, 0]).input(), target: 40);

      expect(r.value, closeTo(7.07, 0.01));
      expect(r.passed, isTrue);
    });

    test('atrasos de 0, 100, -100 e 0 ms: desvio de 71 ms não passa', () {
      final r = meterSteadiness(steady([0, 100, -100, 0]).input(), target: 40);

      expect(r.value, closeTo(70.71, 0.01));
      expect(r.passed, isFalse);
    });

    test('o desvio sai em ms de parede, dividido pelo andamento', () {
      final r = meterSteadiness(steady([0, 10, -10, 0]).input(speed: 0.5));

      expect(r.value, closeTo(14.14, 0.01));
    });

    test('a frase diz se o aluno corre ou arrasta', () {
      final arrasta = meterSteadiness(steady([50, 50, 50, 50]).input());
      final corre = meterSteadiness(steady([-50, -50, -50, -50]).input());

      expect(arrasta.sentence, 'desvio de 0 ms; arrasta 50 ms em média.');
      expect(corre.sentence, 'desvio de 0 ms; corre 50 ms em média.');
    });
  });

  group('swing', () {
    test('colcheias retas, tocadas a 50% do tempo, dão 50', () {
      final s = _Scene();
      s.play(s.note('e1', 60, 0, 500));
      s.play(s.note('e2', 62, 500, 1000));

      final r = meterSwing(s.input(beats: const [0, 1000]));

      expect(r.value, closeTo(50, 0.01));
      expect(r.sentence, startsWith('a segunda colcheia cai em 50%'));
    });

    test('a segunda colcheia tocada a 67% do tempo, dá 67', () {
      final s = _Scene();
      s.play(s.note('e1', 60, 0, 500));
      s.play(s.note('e2', 62, 500, 1000), on: 667);

      final r = meterSwing(s.input(beats: const [0, 1000]));

      expect(r.value, closeTo(66.7, 0.01));
    });

    test('o ataque arredondado para pouco antes do tempo é do tempo dele', () {
      final s = _Scene();
      s.play(s.note('e1', 60, 0, 500));
      s.play(s.note('e2', 62, 500, 999.9));
      // O tempo 2 começa em 1000,07; a nota dele veio arredondada em 1000.
      s.play(s.note('e3', 64, 1000, 1500));
      s.play(s.note('e4', 65, 1500, 2000));

      final r = meterSwing(s.input(beats: const [0, 1000.07, 2000.14]));

      expect(r.value, closeTo(50, 0.1));
    });

    test('um tempo sem duas colcheias não entra', () {
      final s = _Scene();
      s.play(s.note('a', 60, 0, 1000));

      final r = meterSwing(s.input(beats: const [0, 1000]));

      expect(r.value.isNaN, isTrue);
      expect(r.passed, isNull);
    });

    test('com a faixa do pass, a mediana tem de cair dentro dela (EX08)', () {
      final s = _Scene();
      s.play(s.note('e1', 60, 0, 500));
      s.play(s.note('e2', 62, 500, 1000), on: 667);

      final dentro = meterSwing(
        s.input(beats: const [0, 1000]),
        range: (60, 70),
      );
      final fora = meterSwing(s.input(beats: const [0, 1000]), range: (45, 55));

      expect(dentro.passed, isTrue);
      expect(fora.passed, isFalse);
      expect(fora.sentence, endsWith('a faixa pedida é 45-55.'));
    });
  });

  group('accents', () {
    _Scene accented(int accent) {
      final s = _Scene();
      s.play(s.note('x', 60, 0, 500), velocity: accent);
      s.play(s.note('y', 62, 500, 1000), velocity: 80);
      s.play(s.note('z', 64, 1000, 1500), velocity: 80);
      s.play(s.note('w', 65, 1500, 2000), velocity: 80);
      return s;
    }

    const marks = ExpressionMarks(accents: {'x'});

    test('o acento 20 mais forte que o resto passa a meta de 12', () {
      final r = meterAccents(accented(100).input(marks: marks), target: 12);

      expect(r.value, 20);
      expect(r.passed, isTrue);
    });

    test('o acento só 5 mais forte não passa', () {
      final r = meterAccents(accented(85).input(marks: marks), target: 12);

      expect(r.value, 5);
      expect(r.passed, isFalse);
      expect(r.measures, [0]);
    });

    test('velocities iguais dão o aviso do teclado', () {
      final r = meterAccents(accented(80).input(marks: marks), target: 12);

      expect(r.sentence, 'seu teclado não manda a força da tecla');
      expect(r.passed, isNull);
    });
  });

  group('choruses', () {
    /// Um compasso de cada ocorrência 0 a 5, sem erro, e o erro que [wrongAt]
    /// põe em um compasso.
    PracticeReport report({int? wrongAt}) => PracticeReport([
      for (var m = 0; m < 6; m++)
        ReportEntry(
          const NoteVerdict(
            eventId: 'x',
            pitch: 60,
            kind: PracticeVerdictKind.correct,
            deltaMs: 0,
          ),
          m,
        ),
      if (wrongAt != null)
        ReportEntry(
          const NoteVerdict(
            pitch: 61,
            kind: PracticeVerdictKind.wrong,
            deltaMs: 0,
          ),
          wrongAt,
        ),
    ]);

    test('três voltas, sem nenhum erro, dão 3', () {
      final s = _Scene();
      final r = meterChoruses(
        s.input(
          report: report(),
          chorusStarts: const [0, 2, 4],
          roundDone: true,
        ),
      );

      expect(r.value, 3);
      expect(r.sentence, '3 voltas seguidas sem erro, de 3 completas.');
    });

    test('um erro na segunda volta quebra a sequência', () {
      final s = _Scene();
      final r = meterChoruses(
        s.input(
          report: report(wrongAt: 2),
          chorusStarts: const [0, 2, 4],
          roundDone: true,
        ),
      );

      expect(r.value, 1);
      expect(r.measures, [2]);
    });

    test('a última volta só conta quando a rodada acabou', () {
      final s = _Scene();
      final r = meterChoruses(
        s.input(report: report(), chorusStarts: const [0, 2, 4]),
      );

      expect(r.value, 2);
      expect(r.sentence, '2 voltas seguidas sem erro, de 2 completas.');
    });

    test('com `choruses` do pass, chega ao alvo ou reprova (EX08)', () {
      final s = _Scene();
      final dois = meterChoruses(
        s.input(
          report: report(),
          chorusStarts: const [0, 2, 4],
          roundDone: true,
        ),
        target: 2,
      );
      final tres = meterChoruses(
        s.input(
          report: report(wrongAt: 2),
          chorusStarts: const [0, 2, 4],
          roundDone: true,
        ),
        target: 2,
      );

      expect(dois.passed, isTrue);
      expect(tres.passed, isFalse);
    });
  });

  test('allMeters devolve todos, na ordem da tabela', () {
    final s = _Scene();
    s.play(s.note('a', 60, 0, 500));

    final ids = allMeters(s.input()).map((r) => r.id);

    expect(ids, [
      'legato',
      'staccato',
      'dynamics',
      'balance',
      'pedal',
      'steadiness',
      'swing',
      'accents',
      'choruses',
      'evenness',
      'together',
      'offbeat-accent',
      'fill',
    ]);
  });

  group('offbeat-accent', () {
    // Quatro tempos de 500 ms com duas colcheias cada.
    _Scene eighths(int strong, int weak, {bool straight = true}) {
      final s = _Scene();
      for (var i = 0; i < 8; i++) {
        final on = i * 250.0;
        final n = s.note('n$i', 60 + i % 4, on, on + 250);
        s.play(n, velocity: i.isEven ? strong : weak);
      }
      return s;
    }

    const beats = [0.0, 500.0, 1000.0, 1500.0, 2000.0];

    test('dentro da faixa passa', () {
      final r = meterOffbeat(
        eighths(60, 72).input(beats: beats),
        range: (4, 20),
      );
      expect(r.value, 12);
      expect(r.passed, isTrue);
      expect(r.sentence, contains('a faixa é 4 a 20'));
    });

    test('fora da faixa reprova, nos dois lados', () {
      expect(
        meterOffbeat(
          eighths(60, 90).input(beats: beats),
          range: (4, 20),
        ).passed,
        isFalse,
      );
      final strong = meterOffbeat(
        eighths(80, 60).input(beats: beats),
        range: (4, 20),
      );
      expect(strong.value, -20);
      expect(strong.passed, isFalse);
    });

    test('teclado de força fixa: não mede', () {
      final r = meterOffbeat(
        eighths(80, 80).input(beats: beats),
        range: (4, 20),
      );
      expect(r.value, isNaN);
      expect(r.passed, isNull);
    });

    test('só conta o tempo com as duas colcheias', () {
      final s = _Scene();
      // Uma semínima (sem contratempo) muito forte não entra.
      s.play(s.note('q', 60, 0, 500), velocity: 120);
      s.play(s.note('a', 62, 500, 750), velocity: 60);
      s.play(s.note('b', 64, 750, 1000), velocity: 70);
      final r = meterOffbeat(s.input(beats: beats), range: (4, 20));
      expect(r.value, 10);
      expect(meterOffbeat(_row([60, 70]).input(beats: beats)).value, isNaN);
    });
  });

  group('galope', () {
    _Scene gallop(double on, double length) {
      final s = _Scene();
      for (var i = 0; i < 4; i++) {
        final at = i * 500.0;
        s.play(s.note('a$i', 60, at, at + 250), on: at, off: at + 250);
        final second = s.note('b$i', 62, at + 250, at + 500);
        s.play(second, on: at + on, off: at + on + length);
      }
      return s;
    }

    const beats = [0.0, 500.0, 1000.0, 1500.0, 2000.0];

    test('tarde e curta: avisa, sem reprovar', () {
      // 380 de 500 é 76%; soa 40 dos 120 ms que sobram.
      final r = meterSwing(gallop(380, 40).input(beats: beats));
      expect(r.sentence, contains('está galopando'.substring(1)));
      expect(r.passed, isNull);
    });

    test('tarde e ligada, ou no lugar e curta: sem aviso', () {
      for (final s in [gallop(380, 120), gallop(335, 40)]) {
        expect(
          meterSwing(s.input(beats: beats)).sentence,
          isNot(contains('galopando')),
        );
      }
    });

    test('não muda o número nem o veredito da faixa', () {
      final r = meterSwing(
        gallop(380, 40).input(beats: beats),
        range: (60, 80),
      );
      expect(r.value, 76);
      expect(r.passed, isTrue);
    });
  });

  group('steadiness por mão', () {
    _Scene two() {
      final s = _Scene();
      for (var i = 0; i < 4; i++) {
        final at = i * 500.0;
        // A direita balança 100 ms; a esquerda, nada.
        s.play(
          s.note('r$i', 72, at, at + 500),
          on: at + (i.isEven ? 100 : -100),
        );
        s.play(s.note('l$i', 48, at, at + 500, staff: 2));
      }
      return s;
    }

    test('só a esquerda passa; as duas reprovam', () {
      expect(meterSteadiness(two().input(), target: 30).passed, isFalse);
      final left = meterSteadiness(two().input(hand: {2}), target: 30);
      expect(left.value, 0);
      expect(left.passed, isTrue);
      expect(
        meterSteadiness(two().input(hand: {1}), target: 30).passed,
        isFalse,
      );
    });

    test('a mão que não está na rodada: não mede', () {
      final r = meterSteadiness(two().input(hand: {}), target: 30);
      expect(r.value, isNaN);
      expect(r.passed, isNull);
    });
  });

  group('fill', () {
    // A direita é a melodia nos tempos; a esquerda preenche no meio deles.
    _Scene fill(int melody, int filling, {int together = 90}) {
      final s = _Scene();
      for (var i = 0; i < 4; i++) {
        final at = i * 500.0;
        s.play(s.note('m$i', 72, at, at + 500), velocity: melody);
        s.play(s.note('c$i', 48, at, at + 250, staff: 2), velocity: together);
        s.play(
          s.note('f$i', 52, at + 250, at + 500, staff: 2),
          velocity: filling,
        );
      }
      return s;
    }

    test('o preenchimento abaixo passa; acima reprova', () {
      final soft = meterFill(
        fill(80, 60).input(voice: BalanceVoice.right),
        target: 8,
      );
      // As notas da esquerda junto com a melodia não são preenchimento.
      expect(soft.value, 20);
      expect(soft.passed, isTrue);
      final loud = meterFill(
        fill(70, 85).input(voice: BalanceVoice.right),
        target: 8,
      );
      expect(loud.value, -15);
      expect(loud.passed, isFalse);
    });

    test('sem dado: força fixa, sem voz ou sem preenchimento', () {
      for (final r in [
        meterFill(
          fill(80, 80, together: 80).input(voice: BalanceVoice.right),
          target: 8,
        ),
        meterFill(fill(80, 60).input(), target: 8),
        meterFill(_row([60, 70]).input(voice: BalanceVoice.right), target: 8),
      ]) {
        expect(r.value, isNaN);
        expect(r.passed, isNull);
      }
    });
  });

  group('melodia sobre acompanhamento', () {
    test('dentro, fora e sem dado', () {
      expect(meterMelodyOver([90, 90], [70, 70], target: 15).passed, isTrue);
      expect(meterMelodyOver([75, 75], [70, 70], target: 15).passed, isFalse);
      expect(meterMelodyOver([80, 80], [80, 80], target: 15).value, isNaN);
      expect(meterMelodyOver([], [70], target: 15).value, isNaN);
    });
  });
}
