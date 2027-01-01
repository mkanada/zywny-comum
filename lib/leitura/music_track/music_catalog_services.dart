// Os serviços do aparelho que a medição das músicas usa, como contratos. O catálogo
// (music_catalog.dart) só conhece estes contratos: o app monta as versões do
// aparelho em `musicCatalogForApp` (music_catalog_app.dart), e as que não fazem nada
// servem onde não há serviço (os testes, a Web, o desktop).

/// O serviço que segura a medição viva com a tela desligada (`MusicKeepAlive`, no
/// Android).
abstract interface class MusicMeasuring {
  /// Pede a permissão de notificação antes da primeira medida.
  Future<void> askPermission();

  /// O andamento: [done] de [total] músicas medidas.
  Future<void> update(int done, int total);

  /// Encerra o serviço quando a medida acaba.
  Future<void> stop();
}

/// A versão que não faz nada.
class NoMusicMeasuring implements MusicMeasuring {
  const NoMusicMeasuring();

  @override
  Future<void> askPermission() async {}

  @override
  Future<void> update(int done, int total) async {}

  @override
  Future<void> stop() async {}
}

/// As medidas que ficam ao lado das músicas da pasta importada (`MusicSidecars`, no
/// Android): as que a importação achou, as que faltam gravar e a gravação.
abstract interface class MusicSummaryOutbox {
  /// As medidas achadas ao lado das músicas, por hash (o texto de cada uma).
  Future<Map<String, String>> takeIncoming();

  /// Os hashes medidos que ainda não têm o arquivo ao lado da música.
  Future<Set<String>> unwritten();

  /// Grava o texto de cada medida, por hash.
  Future<void> write(Map<String, String> texts);
}

/// A versão que não faz nada.
class NoMusicSummaryOutbox implements MusicSummaryOutbox {
  const NoMusicSummaryOutbox();

  @override
  Future<Map<String, String>> takeIncoming() async => const {};

  @override
  Future<Set<String>> unwritten() async => const {};

  @override
  Future<void> write(Map<String, String> texts) async {}
}
