// A execução de uma rodada para o professor ouvir (TC08, docs/plano/TC00): as notas que o
// aluno tocou no teclado durante a rodada, com o instante do ataque e a duração, em
// milissegundos, contados do começo da rodada. Não é áudio: é o que foi tocado, e o
// professor ouve com o motor de som do app dele. Guarda-se a última rodada que contou de
// cada item. O arquivo é JSON com números inteiros, compactado em gzip (o pacote
// `archive`, Dart puro, que também roda na Web). Dart puro: não traz Flutter.
//
// O JSON (sem compactar), por exemplo:
//   {"formato": "zywny-execucao-1", "dia": "2026-12-01", "item": "i1",
//    "duracaoMs": 61230, "notas": 2, "truncada": false,
//    "tocadas": [[60, 0, 480, 80], [64, 503, 300, 76]]}
// Cada nota é [altura MIDI, ataque em ms, duração em ms, força].

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:equatable/equatable.dart';

import 'rotina_formato.dart';

/// O identificador do formato (o campo `formato`).
const kFormatoDaExecucao = 'zywny-execucao-1';

/// Quantas notas uma execução leva, no máximo. Uma rodada de dez minutos muito densa
/// chega perto disso; o que passa do limite não se guarda, e a execução sai marcada
/// como `truncada`. Com este teto, o JSON não passa de uns 90 KB (as regras aceitam
/// até 200 KB compactados).
const kLimiteDeNotasDaExecucao = 4000;

/// Uma tecla como chega do motor MIDI (o `PlayedNote` do aluno, sem o que a execução
/// não usa): a altura, a força, se foi apertada (`ligada`) ou solta, e o instante em
/// segundos do relógio do motor de som.
final class NotaBruta {
  const NotaBruta({
    required this.altura,
    required this.forca,
    required this.ligada,
    required this.em,
  });

  final int altura;
  final int forca;
  final bool ligada;
  final double em;
}

/// Uma nota da execução: a altura MIDI, o ataque e a duração em milissegundos, a partir
/// do começo da rodada, e a força (0 a 127).
final class NotaTocada extends Equatable {
  const NotaTocada({
    required this.altura,
    required this.ataqueMs,
    required this.duracaoMs,
    required this.forca,
  });

  final int altura;
  final int ataqueMs;
  final int duracaoMs;
  final int forca;

  @override
  List<Object?> get props => [altura, ataqueMs, duracaoMs, forca];
}

/// A execução de uma rodada de um item da rotina: o dia e o item (a chave do documento
/// no Firestore), a duração da rodada e as notas tocadas, na ordem do ataque.
final class ExecucaoDaRodada extends Equatable {
  const ExecucaoDaRodada({
    required this.dia,
    required this.itemId,
    required this.duracaoMs,
    required this.notas,
    this.truncada = false,
  });

  /// Lê a execução do JSON (sem compactar). Lança [FormatoDaRotinaException] se o
  /// formato, a altura, a força ou os instantes não batem.
  factory ExecucaoDaRodada.fromJson(Map<String, Object?> json) {
    const onde = 'execução';
    if (json['formato'] != kFormatoDaExecucao) {
      throw FormatoDaRotinaException(
        'A execução não é do formato "$kFormatoDaExecucao".',
      );
    }
    final truncada = json['truncada'] ?? false;
    if (truncada is! bool) {
      throw const FormatoDaRotinaException(
        'execução: `truncada` não é sim ou não.',
      );
    }
    final tocadas = listaDoJson(json['tocadas'] ?? const [], onde: onde);
    return ExecucaoDaRodada(
      dia: dataDoDiaDoJson(json['dia'], onde: onde),
      itemId: textoDoJson(json, 'item', onde: onde),
      duracaoMs: inteiroDoJson(json, 'duracaoMs', onde: onde),
      notas: [for (final nota in tocadas) _notaDoJson(nota)],
      truncada: truncada,
    );
  }

  /// Lê a execução compactada (o que [compactar] devolve).
  factory ExecucaoDaRodada.descompactar(Uint8List bytes) {
    final List<int> texto;
    try {
      texto = GZipDecoder().decodeBytes(bytes);
    } on Object {
      throw const FormatoDaRotinaException('A execução não está compactada.');
    }
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(texto));
    } on FormatException {
      throw const FormatoDaRotinaException('A execução não é JSON.');
    }
    return ExecucaoDaRodada.fromJson(mapaDoJson(json, onde: 'execução'));
  }

  /// O dia da rotina (só a data).
  final DateTime dia;

  /// O id do item na rotina.
  final String itemId;

  /// A duração da rodada, do começo ao fim, em milissegundos.
  final int duracaoMs;

  /// As notas tocadas, na ordem do ataque.
  final List<NotaTocada> notas;

  /// `true` se a rodada tocou mais notas do que [kLimiteDeNotasDaExecucao].
  final bool truncada;

  /// A chave do documento da execução: o dia e o item (`{dia}_{item}`). O mesmo item no
  /// mesmo dia guarda só a última rodada que contou.
  String get chave => chaveDaExecucao(dia, itemId);

  Map<String, Object?> toJson() => {
    'formato': kFormatoDaExecucao,
    'dia': dataDoDiaParaJson(dia),
    'item': itemId,
    'duracaoMs': duracaoMs,
    'notas': notas.length,
    'truncada': truncada,
    'tocadas': [
      for (final nota in notas)
        [nota.altura, nota.ataqueMs, nota.duracaoMs, nota.forca],
    ],
  };

  /// A execução como vai ao Firestore: o JSON em gzip.
  Uint8List compactar() {
    final bruto = utf8.encode(jsonEncode(toJson()));
    final compactado = GZipEncoder().encode(bruto);
    return Uint8List.fromList(compactado);
  }

  @override
  List<Object?> get props => [dia, itemId, duracaoMs, notas, truncada];
}

/// A chave da execução de [itemId] no dia [dia] (o id do documento no Firestore).
String chaveDaExecucao(DateTime dia, String itemId) =>
    '${dataDoDiaParaJson(dia)}_$itemId';

/// A execução de uma rodada a partir das teclas que o motor deu entre o início e o fim da
/// [janela] (segundos do relógio do motor). Casa cada solta com a aperta da mesma altura (a
/// primeira aberta). Uma tecla apertada antes de [inicio] não entra; uma que ainda não
/// foi solta no fim da rodada dura até [fim]. Devolve `null` se a rodada não tocou
/// nenhuma nota: a execução anterior do item fica.
ExecucaoDaRodada? execucaoDeNotas({
  required Iterable<NotaBruta> notas,
  required ({double inicio, double fim}) janela,
  required DateTime dia,
  required String itemId,
}) {
  final naRodada = [
    for (final nota in notas)
      if (nota.em >= janela.inicio && nota.em <= janela.fim) nota,
  ];
  final tocadas = <_Tecla>[];
  final abertas = <int, List<_Tecla>>{};
  for (final nota in naRodada) {
    if (nota.ligada && nota.forca > 0) {
      final tecla = _Tecla(nota.altura, nota.forca, nota.em);
      tocadas.add(tecla);
      abertas.putIfAbsent(nota.altura, () => []).add(tecla);
    } else {
      final fila = abertas[nota.altura];
      if (fila == null || fila.isEmpty) continue;
      fila.removeAt(0).soltaEm = nota.em;
    }
  }
  if (tocadas.isEmpty) return null;
  final cortadas = tocadas.length > kLimiteDeNotasDaExecucao;
  return ExecucaoDaRodada(
    dia: diaDe(dia),
    itemId: itemId,
    duracaoMs: _ms(janela.fim - janela.inicio),
    truncada: cortadas,
    notas: [
      for (final tecla in tocadas.take(kLimiteDeNotasDaExecucao))
        NotaTocada(
          altura: tecla.altura,
          ataqueMs: _ms(tecla.apertadaEm - janela.inicio),
          duracaoMs: _ms((tecla.soltaEm ?? janela.fim) - tecla.apertadaEm),
          forca: tecla.forca,
        ),
    ],
  );
}

/// Uma tecla apertada na rodada, com a hora em que foi solta (se foi).
class _Tecla {
  _Tecla(this.altura, this.forca, this.apertadaEm);

  final int altura;
  final int forca;
  final double apertadaEm;
  double? soltaEm;
}

NotaTocada _notaDoJson(Object? valor) {
  if (valor is! List<Object?> ||
      valor.length != 4 ||
      valor.any((n) => n is! int)) {
    throw const FormatoDaRotinaException(
      'execução: cada nota é [altura, ataque, duração, força], com inteiros.',
    );
  }
  final [altura, ataque, duracao, forca] = valor.cast<int>();
  if (altura < 21 || altura > 108) {
    throw const FormatoDaRotinaException('execução: a altura sai de 21 a 108.');
  }
  if (ataque < 0 || duracao < 0 || forca < 0 || forca > 127) {
    throw const FormatoDaRotinaException(
      'execução: ataque e duração não são negativos, e a força vai de 0 a 127.',
    );
  }
  return NotaTocada(
    altura: altura,
    ataqueMs: ataque,
    duracaoMs: duracao,
    forca: forca,
  );
}

int _ms(double segundos) => segundos <= 0 ? 0 : (segundos * 1000).round();
