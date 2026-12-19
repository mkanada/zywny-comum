// A rodada gravada (TC13, docs/plano/TC13-relatorio-detalhado-do-aluno.md): tudo o que o
// relatório do aluno e o do professor mostram de uma rodada, no formato `zywny-execucao-2`.
// Cada rodada é um documento próprio, `execucoes/{dia}_{item}_{n}`, com o JSON deste
// arquivo em gzip (`dados`); a partitura da rodada vai à parte, em gzip (`partitura`), e
// este arquivo só a guarda e a devolve: não lê o MusicXML. Dart puro: sem Flutter e sem
// Firestore. O formato 1 (`ExecucaoDaRodada`, em `rotina_execucao.dart`) continua lido
// pelo professor.
//
// O JSON (sem compactar), resumido:
//   {"formato": "zywny-execucao-2", "dia": "2026-12-01", "item": "i1", "numero": 3,
//    "hora": "2026-12-01T09:30:15.000", "treino": null, "exercicio": "Ode",
//    "contou": true, "limpa": false, "parcial": false, "interrompida": false,
//    "truncada": false, "duracaoMs": 61230, "andamento": 72, "velocidade": 1.0,
//    "acertos": 40, "total": 42, "erros": 2, "notas": [[60, 0, 480, 80]],
//    "vereditos": [["c", 60, -12, 1000, 0, 0, "n1", ["n1"]],
//                  ["f", 0, 0, 2000, 1, 0, null, []]],
//    "voltas": [[2, 2, 3, 1, 0, 2, 72.0]], "rotulos": {"0": "3"},
//    "notasDoApp": ["n2"], "eco": [[[0], [1]]],
//    "partitura": {"nome": "001.musicxml", "transpose": null, "xmlIdSeed": 1}}
// Um veredito é `[tipo, altura, deltaMs, ms, compasso, tentativa, id, alvos]`; uma volta,
// `[compasso, primeiro, ultimo, tentativa, degrau, degraus, andamento]`; um trecho do eco,
// `[ouca, toque]`. As notas tocadas são `[altura, ataque, duração, força]`, como no
// formato 1.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:equatable/equatable.dart';

import 'rotina_execucao.dart';
import 'rotina_formato.dart';

/// O identificador do formato da rodada gravada (o campo `formato`).
const kFormatoDaRodada = 'zywny-execucao-2';

/// Quantas rodadas se guardam por item e dia. Ao enviar a de número `n` acima de 40, o
/// aluno apaga também a `n - 40` (melhor esforço).
const kRodadasPorItemEDia = 40;

/// Teto de vereditos por rodada. Quem grava a rodada corta o que passa dele.
const kLimiteDeVereditos = 8000;

/// Tamanho máximo, em bytes, da partitura compactada. Acima disso ela sai `null` (o
/// professor só ouve). O documento do Firestore tem teto de 1 MiB.
const kLimiteDaPartitura = 650000;

/// Tamanho máximo, em bytes, dos dados da rodada compactados (o JSON em gzip).
const kLimiteDosDados = 300000;

const _onde = 'rodada';

/// Como uma nota da partitura saiu: certa, errada, faltou, adiantada ou atrasada. No JSON
/// vai o código curto (`c`, `e`, `f`, `a`, `t`).
enum TipoDeVeredito {
  certa('c'),
  errada('e'),
  faltou('f'),
  adiantada('a'),
  atrasada('t');

  const TipoDeVeredito(this.codigo);

  /// O código do tipo no JSON.
  final String codigo;
}

/// Um veredito da rodada: uma nota da partitura (ou uma tecla que não tinha nota), com o
/// tipo, a altura que soou (0 quando faltou), o desvio em ms (tocada − esperada), o
/// instante musical, a ocorrência do compasso, a tentativa (0 é a passada; 1 em diante,
/// as repetições da escada), o id da nota (`null` no errado) e os ids das colunas em que
/// a tecla errada é desenhada.
final class VereditoGravado extends Equatable {
  const VereditoGravado({
    required this.tipo,
    required this.altura,
    required this.deltaMs,
    required this.ms,
    required this.compasso,
    required this.tentativa,
    this.id,
    this.alvos = const [],
  });

  /// Lê o veredito da lista JSON. Lança [FormatoDaRotinaException] se algum campo não bate.
  factory VereditoGravado.fromJson(Object? valor) {
    final c = _campos(valor, 8, 'o veredito');
    final id = c[6];
    if (id != null && id is! String) {
      throw const FormatoDaRotinaException('rodada: o id do veredito é texto.');
    }
    return VereditoGravado(
      tipo: _tipoDoJson(c[0]),
      altura: _entre(c[1], 0, 127, 'a altura do veredito'),
      deltaMs: _inteiro(c[2], 'o desvio'),
      ms: _inteiro(c[3], 'o instante'),
      compasso: _naoNegativo(c[4], 'o compasso'),
      tentativa: _naoNegativo(c[5], 'a tentativa'),
      id: id as String?,
      alvos: _textos(c[7], 'os alvos'),
    );
  }

  /// O tipo do veredito.
  final TipoDeVeredito tipo;

  /// A altura que soou, em MIDI. Zero quando faltou.
  final int altura;

  /// O desvio em milissegundos: tocada − esperada.
  final int deltaMs;

  /// O instante musical da nota, em milissegundos.
  final int ms;

  /// A ocorrência do compasso na partitura.
  final int compasso;

  /// 0 é a passada; k é a k-ésima repetição da escada de repetição.
  final int tentativa;

  /// O id da nota na partitura; `null` no errado.
  final String? id;

  /// Em `errada`: os ids das colunas da partitura em que a tecla é desenhada.
  final List<String> alvos;

  /// A lista JSON do veredito.
  List<Object?> toJson() => [
    tipo.codigo,
    altura,
    deltaMs,
    ms,
    compasso,
    tentativa,
    id,
    alvos,
  ];

  @override
  List<Object?> get props => [
    tipo,
    altura,
    deltaMs,
    ms,
    compasso,
    tentativa,
    id,
    alvos,
  ];
}

/// Um degrau da escada de repetição que a rodada levou: o compasso que deu início, o trecho
/// repetido (`primeiro` a `ultimo`), a tentativa (1 em diante), o degrau (índice na escada,
/// de baixo para cima), quantos degraus a escada tinha e o andamento (`null` = só notas).
final class VoltaGravada extends Equatable {
  const VoltaGravada({
    required this.compasso,
    required this.primeiro,
    required this.ultimo,
    required this.tentativa,
    required this.degrau,
    required this.degraus,
    this.andamento,
  });

  /// Lê a volta da lista JSON. Lança [FormatoDaRotinaException] se algum campo não bate.
  factory VoltaGravada.fromJson(Object? valor) {
    final c = _campos(valor, 7, 'a volta');
    return VoltaGravada(
      compasso: _naoNegativo(c[0], 'o compasso da volta'),
      primeiro: _naoNegativo(c[1], 'o primeiro compasso do trecho'),
      ultimo: _naoNegativo(c[2], 'o último compasso do trecho'),
      tentativa: _naoNegativo(c[3], 'a tentativa da volta'),
      degrau: _naoNegativo(c[4], 'o degrau'),
      degraus: _naoNegativo(c[5], 'o número de degraus'),
      andamento: _decimalOpcional(c[6]),
    );
  }

  /// O compasso que errou e deu início à volta.
  final int compasso;

  /// O primeiro compasso do trecho repetido.
  final int primeiro;

  /// O último compasso do trecho repetido.
  final int ultimo;

  /// A tentativa: 1 é a primeira repetição.
  final int tentativa;

  /// O índice do degrau (0 é o de baixo).
  final int degrau;

  /// Quantos degraus a escada tinha.
  final int degraus;

  /// O andamento do degrau, em fração do andamento escrito (0,75 = 75%, como
  /// `LoggedRung.speed`), não em bpm; `null` quando o degrau é só notas.
  final double? andamento;

  /// A lista JSON da volta.
  List<Object?> toJson() => [
    compasso,
    primeiro,
    ultimo,
    tentativa,
    degrau,
    degraus,
    andamento,
  ];

  @override
  List<Object?> get props => [
    compasso,
    primeiro,
    ultimo,
    tentativa,
    degrau,
    degraus,
    andamento,
  ];
}

/// Um trecho do eco (issue 39): os compassos de ouça (o app toca) e os de toque (o aluno
/// repete), pelo número da ocorrência na partitura.
final class TrechoDoEco extends Equatable {
  const TrechoDoEco({required this.ouca, required this.toque});

  /// Lê o trecho da lista JSON `[ouca, toque]`.
  factory TrechoDoEco.fromJson(Object? valor) {
    final c = _campos(valor, 2, 'o trecho do eco');
    return TrechoDoEco(
      ouca: _inteiros(c[0], 'os compassos de ouça'),
      toque: _inteiros(c[1], 'os compassos de toque'),
    );
  }

  /// Os compassos de ouça (o app toca), pela ocorrência.
  final List<int> ouca;

  /// Os compassos de toque (o aluno repete), pela ocorrência.
  final List<int> toque;

  /// A lista JSON do trecho.
  List<Object?> toJson() => [ouca, toque];

  @override
  List<Object?> get props => [ouca, toque];
}

/// A partitura da rodada, sem os bytes (eles vão à parte, compactados): o nome do arquivo,
/// que decide o formato, a transposição e a semente dos ids.
final class PartituraDaRodada extends Equatable {
  const PartituraDaRodada({required this.nome, this.transpose, this.xmlIdSeed});

  /// Lê a partitura do JSON.
  factory PartituraDaRodada.fromJson(Map<String, Object?> json) {
    return PartituraDaRodada(
      nome: textoDoJson(json, 'nome', onde: _onde),
      transpose: textoOpcionalDoJson(json, 'transpose', onde: _onde),
      xmlIdSeed: inteiroOpcionalDoJson(json, 'xmlIdSeed', onde: _onde),
    );
  }

  /// O nome do arquivo da partitura (o `fileName`), que decide o formato.
  final String nome;

  /// A transposição da rodada, se houve.
  final String? transpose;

  /// A semente dos ids (`xmlIdSeed`), se a rodada a usou.
  final int? xmlIdSeed;

  /// O objeto JSON da partitura.
  Map<String, Object?> toJson() => {
    'nome': nome,
    'transpose': transpose,
    'xmlIdSeed': xmlIdSeed,
  };

  @override
  List<Object?> get props => [nome, transpose, xmlIdSeed];
}

/// Uma rodada gravada: o dia e o item (a chave do documento), o número da rodada no dia
/// (0 enquanto não recebe um), a hora do relógio, o treino e o exercício, os flags (se
/// contou, se foi limpa, parcial, interrompida, truncada), a duração, o andamento, a
/// velocidade, os acertos e o total, os erros, as teclas, os vereditos, as voltas, os
/// rótulos das ocorrências, as notas do app, o eco e a partitura.
final class RodadaGravada extends Equatable {
  const RodadaGravada({
    required this.dia,
    required this.itemId,
    required this.hora,
    required this.exercicio,
    required this.contou,
    required this.limpa,
    required this.parcial,
    required this.interrompida,
    required this.truncada,
    required this.duracaoMs,
    required this.velocidade,
    required this.acertos,
    required this.total,
    this.numero = 0,
    this.treino,
    this.andamento,
    this.erros,
    this.notas = const [],
    this.vereditos = const [],
    this.voltas = const [],
    this.rotulos = const {},
    this.notasDoApp = const [],
    this.eco = const [],
    this.partitura,
  });

  /// Lê a rodada do JSON (sem compactar). Lança [FormatoDaRotinaException] se o formato
  /// não é o `zywny-execucao-2` ou se algum campo não bate.
  factory RodadaGravada.fromJson(Map<String, Object?> json) {
    if (json['formato'] != kFormatoDaRodada) {
      throw const FormatoDaRotinaException(
        'A rodada não é do formato "$kFormatoDaRodada".',
      );
    }
    return RodadaGravada(
      dia: dataDoDiaDoJson(json['dia'], onde: _onde),
      itemId: textoDoJson(json, 'item', onde: _onde),
      numero: inteiroDoJson(json, 'numero', onde: _onde),
      hora: _horaDoJson(json),
      treino: textoOpcionalDoJson(json, 'treino', onde: _onde),
      exercicio: textoDoJson(json, 'exercicio', onde: _onde),
      contou: _simNao(json, 'contou'),
      limpa: _simNao(json, 'limpa'),
      parcial: _simNao(json, 'parcial'),
      interrompida: _simNao(json, 'interrompida'),
      truncada: _simNao(json, 'truncada'),
      duracaoMs: inteiroDoJson(json, 'duracaoMs', onde: _onde),
      andamento: inteiroOpcionalDoJson(json, 'andamento', onde: _onde),
      velocidade: _decimal(json, 'velocidade'),
      acertos: inteiroDoJson(json, 'acertos', onde: _onde),
      total: inteiroDoJson(json, 'total', onde: _onde),
      erros: inteiroOpcionalDoJson(json, 'erros', onde: _onde),
      notas: [
        for (final nota in listaDoJson(json['notas'], onde: _onde))
          _notaDaRodada(nota),
      ],
      vereditos: [
        for (final veredito in listaDoJson(json['vereditos'], onde: _onde))
          VereditoGravado.fromJson(veredito),
      ],
      voltas: [
        for (final volta in listaDoJson(json['voltas'], onde: _onde))
          VoltaGravada.fromJson(volta),
      ],
      rotulos: _rotulosDoJson(json['rotulos']),
      notasDoApp: _textos(json['notasDoApp'], 'as notas do app'),
      eco: [
        for (final trecho in listaDoJson(json['eco'], onde: _onde))
          TrechoDoEco.fromJson(trecho),
      ],
      partitura: _partituraDoJson(json['partitura']),
    );
  }

  /// Lê a rodada compactada (o que [compactar] devolve).
  factory RodadaGravada.descompactar(Uint8List bytes) {
    return RodadaGravada.fromJson(mapaDoJson(_jsonDoGzip(bytes), onde: _onde));
  }

  /// O dia da rotina (só a data).
  final DateTime dia;

  /// O id do item na rotina.
  final String itemId;

  /// O número da rodada no dia, de 1 em diante. Zero enquanto ela ainda não tem um.
  final int numero;

  /// A hora da rodada, do relógio do aparelho (a hora em que acabou).
  final DateTime hora;

  /// O treino, quando o item é de um treino com nome (`null` nos outros).
  final String? treino;

  /// O nome do exercício, como a tela o mostra.
  final String exercicio;

  /// Se a rodada contou para o progresso.
  final bool contou;

  /// Se a rodada foi limpa (sem erro, pelo critério do exercício).
  final bool limpa;

  /// Se a rodada acabou antes do fim previsto (parcial).
  final bool parcial;

  /// Se o aluno saiu no meio da rodada.
  final bool interrompida;

  /// Se a rodada tocou mais teclas do que o teto da gravação.
  final bool truncada;

  /// A duração da rodada, do começo ao fim, em milissegundos.
  final int duracaoMs;

  /// O andamento da rodada, em bpm (`null` quando não há um).
  final int? andamento;

  /// A velocidade do exercício (1.0 é o andamento escrito).
  final double velocidade;

  /// As notas que acertaram.
  final int acertos;

  /// As notas que a rodada tinha.
  final int total;

  /// Os erros da rodada (`null` quando o exercício não conta erros).
  final int? erros;

  /// As teclas que o aluno tocou, na ordem do ataque (o que a rodada guardou).
  final List<NotaTocada> notas;

  /// Os vereditos de cada nota da partitura, de todas as tentativas.
  final List<VereditoGravado> vereditos;

  /// As voltas da escada de repetição.
  final List<VoltaGravada> voltas;

  /// O número que a partitura mostra em cada ocorrência de compasso (ocorrência → rótulo).
  final Map<int, String> rotulos;

  /// Os ids das notas que o app tocou (a parte do app, em cinza na rodada).
  final List<String> notasDoApp;

  /// Os trechos do eco (issue 39). Vazio fora da rodada do Eco.
  final List<TrechoDoEco> eco;

  /// A partitura da rodada, sem os bytes; `null` quando não se guardou.
  final PartituraDaRodada? partitura;

  /// A chave do documento: `{dia}_{item}_{numero}`.
  String get chave => chaveDaRodada(dia, itemId, numero);

  /// Quantas notas erradas a rodada teve: os vereditos `errada` e `faltou` da passada
  /// (tentativa 0). É o selo do item no relatório.
  int get notasErradas => vereditos
      .where(
        (v) =>
            v.tentativa == 0 &&
            (v.tipo == TipoDeVeredito.errada ||
                v.tipo == TipoDeVeredito.faltou),
      )
      .length;

  /// A cópia desta rodada com o número [n] (o aluno o recebe ao enviar).
  RodadaGravada comNumero(int n) => RodadaGravada(
    dia: dia,
    itemId: itemId,
    numero: n,
    hora: hora,
    treino: treino,
    exercicio: exercicio,
    contou: contou,
    limpa: limpa,
    parcial: parcial,
    interrompida: interrompida,
    truncada: truncada,
    duracaoMs: duracaoMs,
    andamento: andamento,
    velocidade: velocidade,
    acertos: acertos,
    total: total,
    erros: erros,
    notas: notas,
    vereditos: vereditos,
    voltas: voltas,
    rotulos: rotulos,
    notasDoApp: notasDoApp,
    eco: eco,
    partitura: partitura,
  );

  /// O JSON da rodada (sem compactar).
  Map<String, Object?> toJson() => {
    'formato': kFormatoDaRodada,
    'dia': dataDoDiaParaJson(dia),
    'item': itemId,
    'numero': numero,
    'hora': hora.toIso8601String(),
    'treino': treino,
    'exercicio': exercicio,
    'contou': contou,
    'limpa': limpa,
    'parcial': parcial,
    'interrompida': interrompida,
    'truncada': truncada,
    'duracaoMs': duracaoMs,
    'andamento': andamento,
    'velocidade': velocidade,
    'acertos': acertos,
    'total': total,
    'erros': erros,
    'notas': [
      for (final nota in notas)
        [nota.altura, nota.ataqueMs, nota.duracaoMs, nota.forca],
    ],
    'vereditos': [for (final veredito in vereditos) veredito.toJson()],
    'voltas': [for (final volta in voltas) volta.toJson()],
    'rotulos': {
      for (final entrada in rotulos.entries) '${entrada.key}': entrada.value,
    },
    'notasDoApp': notasDoApp,
    'eco': [for (final trecho in eco) trecho.toJson()],
    'partitura': partitura?.toJson(),
  };

  /// A rodada como vai ao Firestore: o JSON em gzip.
  Uint8List compactar() => _compactado(utf8.encode(jsonEncode(toJson())));

  @override
  List<Object?> get props => [
    dia,
    itemId,
    numero,
    hora,
    treino,
    exercicio,
    contou,
    limpa,
    parcial,
    interrompida,
    truncada,
    duracaoMs,
    andamento,
    velocidade,
    acertos,
    total,
    erros,
    notas,
    vereditos,
    voltas,
    rotulos,
    notasDoApp,
    eco,
    partitura,
  ];
}

/// A chave da rodada [numero] de [itemId] no dia [dia] (o id do documento no Firestore).
String chaveDaRodada(DateTime dia, String itemId, int numero) =>
    '${dataDoDiaParaJson(dia)}_${itemId}_$numero';

/// Compacta a partitura (os bytes do MusicXML, ou do que o formato for) em gzip. Não olha
/// o conteúdo.
Uint8List compactarPartitura(Uint8List bytes) => _compactado(bytes);

/// Descompacta a partitura que [compactarPartitura] fez. Lança
/// [FormatoDaRotinaException] se os bytes não são gzip.
Uint8List descompactarPartitura(Uint8List bytes) {
  try {
    return Uint8List.fromList(GZipDecoder().decodeBytes(bytes));
  } on Object {
    throw const FormatoDaRotinaException('A partitura não está compactada.');
  }
}

/// A versão do formato de um documento de execução do Firestore: 2 se o campo `formato`
/// é 2; 1 se o documento não tem `formato` (o documento antigo `{dia}_{item}`); `null` se
/// tem outro valor.
int? formatoDoDocumento(Map<String, Object?> campos) {
  final formato = campos['formato'];
  if (formato == null) return 1;
  return formato == 2 ? 2 : null;
}

/// Uma rodada como o professor a recebe do Firestore (TC13, fase A6): o id do documento
/// (`{dia}_{item}_{numero}`), o aluno que a mandou e os bytes como estão lá. `dados` é o
/// JSON da rodada em gzip ([RodadaGravada.compactar]); `partitura`, a partitura em gzip
/// ([compactarPartitura]), ou `null`. Quem os lê é o professor (fase A10).
final class RodadaRecebida extends Equatable {
  const RodadaRecebida({
    required this.id,
    required this.alunoUid,
    required this.dados,
    this.partitura,
  });

  /// O id do documento: a chave da rodada, `{dia}_{item}_{numero}`.
  final String id;

  /// O aluno que mandou a rodada.
  final String alunoUid;

  /// A rodada compactada (o JSON em gzip).
  final Uint8List dados;

  /// A partitura compactada (gzip), ou `null` quando a rodada não a levou.
  final Uint8List? partitura;

  @override
  List<Object?> get props => [id, alunoUid, dados, partitura];
}

Uint8List _compactado(List<int> bruto) =>
    Uint8List.fromList(GZipEncoder().encode(bruto));

Object? _jsonDoGzip(Uint8List bytes) {
  final List<int> texto;
  try {
    texto = GZipDecoder().decodeBytes(bytes);
  } on Object {
    throw const FormatoDaRotinaException('A rodada não está compactada.');
  }
  try {
    return jsonDecode(utf8.decode(texto));
  } on FormatException {
    throw const FormatoDaRotinaException('A rodada não é JSON.');
  }
}

NotaTocada _notaDaRodada(Object? valor) {
  final c = _campos(valor, 4, 'a nota');
  return NotaTocada(
    altura: _entre(c[0], 21, 108, 'a altura da nota'),
    ataqueMs: _naoNegativo(c[1], 'o ataque'),
    duracaoMs: _naoNegativo(c[2], 'a duração'),
    forca: _entre(c[3], 0, 127, 'a força'),
  );
}

TipoDeVeredito _tipoDoJson(Object? codigo) {
  for (final tipo in TipoDeVeredito.values) {
    if (tipo.codigo == codigo) return tipo;
  }
  throw const FormatoDaRotinaException(
    'rodada: o veredito não tem um tipo conhecido.',
  );
}

PartituraDaRodada? _partituraDoJson(Object? valor) => valor == null
    ? null
    : PartituraDaRodada.fromJson(mapaDoJson(valor, onde: _onde));

DateTime _horaDoJson(Map<String, Object?> json) {
  final hora = dataHoraOpcionalDoJson(json, 'hora', onde: _onde);
  return hora ??
      (throw const FormatoDaRotinaException('rodada: falta a hora.'));
}

Map<int, String> _rotulosDoJson(Object? valor) {
  final mapa = mapaDoJson(valor, onde: _onde);
  return {
    for (final entrada in mapa.entries)
      _numeroDaChave(entrada.key): _texto(entrada.value, 'o rótulo'),
  };
}

int _numeroDaChave(String chave) =>
    int.tryParse(chave) ??
    (throw FormatoDaRotinaException(
      'rodada: a chave `$chave` dos rótulos não é um número.',
    ));

bool _simNao(Map<String, Object?> json, String chave) {
  final valor = json[chave];
  if (valor is bool) return valor;
  throw FormatoDaRotinaException('rodada: `$chave` não é sim ou não.');
}

double _decimal(Map<String, Object?> json, String chave) {
  final valor = json[chave];
  if (valor is num) return valor.toDouble();
  throw FormatoDaRotinaException('rodada: falta o número `$chave`.');
}

double? _decimalOpcional(Object? valor) {
  if (valor == null) return null;
  if (valor is num) return valor.toDouble();
  throw const FormatoDaRotinaException(
    'rodada: o andamento da volta é um número.',
  );
}

/// A lista de [quantos] campos de [valor]; lança se não tem esse tamanho.
List<Object?> _campos(Object? valor, int quantos, String o) {
  final lista = listaDoJson(valor, onde: _onde);
  if (lista.length != quantos) {
    throw FormatoDaRotinaException('$_onde: $o tem $quantos campos.');
  }
  return lista;
}

int _inteiro(Object? valor, String campo) {
  if (valor is int) return valor;
  throw FormatoDaRotinaException('$_onde: $campo deveria ser inteiro.');
}

int _entre(Object? valor, int minimo, int maximo, String campo) {
  final n = _inteiro(valor, campo);
  if (n < minimo || n > maximo) {
    throw FormatoDaRotinaException('$_onde: $campo sai de $minimo a $maximo.');
  }
  return n;
}

int _naoNegativo(Object? valor, String campo) {
  final n = _inteiro(valor, campo);
  if (n < 0) throw FormatoDaRotinaException('$_onde: $campo é negativo.');
  return n;
}

String _texto(Object? valor, String campo) {
  if (valor is String) return valor;
  throw FormatoDaRotinaException('$_onde: $campo deveria ser texto.');
}

List<String> _textos(Object? valor, String campo) => [
  for (final item in listaDoJson(valor, onde: _onde)) _texto(item, campo),
];

List<int> _inteiros(Object? valor, String campo) => [
  for (final item in listaDoJson(valor, onde: _onde)) _inteiro(item, campo),
];
