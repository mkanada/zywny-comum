// O "já vi" das explicações da primeira vez (`music_intro.dart`): as chaves dos
// assuntos que o aluno já leu. Grava no aparelho (`SharedPreferencesAsync`) e falha
// sem exceção: sem gravar, a explicação só aparece de novo na próxima vez.
//
// "Tocar pela cifra" (AC10) tem o seu registro, com outra chave de gravação
// (`storeKey`): as explicações dela não se misturam com as da leitura pela música.
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:zywny_diag/diag_log.dart';

class MusicIntroStore {
  MusicIntroStore({SharedPreferencesAsync? prefs, this.storeKey = key})
    : _prefs = prefs ?? SharedPreferencesAsync();

  /// A chave de gravação da leitura pela música (o padrão).
  static const key = 'music_intros_seen';

  /// Nos testes que não são da explicação: tudo já visto, sem ler o aparelho.
  static bool debugSeenAll = false;

  /// As chaves vistas nesta execução, por chave de gravação: a explicação que acabou
  /// de fechar não pode reaparecer antes de a gravação terminar.
  static final Map<String, Set<String>> _sessions = {};

  /// Esquece o que esta execução viu (só para os testes).
  static void debugReset() {
    _sessions.clear();
    debugSeenAll = false;
  }

  final SharedPreferencesAsync _prefs;

  /// A chave de gravação deste registro (`key` na leitura pela música).
  final String storeKey;

  Set<String> get _session => _sessions.putIfAbsent(storeKey, () => {});

  /// As chaves guardadas no aparelho; `null` se o armazenamento recusou a
  /// leitura (não se sabe o que há lá). Lista estragada lê como vazia.
  Future<Set<String>?> _stored() async {
    final String? raw;
    try {
      raw = await _prefs.getString(storeKey);
    } on Object catch (e) {
      DiagLog.log('erro', 'música: não consegui ler "$storeKey": $e');
      return null;
    }
    if (raw == null) return {};
    try {
      return {for (final item in jsonDecode(raw) as List<Object?>) '$item'};
    } on Object {
      return {};
    }
  }

  /// As chaves já vistas.
  Future<Set<String>> load() async => {...?await _stored(), ..._session};

  /// Se o assunto [intro] já foi visto.
  Future<bool> seen(String intro) async =>
      debugSeenAll || (await load()).contains(intro);

  /// Marca o assunto [intro] como visto. `true` se gravou.
  Future<bool> markSeen(String intro) async {
    _session.add(intro);
    final stored = await _stored();
    // Lido com erro: gravar só o que esta execução viu apagaria o resto. A
    // sessão guarda o assunto até o app fechar.
    if (stored == null) return false;
    try {
      await _prefs.setString(
        storeKey,
        jsonEncode({...stored, ..._session}.toList()..sort()),
      );
      return true;
    } on Object {
      return false;
    }
  }
}
