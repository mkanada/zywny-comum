// A rodada gravada (TC13, formato zywny-execucao-2): ida e volta pelo JSON e pelo gzip, a
// partitura guardada à parte, os vereditos, a chave com o número e a leitura que recusa o
// que não bate. Dart puro.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/rotina/rotina_execucao.dart';
import 'package:zywny_comum/leitura/rotina/rotina_formato.dart';
import 'package:zywny_comum/leitura/rotina/rotina_rodada.dart';

final _hora = DateTime(2026, 12, 1, 9, 30, 15);

RodadaGravada _rodadaMinima({List<VereditoGravado> vereditos = const []}) =>
    RodadaGravada(
      dia: DateTime(2026, 12, 1),
      itemId: 'i1',
      hora: _hora,
      exercicio: 'Ode',
      contou: true,
      limpa: true,
      parcial: false,
      interrompida: false,
      truncada: false,
      duracaoMs: 1000,
      velocidade: 1,
      acertos: 2,
      total: 2,
      vereditos: vereditos,
    );

/// Uma rodada com tudo o que o formato leva: teclas, vereditos de todos os tipos, faltou
/// com altura 0 e sem id, voltas com e sem andamento, rótulos, eco e partitura.
RodadaGravada _rodadaCheia({int numero = 3}) => RodadaGravada(
  dia: DateTime(2026, 12, 1),
  itemId: 'i1',
  numero: numero,
  hora: _hora,
  treino: 'Ode',
  exercicio: 'Ode à alegria',
  contou: true,
  limpa: false,
  parcial: false,
  interrompida: true,
  truncada: false,
  duracaoMs: 61230,
  andamento: 72,
  velocidade: 1,
  acertos: 40,
  total: 42,
  erros: 2,
  notas: const [
    NotaTocada(altura: 60, ataqueMs: 0, duracaoMs: 480, forca: 80),
    NotaTocada(altura: 62, ataqueMs: 503, duracaoMs: 300, forca: 76),
  ],
  vereditos: const [
    VereditoGravado(
      tipo: TipoDeVeredito.certa,
      altura: 60,
      deltaMs: -12,
      ms: 1000,
      compasso: 0,
      tentativa: 0,
      id: 'n1',
      alvos: ['n1'],
    ),
    VereditoGravado(
      tipo: TipoDeVeredito.errada,
      altura: 61,
      deltaMs: 0,
      ms: 1500,
      compasso: 1,
      tentativa: 0,
      alvos: ['n2'],
    ),
    VereditoGravado(
      tipo: TipoDeVeredito.faltou,
      altura: 0,
      deltaMs: 0,
      ms: 2000,
      compasso: 1,
      tentativa: 1,
      id: 'n3',
    ),
    VereditoGravado(
      tipo: TipoDeVeredito.adiantada,
      altura: 64,
      deltaMs: -80,
      ms: 2500,
      compasso: 2,
      tentativa: 0,
      id: 'n4',
    ),
    VereditoGravado(
      tipo: TipoDeVeredito.atrasada,
      altura: 65,
      deltaMs: 120,
      ms: 3000,
      compasso: 2,
      tentativa: 0,
      id: 'n5',
    ),
  ],
  voltas: const [
    VoltaGravada(
      compasso: 2,
      primeiro: 2,
      ultimo: 3,
      tentativa: 1,
      degrau: 0,
      degraus: 2,
      andamento: 72,
    ),
    VoltaGravada(
      compasso: 2,
      primeiro: 2,
      ultimo: 3,
      tentativa: 2,
      degrau: 1,
      degraus: 2,
    ),
  ],
  rotulos: {0: '1', 4: '3'},
  notasDoApp: ['n2', 'n6'],
  eco: [
    TrechoDoEco(ouca: [0], toque: [1]),
  ],
  partitura: PartituraDaRodada(
    nome: '001.musicxml',
    transpose: '-2',
    xmlIdSeed: 1,
  ),
);

/// O JSON como o Firestore o guarda: passou por texto (o `int` e o `double` se decidem ali).
Map<String, Object?> _noDisco(RodadaGravada rodada) =>
    jsonDecode(jsonEncode(rodada.toJson())) as Map<String, Object?>;

void main() {
  group('RodadaGravada', () {
    test('ida e volta pelo JSON, passando pelo texto, saem iguais', () {
      final rodada = _rodadaCheia();
      expect(rodada.toJson()['formato'], kFormatoDaRodada);
      expect(RodadaGravada.fromJson(_noDisco(rodada)), rodada);
    });

    test('compacta em gzip e volta igual', () {
      final rodada = _rodadaCheia();
      final bytes = rodada.compactar();
      // gzip começa com 1f 8b.
      expect(bytes.sublist(0, 2), [0x1f, 0x8b]);
      expect(RodadaGravada.descompactar(bytes), rodada);
    });

    test('o veredito sai como lista, com o código curto e o id ou nada', () {
      final json = _rodadaCheia().toJson();
      expect(json['vereditos'], [
        [
          'c',
          60,
          -12,
          1000,
          0,
          0,
          'n1',
          ['n1'],
        ],
        [
          'e',
          61,
          0,
          1500,
          1,
          0,
          null,
          ['n2'],
        ],
        ['f', 0, 0, 2000, 1, 1, 'n3', []],
        ['a', 64, -80, 2500, 2, 0, 'n4', []],
        ['t', 65, 120, 3000, 2, 0, 'n5', []],
      ]);
    });

    test('a volta sai com o andamento (nulo quando é só notas)', () {
      final json = _rodadaCheia().toJson();
      expect(json['voltas'], [
        [2, 2, 3, 1, 0, 2, 72.0],
        [2, 2, 3, 2, 1, 2, null],
      ]);
    });

    test(
      'a partitura não sai com os bytes: só o nome, a transposição e a semente',
      () {
        final json = _rodadaCheia().toJson();
        expect(json['partitura'], {
          'nome': '001.musicxml',
          'transpose': '-2',
          'xmlIdSeed': 1,
        });
      },
    );

    test('sem partitura, o campo sai nulo e volta nulo', () {
      final rodada = _rodadaMinima();
      expect(rodada.toJson()['partitura'], isNull);
      expect(RodadaGravada.fromJson(_noDisco(rodada)), rodada);
    });

    test('a chave é o dia, o item e o número', () {
      expect(_rodadaCheia().chave, '2026-12-01_i1_3');
      expect(
        chaveDaRodada(DateTime(2026, 12, 1, 23), 'i1', 4),
        '2026-12-01_i1_4',
      );
    });

    test('comNumero troca só o número', () {
      expect(_rodadaCheia().comNumero(7), _rodadaCheia(numero: 7));
      expect(_rodadaCheia().comNumero(7).chave, '2026-12-01_i1_7');
    });

    test('notasErradas conta só errada e faltou da passada (tentativa 0)', () {
      final rodada = _rodadaMinima(
        vereditos: const [
          VereditoGravado(
            tipo: TipoDeVeredito.errada,
            altura: 61,
            deltaMs: 0,
            ms: 1,
            compasso: 0,
            tentativa: 0,
          ),
          VereditoGravado(
            tipo: TipoDeVeredito.faltou,
            altura: 0,
            deltaMs: 0,
            ms: 2,
            compasso: 0,
            tentativa: 0,
          ),
          VereditoGravado(
            tipo: TipoDeVeredito.errada,
            altura: 61,
            deltaMs: 0,
            ms: 3,
            compasso: 0,
            tentativa: 1,
          ),
          VereditoGravado(
            tipo: TipoDeVeredito.certa,
            altura: 60,
            deltaMs: 0,
            ms: 4,
            compasso: 0,
            tentativa: 0,
          ),
          VereditoGravado(
            tipo: TipoDeVeredito.faltou,
            altura: 0,
            deltaMs: 0,
            ms: 5,
            compasso: 0,
            tentativa: 2,
          ),
        ],
      );
      expect(rodada.notasErradas, 2);
    });

    test('um formato que não é o 2 não se lê', () {
      final json = _noDisco(_rodadaCheia())..['formato'] = 'zywny-execucao-1';
      expect(
        () => RodadaGravada.fromJson(json),
        throwsA(isA<FormatoDaRotinaException>()),
      );
    });

    test('um arquivo que não é gzip não se descompacta', () {
      expect(
        () => RodadaGravada.descompactar(Uint8List.fromList([1, 2, 3])),
        throwsA(isA<FormatoDaRotinaException>()),
      );
    });

    test('nota fora de 21 a 108 não se lê', () {
      final json = _noDisco(_rodadaCheia())
        ..['notas'] = [
          [10, 0, 100, 80],
        ];
      expect(
        () => RodadaGravada.fromJson(json),
        throwsA(isA<FormatoDaRotinaException>()),
      );
    });

    test('tipo de veredito que não existe não se lê', () {
      final json = _noDisco(_rodadaCheia())
        ..['vereditos'] = [
          ['x', 60, 0, 0, 0, 0, null, []],
        ];
      expect(
        () => RodadaGravada.fromJson(json),
        throwsA(isA<FormatoDaRotinaException>()),
      );
    });

    test('rodada sem hora não se lê', () {
      final json = _noDisco(_rodadaCheia())..remove('hora');
      expect(
        () => RodadaGravada.fromJson(json),
        throwsA(isA<FormatoDaRotinaException>()),
      );
    });

    test('rótulo com chave que não é número não se lê', () {
      final json = _noDisco(_rodadaCheia())..['rotulos'] = {'x': '1'};
      expect(
        () => RodadaGravada.fromJson(json),
        throwsA(isA<FormatoDaRotinaException>()),
      );
    });
  });

  group('partitura da rodada', () {
    test('compacta e descompacta os bytes sem olhar o conteúdo', () {
      final bruto = Uint8List.fromList(utf8.encode('<score-partwise/>'));
      final compactada = compactarPartitura(bruto);
      expect(compactada.sublist(0, 2), [0x1f, 0x8b]);
      expect(descompactarPartitura(compactada), bruto);
    });

    test('bytes que não são gzip não se descompactam', () {
      expect(
        () => descompactarPartitura(Uint8List.fromList([1, 2, 3])),
        throwsA(isA<FormatoDaRotinaException>()),
      );
    });
  });

  group('formatoDoDocumento', () {
    test('o campo formato 2 é o formato 2', () {
      expect(formatoDoDocumento({'formato': 2}), 2);
    });

    test('sem o campo formato é o documento antigo, o formato 1', () {
      expect(formatoDoDocumento({'dia': '2026-12-01', 'item': 'i1'}), 1);
    });

    test('outro valor não é de nenhum formato conhecido', () {
      expect(formatoDoDocumento({'formato': 3}), isNull);
    });
  });
}
