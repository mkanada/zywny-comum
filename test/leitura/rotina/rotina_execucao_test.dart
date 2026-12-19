// A execução da rodada (TC08): as teclas viram notas no tempo da rodada, a compactação e o
// formato que o professor lê. Dart puro.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/rotina/rotina_formato.dart';
import 'package:zywny_comum/leitura/rotina/rotina_execucao.dart';

final _dia = DateTime(2026, 11, 25, 15, 30);

NotaBruta _on(int altura, double em, {int forca = 80}) =>
    NotaBruta(altura: altura, forca: forca, ligada: true, em: em);

NotaBruta _off(int altura, double em) =>
    NotaBruta(altura: altura, forca: 0, ligada: false, em: em);

void main() {
  group('execucaoDeNotas', () {
    test(
      'casa cada solta com a aperta da mesma altura, no tempo da rodada',
      () {
        final execucao = execucaoDeNotas(
          notas: [_on(60, 10.5), _off(60, 10.9), _on(64, 11.0), _off(64, 11.3)],
          janela: (inicio: 10, fim: 12),
          dia: _dia,
          itemId: 'i1',
        )!;
        expect(execucao.dia, DateTime(2026, 11, 25));
        expect(execucao.itemId, 'i1');
        expect(execucao.duracaoMs, 2000);
        expect(execucao.truncada, isFalse);
        expect(execucao.notas, const [
          NotaTocada(altura: 60, ataqueMs: 500, duracaoMs: 400, forca: 80),
          NotaTocada(altura: 64, ataqueMs: 1000, duracaoMs: 300, forca: 80),
        ]);
      },
    );

    test('a tecla que não foi solta dura até o fim da rodada', () {
      final execucao = execucaoDeNotas(
        notas: [_on(60, 10.25)],
        janela: (inicio: 10, fim: 11),
        dia: _dia,
        itemId: 'i1',
      )!;
      expect(execucao.notas.single.duracaoMs, 750);
    });

    test('teclas de antes da rodada e depois dela ficam de fora', () {
      final execucao = execucaoDeNotas(
        notas: [_on(59, 9.0), _on(60, 10.5), _off(60, 10.9), _on(62, 12.5)],
        janela: (inicio: 10, fim: 12),
        dia: _dia,
        itemId: 'i1',
      )!;
      expect(execucao.notas.map((n) => n.altura), [60]);
    });

    test('uma solta sem aperta na rodada é ignorada', () {
      final execucao = execucaoDeNotas(
        notas: [_off(60, 10.1), _on(62, 10.2), _off(62, 10.4)],
        janela: (inicio: 10, fim: 11),
        dia: _dia,
        itemId: 'i1',
      )!;
      expect(execucao.notas.map((n) => n.altura), [62]);
    });

    test('a mesma altura apertada duas vezes casa as sortas na ordem', () {
      final execucao = execucaoDeNotas(
        notas: [_on(60, 10.0), _on(60, 10.5), _off(60, 10.2), _off(60, 10.9)],
        janela: (inicio: 10, fim: 11),
        dia: _dia,
        itemId: 'i1',
      )!;
      expect(execucao.notas, const [
        NotaTocada(altura: 60, ataqueMs: 0, duracaoMs: 200, forca: 80),
        NotaTocada(altura: 60, ataqueMs: 500, duracaoMs: 400, forca: 80),
      ]);
    });

    test('uma rodada sem nota não dá execução', () {
      expect(
        execucaoDeNotas(
          notas: [_off(60, 10.5)],
          janela: (inicio: 10, fim: 11),
          dia: _dia,
          itemId: 'i1',
        ),
        isNull,
      );
    });

    test(
      'passa do limite: guarda as primeiras notas e marca como truncada',
      () {
        final notas = [
          for (var i = 0; i < kLimiteDeNotasDaExecucao + 5; i++)
            _on(60 + i % 12, 10.0 + i / 1000),
        ];
        final execucao = execucaoDeNotas(
          notas: notas,
          janela: (inicio: 10, fim: 20),
          dia: _dia,
          itemId: 'i1',
        )!;
        expect(execucao.notas.length, kLimiteDeNotasDaExecucao);
        expect(execucao.truncada, isTrue);
      },
    );
  });

  group('ExecucaoDaRodada', () {
    final execucao = ExecucaoDaRodada(
      dia: DateTime(2026, 11, 25),
      itemId: 'i1',
      duracaoMs: 61230,
      notas: const [
        NotaTocada(altura: 60, ataqueMs: 0, duracaoMs: 480, forca: 80),
        NotaTocada(altura: 64, ataqueMs: 503, duracaoMs: 300, forca: 76),
      ],
    );

    test('a chave é o dia e o item', () {
      expect(execucao.chave, '2026-11-25_i1');
      expect(chaveDaExecucao(DateTime(2026, 11, 25, 9), 'i1'), '2026-11-25_i1');
    });

    test('o JSON sai com o formato e as notas como listas de inteiros', () {
      final json = execucao.toJson();
      expect(json['formato'], kFormatoDaExecucao);
      expect(json['tocadas'], [
        [60, 0, 480, 80],
        [64, 503, 300, 76],
      ]);
      expect(ExecucaoDaRodada.fromJson(json), execucao);
    });

    test('compacta em gzip e volta igual', () {
      final bytes = execucao.compactar();
      // gzip começa com 1f 8b.
      expect(bytes.sublist(0, 2), [0x1f, 0x8b]);
      expect(ExecucaoDaRodada.descompactar(bytes), execucao);
    });

    test('uma execução de mil notas cabe com folga no limite do documento', () {
      final grande = ExecucaoDaRodada(
        dia: DateTime(2026, 11, 25),
        itemId: 'i1',
        duracaoMs: 600000,
        notas: [
          for (var i = 0; i < 1000; i++)
            NotaTocada(
              altura: 60 + i % 24,
              ataqueMs: i * 300,
              duracaoMs: 280,
              forca: 80,
            ),
        ],
      );
      expect(grande.compactar().length, lessThan(20000));
    });

    test(
      'um formato de outra versão ou uma altura fora da faixa são recusados',
      () {
        final json = execucao.toJson()..['formato'] = 'zywny-execucao-9';
        expect(
          () => ExecucaoDaRodada.fromJson(json),
          throwsA(isA<FormatoDaRotinaException>()),
        );
        final alta = execucao.toJson()
          ..['tocadas'] = [
            [200, 0, 10, 80],
          ];
        expect(
          () => ExecucaoDaRodada.fromJson(alta),
          throwsA(isA<FormatoDaRotinaException>()),
        );
      },
    );

    test('bytes que não são gzip não se leem', () {
      expect(
        () =>
            ExecucaoDaRodada.descompactar(Uint8List.fromList(utf8.encode('x'))),
        throwsA(isA<FormatoDaRotinaException>()),
      );
    });
  });
}
