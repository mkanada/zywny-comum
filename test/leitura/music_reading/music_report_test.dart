// LM13: a linha do CSV e o resumo do medidor (`musicCsvRow`, `MusicMeterSummary`)
// sobre as partituras de teste (a original e a transposta, lidas pelo Verovio).
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_reading/music_filter1.dart';
import 'package:zywny_comum/leitura/music_reading/music_key.dart';
import 'package:zywny_comum/leitura/music_reading/music_meter.dart';
import 'package:zywny_comum/leitura/music_reading/music_parts.dart';
import 'package:zywny_comum/leitura/music_reading/music_report.dart';

import 'music_support.dart';

/// O relatório de uma música: [original] é o arquivo sem transpor; [transposed]
/// (se há) é a transposta que o medidor mede, como o `medir` faz.
MusicReport _report(String file, String original, {String? transposed}) {
  final originalPiece = musicOfFixture(original).piece;
  final originalParts = musicParts(originalPiece);
  final transposition = musicTranspositionOf(
    musicKeyOf(originalPiece, originalParts),
    originalParts,
  );
  final name = transposed ?? original;
  final read = musicOfFixture(name);
  final piece = read.piece;
  final times = read.times;
  return MusicReport(
    file: file,
    original: originalPiece,
    transposition: transposition,
    piece: piece,
    times: times,
    measurement: musicMeasure(piece, times),
  );
}

/// O valor de uma coluna da linha, pelo nome do cabeçalho.
String _cell(List<String> row, String column) =>
    row[kMusicCsvHeader.indexOf(column)];

/// Separa uma linha do CSV como um leitor de verdade: a vírgula dentro de aspas
/// não separa, e as aspas dobradas viram uma.
List<String> _splitCsvLine(String line) {
  final fields = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quoted) {
      if (c != '"') {
        field.write(c);
      } else if (i + 1 < line.length && line[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      fields.add(field.toString());
      field.clear();
    } else {
      field.write(c);
    }
  }
  fields.add(field.toString());
  return fields;
}

void main() {
  late MusicReport ode;
  late MusicReport menor;
  late MusicReport recusa;
  late MusicReport corte;
  setUpAll(() {
    if (musicVerovioSkip != null) return;
    ode = _report('ode.musicxml', 'ode', transposed: 'ode.t-2');
    menor = _report('menor.musicxml', 'menor', transposed: 'menor.t5');
    recusa = _report('recusa.musicxml', 'recusa');
    corte = _report('corte.musicxml', 'corte');
  });

  test('o cabeçalho tem as 33 colunas (LP23.1 acrescenta raras e itens)', () {
    expect(kMusicCsvHeader.length, 33);
    expect(kMusicCsvHeader.first, 'arquivo');
    expect(kMusicCsvHeader.sublist(20, 25), ['M1', 'M2', 'M3', 'M4', 'M5']);
    expect(kMusicCsvHeader.sublist(25, 30), [
      'faltas_M1',
      'faltas_M2',
      'faltas_M3',
      'faltas_M4',
      'faltas_M5',
    ]);
    expect(kMusicCsvHeader[30], 'nao_tocados');
    expect(kMusicCsvHeader.sublist(31), ['raras', 'itens_melodia']);
    expect(kMusicCsvHeader, isNot(contains('discorda')));
  });

  test(
    'a linha do ode: ré maior, -2 semitons, filtro 1 passa, M1, dó4–sol4',
    () {
      final row = musicCsvRow(ode);
      expect(row.length, kMusicCsvHeader.length);
      expect(_cell(row, 'arquivo'), 'ode.musicxml');
      expect(_cell(row, 'tom'), 'ré maior');
      expect(_cell(row, 'semitons'), '-2');
      expect(_cell(row, 'filtro1'), 'sim');
      expect(_cell(row, 'recusas'), '');
      expect(_cell(row, 'nivel'), 'M1');
      expect(_cell(row, 'mao_d'), 'dó4–sol4');
    },
    skip: musicVerovioSkip,
  );

  test('a linha do menor: mi menor (original), +5 semitons, o nível M1', () {
    final row = musicCsvRow(menor);
    expect(_cell(row, 'tom'), 'mi menor');
    expect(_cell(row, 'semitons'), '5');
    expect(_cell(row, 'nivel'), 'M1');
  }, skip: musicVerovioSkip);

  test('a linha do recusa: passa no filtro 1, com o trinado (decisão B)', () {
    final row = musicCsvRow(recusa);
    expect(row.length, kMusicCsvHeader.length);
    expect(_cell(row, 'filtro1'), 'sim');
    expect(_cell(row, 'recusas'), '');
  }, skip: musicVerovioSkip);

  test('a linha do corte: duas raras, e passa no filtro 1', () {
    final row = musicCsvRow(corte);
    expect(row.length, kMusicCsvHeader.length);
    expect(_cell(row, 'filtro1'), 'sim');
    expect(_cell(row, 'recusas'), '');
    expect(_cell(row, 'raras'), contains(' / '));
    expect(_cell(row, 'trechos'), isNot('0'));
  }, skip: musicVerovioSkip);

  test('recusas: cada regra uma vez por música, com os detalhes distintos', () {
    final base = recusa;
    final report = MusicReport(
      file: 'recusa.musicxml',
      original: base.original,
      transposition: base.transposition,
      piece: base.piece,
      times: base.times,
      measurement: MusicMeasurement(
        key: base.measurement.key,
        filter1: const [
          MusicRejection(MusicRule.voices, 'sem baixo'),
          MusicRejection(MusicRule.voices, 'sem melodia'),
          MusicRejection(MusicRule.voices, 'sem baixo'),
        ],
        sections: const [],
      ),
    );
    final row = musicCsvRow(report);
    expect(_cell(row, 'recusas'), 'voices: sem baixo; sem melodia');
  }, skip: musicVerovioSkip);

  test('a linha, lida como CSV de verdade, tem as colunas do cabeçalho', () {
    final rows = [
      musicCsvRow(ode),
      musicCsvRow(recusa),
      musicCsvRow(
        MusicReport(
          file: 'dupla.musicxml',
          original: recusa.original,
          transposition: recusa.transposition,
          piece: recusa.piece,
          times: recusa.times,
          measurement: MusicMeasurement(
            key: recusa.measurement.key,
            filter1: const [
              MusicRejection(MusicRule.voices, 'quiáltera (compasso 1)'),
              MusicRejection(MusicRule.voices, 'quiáltera (compasso 1)'),
            ],
            sections: const [],
          ),
        ),
      ),
    ];
    for (final row in rows) {
      final line = musicCsvLine(row);
      expect(_splitCsvLine(line), row);
      expect(_splitCsvLine(line).length, kMusicCsvHeader.length);
    }
  }, skip: musicVerovioSkip);

  test('um campo com vírgula ou aspas sai entre aspas, as aspas dobram', () {
    expect(musicCsvLine(['a', 'b']), 'a,b');
    expect(musicCsvLine(['a, b', 'c']), '"a, b",c');
    expect(musicCsvLine(['diz "oi"', 'x']), '"diz ""oi""",x');
  });

  test('o resumo de ode, menor e corte: os três passam', () {
    final summary = MusicMeterSummary()
      ..add(ode.measurement)
      ..add(menor.measurement)
      ..add(corte.measurement);
    final text = summary.render();
    expect(text, contains('Medidas: 3 (erros: 0)'));
    expect(text, contains('Filtro 1: 3 passam, 0 recusam'));
    expect(text, isNot(contains('discorda')));
  }, skip: musicVerovioSkip);

  test('o resumo lista os erros', () {
    final summary = MusicMeterSummary()
      ..add(ode.measurement)
      ..addError('x.musicxml', 'Verovio recusou o MusicXML');
    final text = summary.render();
    expect(text, contains('Medidas: 1 (erros: 1)'));
    expect(text, contains('  x.musicxml: Verovio recusou o MusicXML'));
  }, skip: musicVerovioSkip);
}
