// LM02/LM03: a música lida pelo Verovio (`readMusic`). Os testes abrem o Verovio
// de verdade (as partituras de `fixtures/src/` e MEI mínimos escritos aqui;
// sem a `libverovio.so` são pulados) e, à parte, um Verovio de mentira confere o
// que o leitor faz com o que ele entrega (as faltas, a fórmula de compasso, a
// repetição com casas), sem depender da biblioteca.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_verovio.dart';

import 'package:zywny_comum/leitura/music_reading/music_toolkit.dart';

import 'music_support.dart';

MusicNote _firstAttack(MusicPiece piece) =>
    piece.notes.firstWhere((note) => note.attack);

void main() {
  test('os cinco MusicXML de teste estão versionados', () {
    for (final name in ['ode', 'intro', 'menor', 'recusa', 'corte']) {
      expect(
        File('$musicFixtures/src/$name.musicxml').existsSync(),
        isTrue,
        reason: name,
      );
    }
  });

  group('ode (ré maior, 4/4, ♩ 100, 8 compassos)', () {
    late MusicPiece piece;
    late MusicRead read;
    setUpAll(() {
      read = musicOfFixture('ode');
      piece = read.piece;
    });

    test('compassos de 4 semínimas, um depois do outro', () {
      expect(piece.measures, hasLength(8));
      for (var i = 0; i < piece.measures.length; i++) {
        expect(piece.measures[i].start, 4.0 * i, reason: 'compasso $i');
        expect(piece.measures[i].length, 4.0, reason: 'compasso $i');
      }
    });

    test('armadura, fórmula, andamento e nenhuma troca', () {
      expect(piece.keyFifths, 2);
      expect(piece.keyChanges, 0);
      expect(piece.meters, ['4/4']);
      expect(piece.tempoBpm, 100);
      expect(piece.introMeasures, 0);
    });

    test('pauta 1 com 30 notas; a primeira é fá♯4 da armadura', () {
      final staff1 = piece.onStaff(1).toList();
      expect(staff1, hasLength(30));
      final first = staff1.first;
      expect(first.step, 3);
      expect(first.octave, 4);
      expect(first.alter, 1);
      expect(first.midi, 66);
    });

    test(
      'a pontuada do compasso 4 tem 1,5 semínima e a colcheia vem em 13,5',
      () {
        final dotted = piece.notes.firstWhere(
          (n) => n.staff == 1 && n.measure == 3 && n.dots == 1,
        );
        expect(dotted.length, 1.5);
        expect(dotted.onset, 12);
        final eighth = piece.notes.firstWhere(
          (n) => n.staff == 1 && n.measure == 3 && n.dur == 8,
        );
        expect(eighth.onset, 13.5);
        expect(eighth.length, 0.5);
      },
    );

    test('pauta 2: 16 acordes de duas notas', () {
      final staff2 = piece.onStaff(2).toList();
      expect(staff2, hasLength(32));
      expect({for (final n in staff2) n.onset}, hasLength(16));
    });

    test('o tempo: a primeira nota em 0 ms, quatro semínimas em 2400 ms', () {
      final times = read.times;
      expect(times.startMs[_firstAttack(piece).id], 0);
      expect(times.tempoBpm, 100);
      expect(times.msAt(piece, 4) - times.msAt(piece, 0), closeTo(2400, 1e-6));
    });

    test('a colcheia do compasso 4 (onset 13,5) começa em 8100 ms', () {
      final times = read.times;
      final mi = piece.notes.firstWhere(
        (n) => n.attack && n.staff == 1 && n.onset == 13.5,
      );
      expect(mi.dur, 8);
      expect(times.startMs[mi.id], closeTo(8100, 1e-6));
      expect(times.msAt(piece, 13.5), closeTo(8100, 1e-6));
    });

    test('depois da última nota segue o último andamento', () {
      final times = read.times;
      final last = piece.notes.where((n) => n.attack).last.onset;
      expect(
        times.msAt(piece, last + 4) - times.msAt(piece, last),
        closeTo(4 * 600, 1e-6),
      );
    });
  }, skip: musicVerovioSkip);

  test('ode transposta por −2: dó maior, mi4 no começo e dó4 no fim', () {
    final piece = musicOfFixture('ode.t-2').piece;
    expect(piece.keyFifths, 0);
    final staff1 = piece.onStaff(1).toList();
    expect(staff1.first.step, 2);
    expect(staff1.first.octave, 4);
    expect(staff1.last.step, 0);
    expect(staff1.last.octave, 4);
    expect(staff1.last.onset, 30.0); // a mínima do compasso 8 (batida 3)
  }, skip: musicVerovioSkip);

  test('intro: 2 compassos pulados, 3/4, repetição de 1 a 4, ♩ 90', () {
    final read = musicOfFixture('intro');
    final piece = read.piece;
    expect(piece.introMeasures, 2);
    expect(piece.measures.map((m) => m.label), ['1', '2', '3', '4']);
    expect(piece.meters, ['3/4']);
    expect(piece.measures.first.repeatStart, isTrue);
    expect(piece.measures.last.repeatEnd, isTrue);
    final cSharp = piece.notes.singleWhere(
      (n) => n.step == 0 && n.octave == 5 && n.alter == 1,
    );
    expect(cSharp.midi, 73);
    // A introdução não conta: a primeira nota da peça é o tempo 0, e três
    // semínimas a ♩ 90 são 2000 ms.
    expect(_firstAttack(piece).onset, 0);
    expect(
      read.times.msAt(piece, 3) - read.times.msAt(piece, 0),
      closeTo(2000, 1),
    );
  }, skip: musicVerovioSkip);

  test('menor: anacruse de 1 semínima, o compasso 1 começa em 1 (750 ms)', () {
    final read = musicOfFixture('menor');
    final piece = read.piece;
    expect(piece.measures, hasLength(9));
    expect(piece.measures.first.label, '0');
    expect(piece.measures.first.length, 1.0);
    expect(piece.measures[1].start, 1.0);
    expect(piece.meters, ['2/4']);
    expect(_firstAttack(piece).onset, 0);
    expect(
      read.times.msAt(piece, 1) - read.times.msAt(piece, 0),
      closeTo(750, 1),
    );
  }, skip: musicVerovioSkip);

  test('menor transposta por 5: sol♯4 com a armadura em dó maior', () {
    final piece = musicOfFixture('menor.t5').piece;
    final sharp = piece.notes.singleWhere(
      (n) => n.step == 4 && n.octave == 4 && n.alter == 1,
    );
    expect(sharp.midi, 68);
    expect(piece.keyFifths, 0);
  }, skip: musicVerovioSkip);

  test('recusa: 6/8, um trinado, voz 2 na pauta 1, semicolcheia e acorde', () {
    final piece = musicOfFixture('recusa').piece;
    expect(piece.meters, ['6/8']);
    expect(piece.ornaments, 1);
    expect(piece.ornamented, hasLength(1));
    expect(piece.notes.any((n) => n.staff == 1 && n.layer == 2), isTrue);
    final sixteenth = piece.notes.firstWhere((n) => n.dur == 16);
    expect(sixteenth.length, 0.25);
    final chords = <String, List<MusicNote>>{};
    for (final n in piece.onStaff(1).where((n) => !n.rest)) {
      chords.putIfAbsent('${n.layer}@${n.onset}', () => []).add(n);
    }
    expect(chords.values.where((notes) => notes.length == 2), isNotEmpty);
  }, skip: musicVerovioSkip);

  group('o que o Verovio faz com a notação (MEI mínimo)', () {
    test(
      'ligadura: a nota que abre é tieStart e a seguinte, tieEnd, sem ataque',
      () {
        final piece = musicOfText(
          minimalMei(
            measures: '''
<measure n="1">
  <staff n="1"><layer n="1">
    <note xml:id="a1" dur="4" oct="4" pname="c"/>
    <note xml:id="a2" dur="2" oct="4" pname="c"/>
    <note xml:id="a3" dur="4" oct="4" pname="d"/>
  </layer></staff>
  <tie xml:id="t1" startid="#a1" endid="#a2"/>
</measure>
<measure n="2">
  <staff n="1"><layer n="1">
    <note xml:id="b1" dur="1" oct="4" pname="e"/>
  </layer></staff>
</measure>
''',
          ),
        ).piece;
        final byId = {for (final n in piece.notes) n.id: n};
        expect(byId['a1']!.tieStart, isTrue);
        expect(byId['a1']!.tieEnd, isFalse);
        expect(byId['a2']!.tieEnd, isTrue);
        expect(byId['a2']!.attack, isFalse);
        expect(byId['a3']!.tieEnd, isFalse);
        expect(byId['a3']!.attack, isTrue);
      },
      skip: musicVerovioSkip,
    );

    test('ligadura pelo atributo tie="m" conta nos dois lados', () {
      final piece = musicOfText(
        minimalMei(
          measures: '''
<measure n="1"><staff n="1"><layer n="1">
  <note xml:id="m1" dur="4" oct="4" pname="c" tie="i"/>
  <note xml:id="m2" dur="4" oct="4" pname="c" tie="m"/>
  <note xml:id="m3" dur="4" oct="4" pname="c" tie="t"/>
</layer></staff></measure>
''',
        ),
      ).piece;
      final byId = {for (final n in piece.notes) n.id: n};
      expect(byId['m1']!.tieStart, isTrue);
      expect(byId['m2']!.tieStart && byId['m2']!.tieEnd, isTrue);
      expect(byId['m3']!.tieEnd, isTrue);
    }, skip: musicVerovioSkip);

    test('quiáltera de três no tempo de duas: a semínima vale 2/3', () {
      final piece = musicOfText(
        minimalMei(
          measures: '''
<measure n="1"><staff n="1"><layer n="1">
  <tuplet num="3" numbase="2">
    <note xml:id="t1" dur="4" oct="4" pname="c"/>
    <note xml:id="t2" dur="4" oct="4" pname="d"/>
    <note xml:id="t3" dur="4" oct="4" pname="e"/>
  </tuplet>
  <rest xml:id="r1" dur="2"/>
</layer></staff></measure>
''',
        ),
      ).piece;
      final triplet = piece.notes.where((n) => n.tuplet).toList();
      expect(triplet, hasLength(3));
      expect(triplet[1].onset, closeTo(2 / 3, 1e-9));
      expect(triplet.every((n) => (n.length - 2 / 3).abs() < 1e-9), isTrue);
      final rest = piece.notes.singleWhere((n) => n.rest);
      expect(rest.onset, closeTo(2, 1e-9));
      expect(rest.length, closeTo(2, 1e-9));
    }, skip: musicVerovioSkip);

    test('apojatura não tem tempo e a pausa de compasso mede a fórmula', () {
      final piece = musicOfText(
        minimalMei(
          meter: '<meterSig count="3" unit="4"/>',
          measures: '''
<measure n="1"><staff n="1"><layer n="1">
  <graceGrp>
    <note xml:id="g1" dur="8" oct="4" pname="b" grace="unacc"/>
  </graceGrp>
  <note xml:id="n1" dur="2" oct="5" pname="c"/>
  <note xml:id="n2" dur="4" oct="5" pname="d"/>
</layer></staff></measure>
<measure n="2"><staff n="1"><layer n="1">
  <mRest xml:id="mr"/>
</layer></staff></measure>
''',
        ),
      ).piece;
      final grace = piece.notes.firstWhere((n) => n.id == 'g1');
      expect(grace.grace, isTrue);
      expect(grace.length, 0);
      expect(grace.attack, isFalse);
      final mRest = piece.notes.firstWhere((n) => n.id == 'mr');
      expect(mRest.rest, isTrue);
      expect(mRest.onset, closeTo(3, 1e-9));
      expect(mRest.length, closeTo(3, 1e-9));
      expect(piece.measures[1].length, closeTo(3, 1e-9));
    }, skip: musicVerovioSkip);

    test('troca de armadura: conta uma vez, e a armadura do começo vale', () {
      final piece = musicOfText(
        minimalMei(
          keySig: '<keySig sig="1s"/>',
          measures: '''
<measure n="1"><staff n="1"><layer n="1">
  <note xml:id="a1" dur="1" oct="4" pname="g"/>
</layer></staff></measure>
<measure n="2"><staff n="1"><layer n="1">
  <keySig sig="2f"/>
  <note xml:id="a2" dur="1" oct="4" pname="g"/>
</layer></staff></measure>
''',
        ),
      ).piece;
      expect(piece.keyFifths, 1);
      expect(piece.keyChanges, 1);
    }, skip: musicVerovioSkip);
  });

  group('repetição com casas: a música é a escrita, uma vez', () {
    // 1 (repete) 2 | casa 1: 3 | casa 2: 4 | 5. O Verovio toca 1 2 3 1 2 4 5; a
    // peça escrita é 1 2 3 4 5, cada compasso de 4 semínimas a ♩ 120 (2000 ms).
    String measure(int n, String pitch, {String attrs = ''}) =>
        '<measure n="$n" $attrs><staff n="1"><layer n="1">'
        '<note xml:id="n$n" dur="1" oct="4" pname="$pitch"/>'
        '</layer></staff></measure>';
    final mei = minimalMei(
      measures:
          '${measure(1, 'c', attrs: 'left="rptstart"')}'
          '${measure(2, 'd')}'
          '<ending n="1">${measure(3, 'e', attrs: 'right="rptend"')}</ending>'
          '<ending n="2">${measure(4, 'f')}</ending>'
          '${measure(5, 'g')}',
    );

    test('os compassos e as notas seguem a ordem da partitura', () {
      final piece = musicOfText(mei).piece;
      expect(piece.measures.map((m) => m.label), ['1', '2', '3', '4', '5']);
      for (var i = 0; i < 5; i++) {
        expect(piece.measures[i].start, 4.0 * i, reason: 'compasso ${i + 1}');
        expect(piece.measures[i].length, 4.0, reason: 'compasso ${i + 1}');
      }
      expect(piece.measures[0].repeatStart, isTrue);
      expect(piece.measures[2].repeatEnd, isTrue);
      for (var i = 1; i <= 5; i++) {
        final note = piece.notes.singleWhere((n) => n.id == 'n$i');
        expect(note.onset, 4.0 * (i - 1), reason: 'nota n$i');
      }
    }, skip: musicVerovioSkip);

    test('o tempo em milissegundos também é o da peça escrita uma vez', () {
      final read = musicOfText(mei);
      for (var i = 1; i <= 5; i++) {
        expect(
          read.times.startMs['n$i'],
          closeTo(2000.0 * (i - 1), 1e-6),
          reason: 'nota n$i',
        );
      }
      expect(
        read.times.msAt(read.piece, 20) - read.times.msAt(read.piece, 0),
        closeTo(10000, 1e-6),
      );
    }, skip: musicVerovioSkip);
  });

  group('o retrato guardado (o que o app recebe do isolate)', () {
    test(
      'musicSnapshotOf: lê o mesmo que o Verovio vivo, e passa por JSON',
      () {
        final toolkit = openMusicToolkit();
        final live = loadMusic(toolkit, musicFixtureText('intro'));
        final snapshot = musicSnapshotOf(ToolkitMusicVerovio(toolkit));
        final again = readMusic(
          SnapshotMusicVerovio.fromJson(snapshot.toJson()),
        );
        expect(again.piece.measures.map((m) => m.label), [
          for (final m in live.piece.measures) m.label,
        ]);
        expect(again.piece.notes.map((n) => n.id), [
          for (final n in live.piece.notes) n.id,
        ]);
        expect(again.piece.introMeasures, 2);
        expect(again.piece.meters, live.piece.meters);
      },
      skip: musicVerovioSkip,
    );

    test('musicNoteIds traz as notas de fora também (a introdução)', () {
      final toolkit = openMusicToolkit();
      final read = loadMusic(toolkit, musicFixtureText('intro'));
      final ids = musicNoteIds(ToolkitMusicVerovio(toolkit));
      final measured = {
        for (final n in read.piece.notes)
          if (!n.rest) n.id,
      };
      expect(ids.containsAll(measured), isTrue);
      expect(ids.length, greaterThan(measured.length));
    }, skip: musicVerovioSkip);
  });

  group('o leitor sobre o que o Verovio entrega (sem a biblioteca)', () {
    test('compasso do meio que o timemap não traz é erro; os do fim, não', () {
      Map<String, Object?> measure(String id, String note) => _measure(id, [
        _meterSig([_digit(4, 1000), _digit(4, 2000)]),
        _layer([_note(note)]),
      ]);
      Map<String, Object?> tempo(String m, String n, double q, {String? off}) =>
          {
            'qstamp': q,
            'tstamp': q * 600,
            'measureOn': m,
            'on': [n],
            if (off != null) 'off': [off],
          };
      final pitches = {'n1': _pitch('c'), 'n2': _pitch('d'), 'n3': _pitch('e')};
      // O compasso 3 não está no timemap (o 2 é o último que toca).
      final end = {
        'qstamp': 8,
        'tstamp': 4800,
        'off': ['n2', 'n3'],
      };
      final tail = _FakeVerovio(
        scene: [measure('m1', 'n1'), measure('m2', 'n2'), measure('m3', 'n3')],
        timemap: [
          tempo('m1', 'n1', 0),
          tempo('m2', 'n2', 4, off: 'n1'),
          end,
        ],
        pitches: pitches,
      );
      final read = readMusic(tail);
      expect(read.piece.measures, hasLength(2));
      expect(read.piece.unplayedMeasures, 1);
      expect(read.piece.notes.map((n) => n.id), ['n1', 'n2']);
      // O 2 não está no timemap, mas o 3 está: buraco no meio.
      final hole = _FakeVerovio(
        scene: [measure('m1', 'n1'), measure('m2', 'n2'), measure('m3', 'n3')],
        timemap: [
          tempo('m1', 'n1', 0),
          tempo('m3', 'n3', 4, off: 'n1'),
          end,
        ],
        pitches: pitches,
      );
      expect(() => readMusic(hole), throwsFormatException);
    });

    test('uma nota sem tempo no timemap é erro, não lacuna calada', () {
      final fake = _FakeVerovio(
        scene: [
          _measure('m1', [
            _meterSig([_digit(4, 1000), _digit(4, 2000)]),
            _layer([_note('n1'), _note('n2')]),
          ]),
        ],
        timemap: [
          {
            'qstamp': 0,
            'tstamp': 0,
            'tempo': 100,
            'measureOn': 'm1',
            'on': ['n1'],
          },
          {
            'qstamp': 1,
            'tstamp': 600,
            'off': ['n1'],
          },
        ],
        pitches: {'n1': _pitch('c'), 'n2': _pitch('d')},
      );
      expect(
        () => readMusic(fake),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('n2'),
          ),
        ),
      );
    });

    test(
      'a fórmula de compasso é a que o Verovio desenhou (os algarismos)',
      () {
        for (final (glyphs, expected) in [
          ([_digit(6, 1000), _digit(8, 2000)], '6/8'),
          (
            [_digit(1, 1000, x: 10), _digit(2, 1000, x: 20), _digit(8, 2000)],
            '12/8',
          ),
          ([_glyph(0xE08A, 1500)], '4/4'),
          ([_glyph(0xE08B, 1500)], '2/2'),
        ]) {
          final fake = _FakeVerovio(
            scene: [
              _measure('m1', [
                _meterSig(glyphs),
                _layer([_note('n1')]),
              ]),
            ],
            timemap: _oneMeasureTimemap(),
            pitches: {'n1': _pitch('c')},
          );
          expect(readMusic(fake).piece.meters, [expected], reason: expected);
        }
      },
    );

    test('sem fórmula de compasso, o compasso não se lê', () {
      final fake = _FakeVerovio(
        scene: [
          _measure('m1', [
            _layer([_note('n1')]),
          ]),
        ],
        timemap: _oneMeasureTimemap(),
        pitches: {'n1': _pitch('c')},
      );
      expect(() => readMusic(fake), throwsFormatException);
    });

    test(
      'a repetição com casa não soma tempo: a casa 2 vem logo depois da 1',
      () {
        // Execução do Verovio: 1 2 (casa 1) 1' 3 (casa 2); ♩ 60, compasso de 4.
        final fake = _FakeVerovio(
          scene: [
            _measure('m1', [
              _meterSig([_digit(4, 1000), _digit(4, 2000)]),
              _layer([_note('n1')]),
            ]),
            _measure('m2', [
              _layer([_note('n2')]),
            ]),
            _measure('m3', [
              _layer([_note('n3')]),
            ]),
          ],
          timemap: [
            {
              'qstamp': 0,
              'tstamp': 0,
              'tempo': 60,
              'measureOn': 'm1',
              'on': ['n1'],
            },
            {
              'qstamp': 4,
              'tstamp': 4000,
              'measureOn': 'm2',
              'off': ['n1'],
              'on': ['n2'],
            },
            {
              'qstamp': 8,
              'tstamp': 8000,
              'measureOn': 'm1-rend2',
              'off': ['n2'],
              'on': ['n1-rend2'],
            },
            {
              'qstamp': 12,
              'tstamp': 12000,
              'measureOn': 'm3',
              'off': ['n1-rend2'],
              'on': ['n3'],
            },
            {
              'qstamp': 16,
              'tstamp': 16000,
              'off': ['n3'],
            },
          ],
          pitches: {'n1': _pitch('c'), 'n2': _pitch('d'), 'n3': _pitch('e')},
        );
        final read = readMusic(fake);
        expect(read.piece.measures.map((m) => m.start), [0, 4, 8]);
        expect(read.piece.measures.map((m) => m.length), [4, 4, 4]);
        expect(read.times.startMs['n3'], 8000);
        expect(read.piece.notes.singleWhere((n) => n.id == 'n3').onset, 8);
      },
    );
  });
}

/// Um Verovio de mentira: devolve o retrato (cena, timemap, MIDI e contexto de
/// notação) e os atributos que o teste montou.
class _FakeVerovio implements MusicVerovio {
  _FakeVerovio({
    required List<Map<String, Object?>> scene,
    required List<Map<String, Object?>> timemap,
    required Map<String, Map<String, Object?>> pitches,
  }) : _json = jsonEncode({
         'scene': {
           'pages': [
             {
               'root': {'class': 'score', 'id': 'score', 'children': scene},
             },
           ],
         },
         'timemap': timemap,
         'midi': {'notes': <Object?>[]},
         'pitchpos': {'events': pitches},
       });

  final String _json;

  @override
  String bridge() => _json;

  @override
  Map<String, String> attributes(String id) => _defaultAttrs(id);

  /// O `n` que o Verovio dá a cada compasso, pauta e voz do teste.
  Map<String, String> _defaultAttrs(String id) =>
      id.startsWith('m') || id.startsWith('staff') || id.startsWith('layer')
      ? {'n': id.startsWith('m') ? id.substring(1) : '1'}
      : const {};
}

Map<String, Object?> _measure(String id, List<Map<String, Object?>> inside) => {
  'class': 'measure',
  'id': id,
  'children': [
    {'class': 'staff', 'id': 'staff-$id', 'children': inside},
  ],
};

Map<String, Object?> _layer(List<Map<String, Object?>> events) => {
  'class': 'layer',
  'id': 'layer-${events.hashCode}',
  'children': events,
};

Map<String, Object?> _note(String id) => {'class': 'note', 'id': id};

Map<String, Object?> _meterSig(List<Map<String, Object?>> glyphs) => {
  'class': 'meterSig',
  'id': 'ms-${glyphs.hashCode}',
  'children': glyphs,
};

Map<String, Object?> _glyph(int code, double y, {double x = 0}) => {
  't': 'u',
  'g': 'Leipzig:${code.toRadixString(16).toUpperCase()}',
  'x': x,
  'y': y,
};

Map<String, Object?> _digit(int n, double y, {double x = 0}) =>
    _glyph(0xE080 + n, y, x: x);

Map<String, Object?> _pitch(String name) => {
  't': 'n',
  'pn': name,
  'o': 4,
  'alt': 0,
  'dur': 1,
};

List<Map<String, Object?>> _oneMeasureTimemap() => [
  {
    'qstamp': 0,
    'tstamp': 0,
    'tempo': 100,
    'measureOn': 'm1',
    'on': ['n1'],
  },
  {
    'qstamp': 4,
    'tstamp': 2400,
    'off': ['n1'],
  },
];
