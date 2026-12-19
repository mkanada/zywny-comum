// A ponte entre o medidor (T18) e o Verovio de verdade: o `VerovioToolkit` como
// `MusicVerovio`. Usada pela linha de comando (`tool/music_meter.dart`) e pelos
// testes; o resto do medidor só conhece a interface (`music_verovio.dart`).
import 'dart:convert';

import 'package:verovio/verovio.dart';

import 'package:zywny_comum/leitura/music_reading/music_verovio.dart';

/// O `VerovioToolkit` com uma música carregada, visto pelo medidor.
class ToolkitMusicVerovio implements MusicVerovio {
  ToolkitMusicVerovio(this._toolkit);

  final VerovioToolkit _toolkit;

  @override
  String bridge() => _toolkit.renderToBridgeJson();

  /// O `music.json` do Verovio (as cifras estruturadas).
  String musicJson() => _toolkit.renderToMusicJson();

  /// O MEI que o Verovio exporta.
  String mei() => _toolkit.getMEI();

  @override
  Map<String, String> attributes(String id) {
    final text = _toolkit.getElementAttr(id).trim();
    if (text.isEmpty) return const {};
    final decoded = jsonDecode(text);
    if (decoded is! Map) return const {};
    return {
      for (final entry in decoded.entries) '${entry.key}': '${entry.value}',
    };
  }
}

/// O retrato de [live] com o `music.json` e o MEI (o que a leitura nativa devolve
/// com `kMusicDerivationOption`), para os testes e a linha de comando.
SnapshotMusicVerovio musicSnapshotWithDerivation(ToolkitMusicVerovio live) =>
    musicSnapshotOf(live, music: live.musicJson(), mei: live.mei());

/// Carrega [data] (um MusicXML ou um MEI) no [toolkit], com a transposição
/// [transpose] se houver (o que o Verovio entende: semitons `-2`, intervalo
/// `+P4` ou tom `C`), e lê a música. Lança [StateError] com o log do Verovio se
/// ele recusa o arquivo.
MusicRead loadMusic(VerovioToolkit toolkit, String data, {String? transpose}) {
  toolkit.resetOptions();
  if (transpose != null &&
      !toolkit.setOptions(jsonEncode({'transpose': transpose}))) {
    throw StateError(_logOf(toolkit, 'as opções de transposição'));
  }
  if (!toolkit.loadData(data)) throw StateError(_logOf(toolkit, 'a música'));
  return readMusic(ToolkitMusicVerovio(toolkit));
}

String _logOf(VerovioToolkit toolkit, String what) {
  final log = toolkit.getLog().trim();
  final first = log.isEmpty ? 'sem log' : log.split('\n').first.trim();
  return 'O Verovio não carregou $what: $first';
}
