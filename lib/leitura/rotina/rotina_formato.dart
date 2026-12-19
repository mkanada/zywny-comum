// A rotina do dia (TC05, docs/plano/TC00-tres-apps-no-mesmo-repositorio.md): o
// formato que o professor grava e o aluno lê. Dart puro, sem Flutter e sem
// Firestore, na parte comum (não importa nenhuma casa). Este arquivo tem o que os
// outros arquivos da rotina dividem: a versão do formato, a falha de leitura, as
// datas do dia e a leitura de campos do JSON.

/// A versão do formato (`"versao"` no JSON). Quem lê uma versão maior recusa a
/// rotina: não adivinha o que não conhece. Uma versão de mesmo número pode ganhar
/// campos novos, que a leitura ignora. A versão 2 (TC11) tem a rotina de todos os
/// dias (`padroes`) e os dias são exceções; a versão 1 (só `dias`) lê-se como exceções.
const kVersaoDaRotina = 2;

/// Uma rotina que não se lê: versão que este app não conhece, campo que falta ou
/// de outro tipo, alvo ou data que não existem. A mensagem sai em português.
class FormatoDaRotinaException implements Exception {
  const FormatoDaRotinaException(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// O dia de [d] (só a data, no fuso local, sem a hora).
DateTime diaDe(DateTime d) => DateTime(d.year, d.month, d.day);

String _doisDigitos(int n) => n.toString().padLeft(2, '0');

/// A data como vai ao JSON: `2026-12-01`.
String dataDoDiaParaJson(DateTime dia) {
  final d = diaDe(dia);
  return '${d.year.toString().padLeft(4, '0')}-${_doisDigitos(d.month)}-'
      '${_doisDigitos(d.day)}';
}

/// A data como a tela mostra: `01/12/2026`.
String dataDoDiaParaTela(DateTime dia) =>
    '${_doisDigitos(dia.day)}/${_doisDigitos(dia.month)}/${dia.year}';

final _padraoDaData = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// Lê `2026-12-01`. Recusa o que não existe (`2026-02-31`), que o `DateTime`
/// aceitaria virando março.
DateTime dataDoDiaDoJson(Object? texto, {required String onde}) {
  final casa = texto is String ? _padraoDaData.firstMatch(texto) : null;
  if (casa != null) {
    final ano = int.parse(casa[1]!);
    final mes = int.parse(casa[2]!);
    final dia = int.parse(casa[3]!);
    final d = DateTime(ano, mes, dia);
    if (d.month == mes && d.day == dia) return d;
  }
  throw FormatoDaRotinaException('$onde: a data `$texto` não existe.');
}

/// O objeto JSON [valor]; lança se não é um objeto.
Map<String, Object?> mapaDoJson(Object? valor, {required String onde}) {
  if (valor is Map) return Map<String, Object?>.from(valor);
  throw FormatoDaRotinaException('$onde: deveria ser um objeto.');
}

/// A lista JSON [valor]; lança se não é uma lista.
List<Object?> listaDoJson(Object? valor, {required String onde}) {
  if (valor is List) return valor.cast<Object?>();
  throw FormatoDaRotinaException('$onde: deveria ser uma lista.');
}

/// O texto do campo [chave]; lança se falta ou não é texto.
String textoDoJson(
  Map<String, Object?> json,
  String chave, {
  required String onde,
}) {
  final valor = json[chave];
  if (valor is String) return valor;
  throw FormatoDaRotinaException('$onde: falta o texto `$chave`.');
}

/// O texto do campo [chave], ou `null` se não tem o campo.
String? textoOpcionalDoJson(
  Map<String, Object?> json,
  String chave, {
  required String onde,
}) {
  final valor = json[chave];
  if (valor == null) return null;
  if (valor is String) return valor;
  throw FormatoDaRotinaException('$onde: `$chave` deveria ser texto.');
}

/// O inteiro do campo [chave]; lança se falta ou não é inteiro.
int inteiroDoJson(
  Map<String, Object?> json,
  String chave, {
  required String onde,
}) {
  final valor = json[chave];
  if (valor is int) return valor;
  throw FormatoDaRotinaException('$onde: falta o número `$chave`.');
}

/// O inteiro do campo [chave], ou `null` se não tem o campo.
int? inteiroOpcionalDoJson(
  Map<String, Object?> json,
  String chave, {
  required String onde,
}) {
  final valor = json[chave];
  if (valor == null) return null;
  if (valor is int) return valor;
  throw FormatoDaRotinaException(
    '$onde: `$chave` deveria ser um número inteiro.',
  );
}

/// A data e a hora (ISO 8601) do campo [chave], ou `null` se não tem o campo.
DateTime? dataHoraOpcionalDoJson(
  Map<String, Object?> json,
  String chave, {
  required String onde,
}) {
  final valor = json[chave];
  if (valor == null) return null;
  final d = valor is String ? DateTime.tryParse(valor) : null;
  if (d != null) return d;
  throw FormatoDaRotinaException('$onde: `$chave` não é uma data e hora.');
}
