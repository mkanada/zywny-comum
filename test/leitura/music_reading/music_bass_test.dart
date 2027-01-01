// LM16: o baixo gerado pelas cifras, com o Verovio de verdade: as cifras do
// `music.json`, o MEI derivado (a pauta de fá trocada por uma nota por compasso)
// e o que o Verovio lê dele.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_bass.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_toolkit.dart';
import 'package:zywny_comum/leitura/music_reading/music_verovio.dart';

import 'music_support.dart';

/// O Verovio com [data] carregada (a mesma semente de ids do app).
ToolkitMusicVerovio _load(String data) {
  final toolkit = openMusicToolkit();
  toolkit.resetOptions();
  toolkit.setOptions('{"xmlIdSeed":1}');
  expect(toolkit.loadData(data), isTrue);
  return ToolkitMusicVerovio(toolkit);
}

/// O baixo gerado da partitura de `fixtures/src/` e a leitura do original.
({MusicBassMei bass, MusicRead original}) _derive(String name) {
  final live = _load(musicFixtureText(name));
  final original = readMusic(live);
  final bass = musicBassOf(musicSnapshotWithDerivation(live));
  return (bass: bass!, original: original);
}

/// As notas da pauta de fá do MEI [mei], por compasso, como MIDI.
List<List<int>> _bassMidis(String mei) {
  final piece = readMusic(_load(mei)).piece;
  return [
    for (var m = 0; m < piece.measures.length; m++)
      [
        for (final note in piece.onStaff(2))
          if (note.measure == m && !note.rest) note.midi!,
      ]..sort(),
  ];
}

void main() {
  test('o MEI derivado não leva a introdução (o treino não a inclui)', () {
    final bass = _derive('intro').bass;
    for (final mei in [bass.bassOnly, bass.withFifth]) {
      final live = _load(mei);
      final read = readMusic(live);
      expect(read.piece.introMeasures, 0);
      expect(read.piece.measures, hasLength(4));
    }
  }, skip: musicVerovioSkip);

  test('o MEI derivado guarda o andamento da introdução (sem ele, o Verovio '
      'toca a 120)', () {
    final live = _load(musicFixtureText('intro'));
    final snapshot = musicSnapshotWithDerivation(live);
    expect(readMusic(live).piece.tempoBpm, 90);
    final bass = musicBassOf(snapshot)!;
    for (final mei in [bass.bassOnly, bass.withFifth]) {
      expect(readMusic(_load(mei)).piece.tempoBpm, 90);
    }
    // a mão em acordes: música de uma pauta só, com a introdução e o andamento nela
    final sheet = _load(musicFixtureText('folha-intro'));
    expect(readMusic(sheet).piece.tempoBpm, 90);
    final hand = musicChordHandOf(musicSnapshotWithDerivation(sheet));
    expect(hand, isNotNull);
    expect(readMusic(_load(hand!)).piece.tempoBpm, 90);
  }, skip: musicVerovioSkip);

  group('cifras.musicxml (sol maior, 5 compassos)', () {
    test('as cifras vêm do music.json: baixo escrito e quinta diminuta', () {
      final sheet = musicChordsOf(
        _load(musicFixtureText('cifras')).let((live) => live.musicJson()),
      );
      expect(sheet.chords, hasLength(5));
      final slash = sheet.chords[2]; // D7/F♯
      expect(slash.rootStep, 1);
      expect(slash.bassStep, 3);
      expect(slash.bassAlter, 1);
      expect(sheet.chords[3].fifthAlter, -1, reason: 'si diminuto');
      expect(sheet.fifths.values.toSet(), {1});
    }, skip: musicVerovioSkip);

    test('só o baixo: uma nota por compasso, a do primeiro acorde; sem cifra '
        'vale a anterior; o baixo escrito (D7/F♯) toca F♯', () {
      final bass = _derive('cifras').bass;
      expect(bass.bars, 5);
      expect(_bassMidis(bass.bassOnly), [
        [43], // sol2 (G)
        [40], // mi2 (Em, o primeiro do compasso)
        [54], // fá♯3 (D7/F♯ vale: é a cifra anterior), perto do ré3 original
        [47], // si2 (Bdim)
        [43], // sol2 (C/G toca o sol)
      ]);
    }, skip: musicVerovioSkip);

    test('o MEI derivado não leva as cifras (<harm>): a tela não as desenha, '
        'e o original as tem', () {
      final live = _load(musicFixtureText('cifras'));
      final snapshot = musicSnapshotWithDerivation(live);
      expect(snapshot.mei, contains('<harm'), reason: 'o original tem cifras');
      final bass = musicBassOf(snapshot)!;
      expect(bass.bassOnly, isNot(contains('<harm')));
      expect(bass.withFifth, isNot(contains('<harm')));
      // E a partitura que o Verovio desenha dele não tem o texto da cifra.
      final toolkit = openMusicToolkit();
      toolkit.resetOptions();
      expect(toolkit.loadData(bass.bassOnly), isTrue);
      expect(toolkit.renderToSVG(1), isNot(contains('class="harm"')));
    }, skip: musicVerovioSkip);

    test('com a quinta: a quinta do acorde acima do baixo; diminuta no Bdim; '
        'em C/G a segunda nota é a fundamental', () {
      final bass = _derive('cifras').bass;
      expect(_bassMidis(bass.withFifth), [
        [43, 50], // sol2 + ré3
        [40, 47], // mi2 + si2
        [54, 57], // fá♯3 + lá3 (a quinta de ré)
        [47, 53], // si2 + fá3 (fá natural: a quinta diminuta, em sol maior)
        [43, 48], // sol2 + dó3 (a quinta de C é o próprio sol do baixo)
      ]);
    }, skip: musicVerovioSkip);

    test('a melodia do original não muda, nem os ids das notas dela', () {
      final derived = _derive('cifras');
      final again = readMusic(_load(derived.bass.withFifth)).piece;
      final melody = [
        for (final note in again.onStaff(1))
          if (!note.rest) note.midi,
      ];
      final first = [
        for (final note in derived.original.piece.onStaff(1))
          if (!note.rest) note.midi,
      ];
      expect(melody, first);
      expect(again.measures.length, derived.original.piece.measures.length);
    }, skip: musicVerovioSkip);

    test('todo id do MEI derivado tem o prefixo (sem colisão com os ids que o '
        'Verovio gera na carga)', () {
      final bass = _derive('cifras').bass;
      final ids = RegExp(r'xml:id="([^"]*)"')
          .allMatches(bass.withFifth)
          .map((m) => m.group(1)!);
      expect(ids, isNotEmpty);
      expect(ids.every((id) => id.startsWith('g-')), isTrue);
    }, skip: musicVerovioSkip);

    test('a anacruse e a introdução não ganham baixo', () {
      final menor = _derive('menor');
      expect(
        menor.bass.bars,
        8,
        reason: 'a anacruse (compasso 0) fica de fora',
      );
      expect(_bassMidis(menor.bass.bassOnly).first, isEmpty);
    }, skip: musicVerovioSkip);
  });

  test('sem cifra, não há baixo a gerar', () {
    final live = _load(minimalMeiWithNotes());
    expect(musicBassOf(musicSnapshotWithDerivation(live)), isNull);
  }, skip: musicVerovioSkip);

  test('um retrato sem o MEI e o music.json (a Web) não gera baixo', () {
    final live = _load(musicFixtureText('cifras'));
    expect(musicBassOf(musicSnapshotOf(live)), isNull);
  }, skip: musicVerovioSkip);

  group('LP24.4: a mão esquerda em acordes (folha.musicxml, fá maior, uma '
      'pauta só)', () {
    /// A mão esquerda gerada: por compasso, cada acorde como [onde começa no
    /// compasso, quanto dura, os MIDI de baixo para cima], em semínimas. A nota
    /// ligada à anterior não é um ataque novo: a duração dela soma na do acorde.
    List<List<List<Object>>> chordsOf(String mei) {
      final piece = readMusic(_load(mei)).piece;
      return [
            for (var m = 0; m < piece.measures.length; m++)
              () {
                final start = piece.measures[m].start;
                final byOnset = <double, List<MusicNote>>{};
                for (final note in piece.onStaff(2)) {
                  if (note.measure != m || note.rest) continue;
                  byOnset.putIfAbsent(note.onset, () => []).add(note);
                }
                final attacks = <(double, double, List<int>)>[];
                for (final onset in byOnset.keys.toList()..sort()) {
                  final notes = byOnset[onset]!;
                  if (notes.first.tieEnd) {
                    final last = attacks.removeLast();
                    attacks.add((
                      last.$1,
                      last.$2 + notes.first.length,
                      last.$3,
                    ));
                    continue;
                  }
                  attacks.add((
                    onset - start,
                    notes.first.length,
                    [for (final n in notes) n.midi!]..sort(),
                  ));
                }
                return attacks;
              }(),
          ]
          .map(
            (bar) => [
              for (final chord in bar) [chord.$1, chord.$2, chord.$3],
            ],
          )
          .toList();
    }

    test('um acorde por troca de cifra, até a próxima (a última até o fim do '
        'compasso); sem cifra vale a anterior; a cifra completa; a oitava '
        'perto do dó3', () {
      final live = _load(musicFixtureText('folha'));
      final mei = musicChordHandOf(musicSnapshotWithDerivation(live))!;
      expect(chordsOf(mei), [
        [
          [
            0.0,
            4.0,
            [53, 57, 60],
          ], // F: fá3 lá3 dó4
        ],
        [
          [
            0.0,
            1.0,
            [46, 50, 53],
          ], // B♭ no 1.º tempo: si♭2 ré3 fá3
          [
            1.0,
            3.0,
            [43, 46, 50, 53],
          ], // Gm7 no 2.º: sol2 si♭2 ré3 fá3
        ],
        [
          [
            0.0,
            2.5,
            [48, 52, 55, 58],
          ], // C7 até o 3.º tempo e meio (ligado)
          [
            2.5,
            1.5,
            [45, 48, 53],
          ], // F/A: o lá embaixo
        ],
        [
          [
            0.0,
            4.0,
            [45, 48, 53],
          ], // sem cifra: o F/A de antes
        ],
        [
          [
            0.0,
            4.0,
            [47, 50, 53, 56],
          ], // Bdim7: si2 ré3 fá3 lá♭3
        ],
        [
          [
            0.0,
            2.0,
            [48, 52, 55, 58],
          ], // C7
          [
            2.0,
            2.0,
            [53, 57, 60],
          ], // F
        ],
      ]);
    }, skip: musicVerovioSkip);

    test('a melodia e os ids dela não mudam; todo id tem o prefixo; sem as '
        'cifras (<harm>); a pauta de fá é criada', () {
      final live = _load(musicFixtureText('folha'));
      final original = readMusic(live).piece;
      final snapshot = musicSnapshotWithDerivation(live);
      final mei = musicChordHandOf(snapshot)!;
      final again = readMusic(_load(mei)).piece;
      expect(original.onStaff(2), isEmpty, reason: 'a folha tem uma pauta só');
      expect(
        [for (final n in again.onStaff(1)) n.id],
        [for (final n in original.onStaff(1)) 'g-${n.id}'],
      );
      expect(mei, isNot(contains('<harm')));
      final ids = RegExp(r'xml:id="([^"]*)"')
          .allMatches(mei)
          .map((m) => m.group(1)!);
      expect(ids.every((id) => id.startsWith('g-')), isTrue);
      // Os ids não mudam de uma geração para outra (a rodada e o plano leem
      // o mesmo MEI duas vezes).
      expect(musicChordHandOf(snapshot), mei);
    }, skip: musicVerovioSkip);

    test(
      'o baixo (LM16) também tem onde ser escrito na música de uma pauta',
      () {
        final live = _load(musicFixtureText('folha'));
        final bass = musicBassOf(musicSnapshotWithDerivation(live))!;
        expect(bass.bars, 6);
        expect(_bassMidis(bass.bassOnly).first, [53]); // fá3
      },
      skip: musicVerovioSkip,
    );

    test(
      'com acompanhamento escrito não se gera (a rodada toca o original)',
      () {
        final live = _load(musicFixtureText('cifras'));
        expect(musicChordHandOf(musicSnapshotWithDerivation(live)), isNull);
      },
      skip: musicVerovioSkip,
    );

    test('sem cifra, ou sem o MEI e o music.json (a Web), não se gera', () {
      final bare = _load(
        musicFixtureText('folha')
            .replaceAll(RegExp(r'<harmony>[\s\S]*?</harmony>'), ''),
      );
      expect(musicChordHandOf(musicSnapshotWithDerivation(bare)), isNull);
      final web = _load(musicFixtureText('folha'));
      expect(musicChordHandOf(musicSnapshotOf(web)), isNull);
    }, skip: musicVerovioSkip);
  });

  test('musicDerivedName troca a extensão por .mei', () {
    expect(musicDerivedName('santo.musicxml'), 'santo.mei');
    expect(musicDerivedName('a.b.mxl'), 'a.b.mei');
    expect(musicDerivedName('sem-extensao'), 'sem-extensao.mei');
  });
}

extension<T> on T {
  R let<R>(R Function(T it) block) => block(this);
}

/// Um MEI mínimo de duas pautas sem nenhuma cifra.
String minimalMeiWithNotes() => minimalMei(
  measures: '<measure n="1"><staff n="1"><layer n="1"><note dur="1" pname="c" oct="4"/></layer></staff></measure>',
);
