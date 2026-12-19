// LP23.1: o que a música pede (`musicDemandsOf`), as dificuldades raras e o corte
// (`musicRaresOf`, `musicOutOfReach`), nas partituras escritas aqui (MEI, que o
// Verovio lê como qualquer outra). Os números de compasso são os índices de
// `MusicPiece.measures`.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_demands.dart';
import 'package:zywny_comum/leitura/music_reading/music_key.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_piece.dart';
import 'package:zywny_comum/leitura/music_reading/music_summary.dart';
import 'package:zywny_comum/leitura/music_reading/music_timemap.dart';

import 'music_support.dart';

/// A música lida e o que o medidor usa dela (a armadura do começo, as partes).
typedef _Music = ({
  MusicPiece piece,
  MusicParts parts,
  MusicKey key,
  MusicTimes times,
});

_Music _music(String mei) {
  final read = musicOfText(mei);
  final parts = musicParts(read.piece);
  return (
    piece: read.piece,
    parts: parts,
    key: musicKeyOf(read.piece, parts),
    times: read.times,
  );
}

/// As raras da música (só as categorias).
List<MusicRare> _rares(String mei) {
  final m = _music(mei);
  return [
    for (final r in musicRaresOf(m.piece, m.parts, m.key, m.times)) r.rare,
  ];
}

/// Os itens da melodia, pela chave.
Map<String, MusicDemand> _items(String mei) {
  final m = _music(mei);
  final demands = musicDemandsOf(m.piece, m.parts, m.key);
  return {for (final d in demands) d.key: d};
}

/// O nome da nota (letra) e o grau diatônico (dó4 = 28) em MEI.
const List<String> _letters = ['c', 'd', 'e', 'f', 'g', 'a', 'b'];

/// Uma nota de grau [degree] (dó4 = 28), com a figura e, se houver, o acidente.
String _note(
  String id,
  int degree, {
  String dur = '4',
  String accid = '',
  String dots = '',
}) =>
    '<note xml:id="$id" dur="$dur"${dots.isEmpty ? '' : ' dots="$dots"'} '
    'oct="${degree ~/ 7}" pname="${_letters[degree % 7]}"'
    '${accid.isEmpty ? '' : ' accid="$accid"'}/>';

/// Um compasso com as notas [body] numa voz só.
String _measure(int n, String body) =>
    '<measure n="$n"><staff n="1"><layer n="1">$body</layer></staff></measure>';

/// Um compasso com uma mínima ligada à seguinte (a ligadura fica fora da voz,
/// como o Verovio a lê).
String _tiedMeasure() {
  final notes = '${_note('b1', 32, dur: '2')}${_note('b2', 32, dur: '2')}';
  return '<measure n="2"><staff n="1"><layer n="1">$notes</layer></staff>'
      '<tie xml:id="t1" startid="#b1" endid="#b2"/></measure>';
}

/// Quatro semínimas de graus [degrees], com ids `<prefix><i>`.
String _quarters(String prefix, List<int> degrees) =>
    [for (var i = 0; i < degrees.length; i++) _note('$prefix$i', degrees[i])]
        .join();

void main() {
  group('as raras, uma a uma', () {
    test('quiáltera sozinha: uma rara, e a música segue no alcance', () {
      final mei = minimalMei(
        measures: _measure(
          1,
          '<tuplet num="3" numbase="2">'
          '${_note('t1', 28)}${_note('t2', 30)}${_note('t3', 32)}'
          '</tuplet><rest xml:id="r" dur="2"/>',
        ),
      );
      final m = _music(mei);
      final rares = musicRaresOf(m.piece, m.parts, m.key, m.times);
      expect([for (final r in rares) r.rare], [MusicRare.tuplet]);
      expect(rares.single.detail, 'quiáltera (compasso 1)');
      expect(musicOutOfReach(rares), isFalse);
    }, skip: musicVerovioSkip);

    test('3/4 e 6/8 não são raras; 5/8 é', () {
      final threeFour = minimalMei(
        meter: '<meterSig count="3" unit="4"/>',
        measures: _measure(1, _quarters('a', [28, 30, 32])),
      );
      expect(_rares(threeFour), isEmpty);
      // Duas semínimas pontuadas são um compasso de 6/8 (3 semínimas).
      final sixEight = minimalMei(
        meter: '<meterSig count="6" unit="8"/>',
        measures: _measure(
          1,
          _note('e0', 28, dots: '1') + _note('e1', 30, dots: '1'),
        ),
      );
      expect(_rares(sixEight), isEmpty);
      // Uma semínima pontuada e uma semínima são 5/8 (2,5 semínimas).
      final fiveEight = minimalMei(
        meter: '<meterSig count="5" unit="8"/>',
        measures: _measure(1, _note('f0', 28, dots: '1') + _note('f1', 30)),
      );
      expect(_rares(fiveEight), [MusicRare.meter]);
    }, skip: musicVerovioSkip);

    test('troca de fórmula é rara', () {
      final mei = minimalMei(
        meter: '<meterSig count="3" unit="4"/>',
        measures:
            _measure(1, _quarters('a', [28, 30, 32])) +
            _measure(
              2,
              '<meterSig count="4" unit="4"/>${_quarters('b', [28, 30, 32, 34])}',
            ),
      );
      final m = _music(mei);
      final rares = musicRaresOf(m.piece, m.parts, m.key, m.times);
      expect([for (final r in rares) r.rare], [MusicRare.meter]);
      expect(rares.single.detail, contains('troca de fórmula'));
    }, skip: musicVerovioSkip);

    test('extensão: dó3 a dó5 são 15 graus, mais de 14; dó4 a dó5 não', () {
      final wide = minimalMei(
        measures: _measure(
          1,
          _note('w1', 21, dur: '2') + _note('w2', 35, dur: '2'),
        ),
      );
      expect(_rares(wide), [MusicRare.range]);
      final narrow = minimalMei(
        measures: _measure(
          1,
          _note('n1', 28, dur: '2') + _note('n2', 35, dur: '2'),
        ),
      );
      expect(_rares(narrow), isEmpty);
    }, skip: musicVerovioSkip);

    test('velocidade: oito colcheias por compasso (4 notas/s) são rara; semínimas não', () {
      String colcheias(String prefix) => _measure(
        prefix == 'a' ? 1 : 2,
        [for (var i = 0; i < 8; i++) _note('$prefix$i', 28, dur: '8')].join(),
      );
      final fast = minimalMei(measures: colcheias('a') + colcheias('b'));
      expect(_rares(fast), [MusicRare.speed]);
      final slow = minimalMei(
        measures:
            _measure(1, _quarters('a', [28, 30, 32, 33])) +
            _measure(2, _quarters('b', [28, 30, 32, 33])),
      );
      expect(_rares(slow), isEmpty);
    }, skip: musicVerovioSkip);

    test('modulação conta uma só: a troca de armadura e as alteradas', () {
      // Dó maior, depois ré maior (duas sustenidos): F♯, C♯, G♯ e D♯ são
      // alteradas relativas ao começo (quatro, mais de três), e a troca de
      // armadura também: uma só rara.
      final mei = minimalMei(
        measures:
            _measure(1, _quarters('a', [28, 29, 30, 31])) +
            _measure(
              2,
              '<keySig sig="2s"/>'
              '${_note('b1', 31, accid: 's')}${_note('b2', 35, accid: 's')}'
              '${_note('b3', 32, accid: 's')}${_note('b4', 36, accid: 's')}',
            ) +
            _measure(
              3,
              '${_note('c1', 32, accid: 's')}${_note('c2', 30)}'
              '${_note('c3', 31, accid: 's')}${_note('c4', 30)}',
            ),
      );
      final m = _music(mei);
      final rares = musicRaresOf(m.piece, m.parts, m.key, m.times);
      expect([for (final r in rares) r.rare], [MusicRare.chromatic]);
      expect(
        rares.single.detail,
        'muda de armadura; 4 notas alteradas diferentes',
      );
      expect(musicOutOfReach(rares), isFalse);
    }, skip: musicVerovioSkip);

    test('a mesma alteração em outra oitava conta uma nota só', () {
      // fá♯4, fá♯5, sol♯4 e dó♯5: quatro notas escritas, três alteradas diferentes
      // (o fá♯ é um), então o cromatismo não é rara.
      final mei = minimalMei(
        measures: _measure(
          1,
          [
            _note('o1', 31, accid: 's'),
            _note('o2', 38, accid: 's'),
            _note('o3', 32, accid: 's'),
            _note('o4', 35, accid: 's'),
          ].join(),
        ),
      );
      expect(_rares(mei), isEmpty);
    }, skip: musicVerovioSkip);

    test('o corte: duas raras (quiáltera e 5/8) tiram a música de alcance', () {
      final mei = minimalMei(
        meter: '<meterSig count="5" unit="8"/>',
        measures: _measure(
          1,
          '<tuplet num="3" numbase="2">'
          '${_note('t1', 28)}${_note('t2', 30)}${_note('t3', 32)}'
          '</tuplet><rest xml:id="r" dur="8"/>',
        ),
      );
      final m = _music(mei);
      final rares = musicRaresOf(m.piece, m.parts, m.key, m.times);
      expect(
        [for (final r in rares) r.rare],
        [MusicRare.tuplet, MusicRare.meter],
      );
      expect(musicOutOfReach(rares), isTrue);
    }, skip: musicVerovioSkip);

    test(
      'o corte com modulação e quiáltera: duas raras, e fora de alcance',
      () {
        final mei = minimalMei(
          measures:
              '<measure n="1"><staff n="1"><layer n="1">'
              '<tuplet num="3" numbase="2">'
              '${_note('t1', 28)}${_note('t2', 30)}${_note('t3', 32)}'
              '</tuplet><rest xml:id="r" dur="2"/>'
              '</layer></staff></measure>'
              '<measure n="2"><staff n="1"><layer n="1">'
              '<keySig sig="2s"/>${_note('k1', 31, accid: 's', dur: '1')}'
              '</layer></staff></measure>',
        );
        final m = _music(mei);
        final rares = musicRaresOf(m.piece, m.parts, m.key, m.times);
        expect(
          [for (final r in rares) r.rare],
          [MusicRare.tuplet, MusicRare.chromatic],
        );
        expect(musicOutOfReach(rares), isTrue);
      },
      skip: musicVerovioSkip,
    );
  });

  group('os itens que a melodia pede', () {
    // Dó maior. Compasso 1: dó4, ré4, fá♯4 (acidente), mi4 de mínima. Compasso 2:
    // sol4 de mínima ligada à seguinte, e a seguinte. Compasso 3: pausa de
    // semínima, dó4 de mínima, dó4 de semínima.
    final mei = minimalMei(
      measures:
          _measure(
            1,
            [
              _note('a1', 28),
              _note('a2', 29, dur: '8'),
              _note('a3', 31, dur: '8', accid: 's'),
              _note('a4', 30, dur: '2'),
            ].join(),
          ) +
          _tiedMeasure() +
          _measure(
            3,
            '<rest xml:id="r1" dur="4"/>${_note('c1', 28, dur: '2')}'
            '${_note('c2', 28)}',
          ),
    );

    test(
      'notas, alteradas, figuras, ligadura e pausa, com compassos e ids',
      () {
        final items = _items(mei);
        expect(items['nota:1:4:0:0']!.label, 'dó4');
        expect(items['nota:1:4:0:0']!.measures, [0, 2]);
        expect(items['nota:1:4:0:0']!.ids, ['a1', 'c1', 'c2']);
        expect(items['nota:1:4:1:0']!.label, 'ré4');
        expect(items['nota:1:4:4:0']!.ids, ['b1']);
        expect(items['nota:1:4:4:0']!.measures, [1]);

        final sharp = items['alterada:1:4:3:1']!;
        expect(sharp.kind, MusicDemandKind.alteredNote);
        expect(sharp.label, 'fá♯4');
        expect(sharp.ids, ['a3']);
        expect(sharp.measures, [0]);
        expect(sharp.general, isTrue);

        final eighths = items['figura:8:0:']!;
        expect(eighths.label, 'colcheia');
        expect(eighths.ids, ['a2', 'a3']);
        expect(items['figura:2:0:']!.label, 'mínima');
        expect(items['figura:2:0:']!.measures, [0, 1, 2]);
        expect(
          items.containsKey('figura:4:0:'),
          isFalse,
          reason: 'a semínima sem ponto é o que todo aluno já sabe',
        );

        expect(items['ligadura']!.ids, ['b1']);
        expect(items['ligadura']!.kind, MusicDemandKind.tie);
        expect(items['pausa']!.ids, ['r1']);
        expect(items['pausa']!.measures, [2]);
      },
      skip: musicVerovioSkip,
    );

    test('a fórmula diferente de 4/4 é item, com os compassos que a têm', () {
      final threeFour = minimalMei(
        meter: '<meterSig count="3" unit="4"/>',
        measures:
            _measure(1, _quarters('a', [28, 30, 32])) +
            _measure(2, _quarters('b', [28, 30, 32])),
      );
      final meter = _items(threeFour)['formula:3/4']!;
      expect(meter.kind, MusicDemandKind.meter);
      expect(meter.label, 'fórmula 3/4');
      expect(meter.measures, [0, 1]);
      expect(meter.ids, isEmpty);
      final fourFour = minimalMei(
        measures: _measure(1, _quarters('a', [28, 30, 32, 33])),
      );
      expect(
        _items(fourFour).keys.where((k) => k.startsWith('formula:')),
        isEmpty,
      );
    }, skip: musicVerovioSkip);

    test('troca de posição: a janela de cinco graus anda o mínimo, e as maiores viram treino', () {
      // Graus: 28 32 33 35 42 28 30 29. A janela começa em 28 (28–32). 33 anda a
      // janela para 29–33 (troca de 1); 35, para 31–35 (de 2); 42, para 38–42 (de
      // 7, com salto de oitava); 28 volta à janela 28–32 (de 10, com salto de 15ª).
      // As maiores são as trocas de 10, 7 e 2; a de 1 não vira treino, mas as de
      // 7 e 10 vêm junto de salto, e a de 2 é das três maiores.
      final mei = minimalMei(
        measures:
            _measure(1, _quarters('a', [28, 32, 33, 35])) +
            _measure(2, _quarters('b', [42, 28, 30, 29])),
      );
      final items = _items(mei);
      final changes = [
        for (final d in items.values)
          if (d.kind == MusicDemandKind.position) d,
      ];
      expect(
        [for (final c in changes) c.key],
        ['troca:2', 'troca:3', 'troca:4', 'troca:5'],
      );
      expect([for (final c in changes) c.distance], [1, 2, 7, 10]);
      expect(items['troca:2']!.train, isFalse);
      expect(items['troca:3']!.train, isTrue);
      expect(items['troca:4']!.train, isTrue);
      expect(items['troca:5']!.train, isTrue);
      expect(items['troca:4']!.ids, ['a3', 'b0']);
      expect(items['troca:4']!.measures, [0, 1]);
      expect(items['troca:2']!.measures, [0]);
      expect(items['troca:2']!.general, isFalse);
      // LP23.6: o texto do item, no plural certo (1 grau é singular).
      expect(items['troca:2']!.label, 'troca de posição, 1 grau');
      expect(items['troca:3']!.label, 'troca de posição, 2 graus');
      expect(items['troca:5']!.label, 'troca de posição, 10 graus');
    }, skip: musicVerovioSkip);

    test(
      'salto de sexta: vira item e treino, e a troca que vem junto também',
      () {
        final mei = minimalMei(
          measures: _measure(
            1,
            _note('s1', 28, dur: '2') + _note('s2', 33, dur: '2'),
          ),
        );
        final items = _items(mei);
        final leap = items['salto:1']!;
        expect(leap.kind, MusicDemandKind.leap);
        expect(leap.label, 'salto de sexta');
        expect(leap.train, isTrue);
        expect(leap.ids, ['s1', 's2']);
        expect(
          items['troca:1']!.train,
          isTrue,
          reason: 'a troca que vem com o salto é treino',
        );
      },
      skip: musicVerovioSkip,
    );

    test('terça e quarta não são salto; a nota alterada não tira a janela', () {
      // dó4, fá♯4, sol4, mi4: o fá♯ cai na janela 28–32 (conta pelo grau), e
      // nenhum salto chega a uma sexta, então não há item de salto nem de troca.
      final mei = minimalMei(
        measures: _measure(
          1,
          _note('x1', 28) +
              _note('x2', 31, accid: 's') +
              _note('x3', 32) +
              _note('x4', 30),
        ),
      );
      final items = _items(mei);
      expect(items.keys.where((k) => k.startsWith('salto:')), isEmpty);
      expect(items.keys.where((k) => k.startsWith('troca:')), isEmpty);
      expect(items.containsKey('alterada:1:4:3:1'), isTrue);
    }, skip: musicVerovioSkip);
  });

  group('o resumo guarda as raras e os itens, sem os ids', () {
    test('as raras e os itens vão e voltam pelo JSON, e o corte sai do resumo', () {
      const summary = MusicSummary(
        hash: 'h',
        name: 'x.musicxml',
        version: kMusicMeterVersion,
        transpose: '0',
        tonicPc: 0,
        minor: false,
        meters: ['5/8'],
        measures: 1,
        rejections: [],
        sectionLevels: [],
        servedLevels: [],
        lacks: {},
        lines: [],
        rares: [
          MusicRareFound(MusicRare.tuplet, 'quiáltera (compasso 1)'),
          MusicRareFound(MusicRare.meter, 'compasso 5/8'),
        ],
        demands: [
          MusicDemand(
            kind: MusicDemandKind.position,
            key: 'troca:2',
            label: 'troca de posição, 3 graus',
            measures: [0],
            train: true,
            distance: 3,
          ),
          MusicDemand(
            kind: MusicDemandKind.note,
            key: 'nota:1:4:0:0',
            label: 'dó4',
            measures: [0, 1],
          ),
        ],
      );
      final back = MusicSummary.fromJson(summary.toJson());
      String rareText(MusicRareFound r) => '${r.rare.name}|${r.detail}';
      String demandText(MusicDemand d) =>
          '${d.kind.name}|${d.key}|${d.label}|${d.measures}|${d.train}|${d.distance}';
      expect(back.rares.map(rareText), summary.rares.map(rareText));
      expect(back.demands.map(demandText), summary.demands.map(demandText));
      expect(back.outOfReach, isTrue);
      expect(back.demands.every((d) => d.ids.isEmpty), isTrue);
    });

    test('a medida de um fixture guarda os itens da melodia', () {
      final verovio = musicVerovioOfFixture('recusa');
      final summary = musicSummaryOf(
        name: 'recusa.musicxml',
        hash: 'h',
        original: verovio,
        transposed: verovio,
      );
      expect(summary.demands, isNotEmpty);
      expect(summary.demands.every((d) => d.ids.isEmpty), isTrue);
      expect(summary.outOfReach, isFalse);
    }, skip: musicVerovioSkip);
  });
}
