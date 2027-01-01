// AC07 do AC00: o que a lista de músicas lê de uma trilha (a "Leitura pela música" e
// "Tocar pela cifra"): a última música treinada e as etapas feitas de cada uma. Dart
// puro. Quem o implementa é o estado de cada trilha (`MusicTrackState`,
// `ChordPlayState`), e a lista (`MusicCollectionScreen`) não sabe qual é.
//
// As chaves são as de cada trilha (`camada/trecho/etapa`); a lista só pergunta quais
// estão feitas numa música.
abstract interface class SongListProgress {
  /// A última música que o aluno abriu nesta trilha (o resumo), ou `null`.
  String? get hash;

  /// As chaves dos itens feitos da música [hash] (vazio se nenhum).
  Set<String> doneOf(String hash);
}
