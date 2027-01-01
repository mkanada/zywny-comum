// LP24.1: o estado novo da trilha da música (Dart puro, sem Flutter). Guarda a
// música da vez, as músicas já tocadas e, por música, as chaves dos itens feitos
// (`MusicItem.key`). Não guarda a conta das passadas limpas seguidas: ela vive na
// tela (LP24, "Pontos em aberto", 2).
//
// Decisões deste passo:
// - a leitura do JSON antigo não dá erro. A música da vez e as tocadas, que não
//   são progresso, passam; o resto do LP23 (etapas, andamento, camadas) cai, e a
//   trilha começa sem itens feitos (LP24, decisão 13). Os itens ficam na chave
//   `feitos`, que o LP23 não usa, para o JSON antigo nunca ser lido como itens;
// - chave de item que não lê (`MusicItem.tryParse`) é descartada na leitura.
//
// LP24.5: o store (`MusicTrackStore`, chave `music_items_state`): o cache estático
// da última gravação e a leitura recusada, que não deixa gravar por cima do que não
// foi visto. A chave é nova: o estado do LP23 (chave `music_track_state`) não é lido
// nem convertido (decisão 13); o LP24.8 tirou o código dele e deixou o dado
// gravado no aparelho como está.
import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_diag/diag_log.dart';

import 'package:zywny_comum/leitura/music_track/music_item.dart';

import 'song_list_progress.dart';

/// O estado da trilha da música (ver o arquivo).
@immutable
class MusicTrackState implements SongListProgress {
  const MusicTrackState({
    this.hash,
    this.played = const {},
    this.done = const {},
  });

  /// Lê o JSON guardado; o que não for válido volta ao vazio. Aceita o JSON do LP23
  /// (ver o arquivo).
  factory MusicTrackState.fromJson(Object? json) {
    if (json is! Map) return const MusicTrackState();
    final hash = json['hash'];
    return MusicTrackState(
      hash: hash is String && hash.isNotEmpty ? hash : null,
      played: _strings(json['played']),
      done: _readDone(json['feitos']),
    );
  }

  /// O resumo da última música treinada (a que o aluno abriu por último ou em
  /// que fechou uma etapa); `null` quer dizer que ainda não abriu nenhuma.
  @override
  final String? hash;

  /// As músicas já tocadas: a escolha prefere as que não estão aqui.
  final Set<String> played;

  /// Música (o resumo) → as chaves dos itens feitos nela (`MusicItem.key`).
  final Map<String, Set<String>> done;

  /// As chaves dos itens feitos da música [hash] (vazio se nenhum).
  ///
  /// Quem já fez uma etapa de tempo real do trecho (`s50` em diante) tem a
  /// "notas e duração" (`hold`) contada como feita, mesmo sem tê-la gravado: ND10
  /// acrescentou a etapa depois de haver progresso gravado, e o aluno que já
  /// passou do "só notas" não deve voltar a fazê-la. Essa chave só existe aqui
  /// (`_withHolds`), e não entra no JSON: `markDone` grava só o que foi feito.
  @override
  Set<String> doneOf(String hash) => _withHolds(done[hash] ?? const {});

  /// [raw] com a `hold` de cada camada e trecho que tem uma etapa de tempo real.
  static Set<String> _withHolds(Set<String> raw) => {
    ...raw,
    for (final key in raw)
      if (MusicItem.tryParse(key) case final item?
          when item.stage.mode == PlayMode.realtime)
        MusicItem(
          layer: item.layer,
          section: item.section,
          stage: MusicStage.hold,
        ).key,
  };

  /// O item [item] está feito na música [hash].
  bool isDone(String hash, MusicItem item) => doneOf(hash).contains(item.key);

  /// A música [hash] passa a ser a da vez, e entra nas tocadas.
  MusicTrackState choose(String hash) =>
      MusicTrackState(hash: hash, played: {...played, hash}, done: done);

  /// A música [hash] é a última treinada (aberta pelo aluno): a lista a põe à
  /// parte, no topo. Não conta como tocada (`played` fica como está).
  MusicTrackState withLast(String hash) =>
      MusicTrackState(hash: hash, played: played, done: done);

  /// Larga a música da vez (o aluno escolhe outra); o que foi feito fica.
  MusicTrackState drop() => MusicTrackState(played: played, done: done);

  /// O item [item] da música [hash] fica feito. Refazer um item feito não muda nada.
  MusicTrackState markDone(String hash, MusicItem item) => MusicTrackState(
    hash: this.hash,
    played: played,
    // Só o gravado (`done`, não `doneOf`): a `hold` implícita não vai para o JSON.
    done: {
      ...done,
      hash: {...?done[hash], item.key},
    },
  );

  Map<String, Object?> toJson() => {
    if (hash != null) 'hash': hash,
    'played': played.toList()..sort(),
    'feitos': {
      for (final entry in done.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value.toList()..sort(),
    },
  };

  /// Os itens feitos de cada música: só as chaves que leem como item.
  static Map<String, Set<String>> _readDone(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, Set<String>>{};
    for (final entry in raw.entries) {
      final hash = entry.key;
      if (hash is! String || hash.isEmpty) continue;
      final keys = {
        for (final key in _strings(entry.value))
          if (MusicItem.tryParse(key) != null) key,
      };
      if (keys.isNotEmpty) out[hash] = keys;
    }
    return out;
  }

  static Set<String> _strings(Object? raw) => raw is List
      ? {
          for (final item in raw)
            if (item is String && item.isNotEmpty) item,
        }
      : const {};
}

/// Onde o [MusicTrackState] fica guardado (ver o arquivo). Falha sem exceção.
class MusicTrackStore {
  MusicTrackStore({SharedPreferencesAsync? prefs})
    : _prefsDado = prefs,
      _memoria = null;

  /// Um store só de memória (TC07, a rotina do aluno): as etapas feitas ficam na
  /// classe, sem armazenamento e sem o cache estático.
  MusicTrackStore.emMemoria() : _prefsDado = null, _memoria = MusicTrackState();

  /// O armazenamento, criado na primeira vez: o store de memória nunca o toca.
  SharedPreferencesAsync? _prefsDado;
  SharedPreferencesAsync get _prefs => _prefsDado ??= SharedPreferencesAsync();

  /// O estado das etapas, quando o store é só de memória (`null` no de verdade).
  MusicTrackState? _memoria;

  static const key = 'music_items_state';

  /// A última gravação, ainda em curso ou já feita: a tela pode fechar enquanto
  /// a gravação não terminou, e a que abre logo depois não pode ler o estado de
  /// antes. É estático: dois stores do mesmo armazenamento leem a última
  /// gravação um do outro.
  static MusicTrackState? _latest;

  /// `true` depois de uma leitura que o armazenamento recusou (JSON estragado não
  /// conta): gravar o estado vazio apagaria as etapas feitas, então [save]
  /// recusa até uma leitura dar certo.
  static bool _unreadable = false;

  /// Esquece a última gravação e a leitura recusada (só para os testes).
  @visibleForTesting
  static void debugReset() {
    _latest = null;
    _unreadable = false;
  }

  Future<MusicTrackState> load() async {
    final memoria = _memoria;
    if (memoria != null) return memoria;
    final latest = _latest;
    if (latest != null) return latest;
    final String? raw;
    try {
      raw = await _prefs.getString(key);
    } on Object catch (e) {
      _unreadable = true;
      DiagLog.log('erro', 'música: não consegui ler "$key": $e');
      return const MusicTrackState();
    }
    _unreadable = false;
    if (raw == null) return const MusicTrackState();
    try {
      return MusicTrackState.fromJson(jsonDecode(raw));
    } on Object {
      // JSON estragado: a trilha recomeça vazia, e a próxima gravação o troca.
      return const MusicTrackState();
    }
  }

  /// `true` se gravou.
  Future<bool> save(MusicTrackState state) async {
    if (_memoria != null) {
      _memoria = state;
      return true;
    }
    if (_unreadable) return false;
    _latest = state;
    void forget() {
      if (identical(_latest, state)) _latest = null;
    }

    try {
      await _prefs.setString(key, jsonEncode(state.toJson()));
      forget();
      return true;
    } on Object {
      forget();
      return false;
    }
  }
}
