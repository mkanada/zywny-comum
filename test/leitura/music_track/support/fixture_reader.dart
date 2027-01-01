// LP12: o leitor de teste da trilha da música, o mesmo do LP08 (copiado de
// `music_catalog_test.dart`, que fica como está). Abre os bytes no Verovio com
// as opções que o catálogo pede (a semente de ids e a transposição) e devolve o
// retrato, como o leitor nativo. O que não é MusicXML é recusado.
import 'dart:convert';
import 'dart:typed_data';

import 'package:zywny_comum/leitura/music_reading/music_toolkit.dart';

import 'package:zywny_comum/leitura/music_reading/music_verovio.dart';
import 'package:zywny_comum/render/score_music_reader.dart';

import '../../music_reading/music_support.dart';

class FixtureReader implements ScoreMusicReader {
  @override
  Future<MusicSnapshotResult> read(
    Uint8List source, {
    required String fileName,
    Map<String, Object> options = const {},
  }) async {
    final text = utf8.decode(source, allowMalformed: true);
    if (!text.contains('<score-partwise') && !text.contains('<mei')) {
      throw FormatException('não é MusicXML: $fileName');
    }
    final toolkit = openMusicToolkit();
    toolkit.resetOptions();
    final derive = options[kMusicDerivationOption] == true;
    final plain = {...options}..remove(kMusicDerivationOption);
    if (!toolkit.setOptions(jsonEncode(plain))) {
      throw StateError('opções recusadas para $fileName');
    }
    if (!toolkit.loadData(text)) {
      throw StateError('o Verovio não carregou $fileName');
    }
    final live = ToolkitMusicVerovio(toolkit);
    return MusicSnapshotResult(
      (derive ? musicSnapshotWithDerivation(live) : musicSnapshotOf(live))
          .toJson(),
    );
  }
}
