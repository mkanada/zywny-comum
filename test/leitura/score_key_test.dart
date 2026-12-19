// EX05 — a armadura e a extensão (MIDI) de uma partitura escrita: o ABC se lê do
// texto (`readAbcWrittenKey`); o MusicXML, pelo Verovio (`writtenKeyOfDocument`).
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/score_measures.dart';
import 'package:zywny_comum/leitura/course/score/score_key.dart';

import 'support/render_helper.dart';

WrittenKey? _abc(String text) => readAbcWrittenKey(text);

void main() {
  group('ABC', () {
    test('o K: dá a armadura, e as notas dão a extensão', () {
      final key = _abc('X:1\nL:1/4\nK:G\nGAB|c2 d2|');
      expect(key!.fifths, 1);
      expect(key.lowest, 67); // G4
      expect(key.highest, 74); // d5
    });

    test('corpo sem X: o cabeçalho do abcSource põe K:C', () {
      final key = _abc('X:1\nT:lesson\nL:1/4\nK:C clef=treble\nCDEF|GFED|C4|]');
      expect(key!.fifths, 0);
      expect(key.lowest, 60); // C4
      expect(key.highest, 67); // G4
    });

    test('sem nenhum K:, a armadura é a de dó', () {
      expect(_abc('CDEF|')!.fifths, 0);
    });

    test('tonalidades menores e bemóis', () {
      expect(_abc('X:1\nK:Am\nA|')!.fifths, 0);
      expect(_abc('X:1\nK:Bb\nB|')!.fifths, -2);
      expect(_abc('X:1\nK:F# minor\nA|')!.fifths, 3);
      expect(_abc('X:1\nK:Eb major clef=bass\nE|')!.fifths, -3);
    });

    test('a armadura põe o acidente nas notas sem acidente', () {
      // Em ré maior, o dó e o fá são sustenidos: `c` soa dó♯5 (73).
      final key = _abc('X:1\nK:D\nc|');
      expect(key!.lowest, 73);
      expect(key.highest, 73);
    });

    test('o acidente escrito vale até o fim do compasso, e some na barra', () {
      final same = _abc('X:1\nK:C\n^CC|');
      expect(same!.lowest, 61); // dó♯4 nos dois
      expect(same.highest, 61);

      final next = _abc('X:1\nK:C\n^C|C|');
      expect(next!.lowest, 60); // a barra desfaz: o segundo é dó4
      expect(next.highest, 61);
    });

    test("vírgula e apóstrofo mudam a oitava", () {
      final key = _abc("X:1\nK:C\nC,c'|");
      expect(key!.lowest, 48); // dó3
      expect(key.highest, 84); // dó6
    });

    test('cifras, decorações e comentários não contam como notas', () {
      final key = _abc('X:1\nK:C\n"Am"!trill!C % G A B\n|');
      expect(key!.lowest, 60);
      expect(key.highest, 60);
    });

    test('um K: que não é tom (modo) não se lê', () {
      expect(_abc('X:1\nK:Ador\nA|'), isNull);
    });

    test('sem notas, a extensão cai no dó central', () {
      final key = _abc('X:1\nK:C\n|');
      expect(key!.lowest, 60);
      expect(key.highest, 60);
    });
  });

  group('MusicXML, pelo Verovio', () {
    const sol = '''
<score-partwise version="3.1">
  <part-list><score-part id="P1"><part-name/></score-part></part-list>
  <part id="P1"><measure number="1">
    <attributes><divisions>1</divisions><key><fifths>1</fifths></key>
      <time><beats>4</beats><beat-type>4</beat-type></time>
      <clef><sign>G</sign><line>2</line></clef></attributes>
    <note><pitch><step>G</step><octave>4</octave></pitch><duration>1</duration><type>quarter</type></note>
    <note><pitch><step>B</step><alter>-1</alter><octave>3</octave></pitch><duration>1</duration><type>quarter</type></note>
    <note><pitch><step>D</step><octave>5</octave></pitch><duration>1</duration><type>quarter</type></note>
    <note><rest/><duration>1</duration><type>quarter</type></note>
  </measure></part>
</score-partwise>''';

    Future<WrittenKey> read(String xml) async => writtenKeyOfDocument(
      await renderBytes(Uint8List.fromList(utf8.encode(xml)), 'a.musicxml'),
    );

    test(
      'a armadura vem do contexto de notação, e a extensão das notas',
      () async {
        final key = await read(sol);
        expect(key.fifths, 1);
        expect(key.lowest, 58); // si♭3 (B3 com alter -1)
        expect(key.highest, 74); // ré5
      },
      skip: verovioAvailable ? false : 'libverovio.so ausente',
    );

    test('sem <key> o Verovio lê dó maior (armadura 0)', () async {
      final key = await read(
        sol.replaceAll('<key><fifths>1</fifths></key>', ''),
      );
      expect(key.fifths, 0);
      expect(key.lowest, 58);
    }, skip: verovioAvailable ? false : 'libverovio.so ausente');
  });
}
