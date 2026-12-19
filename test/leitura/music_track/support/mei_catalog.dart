// LP23.6: um catálogo com uma música escrita no teste (um MEI, que o Verovio lê
// como entrada, não como leitura). O leitor é o do `fixture_reader.dart`.
import 'dart:convert';
import 'dart:typed_data';

import 'package:zywny_comum/leitura/music_track/music_catalog.dart';
import 'package:zywny_comum/leitura/music_track/music_collection_memory.dart';
import 'package:zywny_comum/leitura/music_track/music_hash.dart';

import '../../support/render_helper.dart';
import 'fixture_reader.dart';

/// O catálogo com a música [mei] (na coleção, com o nome `alterada.musicxml`) e a
/// chave dela.
({MusicCatalog catalog, String hash}) meiCatalog(String mei) {
  final bytes = Uint8List.fromList(utf8.encode(mei));
  final catalog = MusicCatalog(
    collection: MemoryMusicCollection(files: {'alterada.musicxml': bytes}),
    reader: FixtureReader(),
    renderer: LibverovioRenderer(),
  );
  return (catalog: catalog, hash: musicHash(bytes));
}

/// Uma música em dó maior com duas pautas (a de sol, [upper], e a de fá,
/// [lower]): cada lista tem um compasso por item (a de sol, de quatro semínimas;
/// a de fá, a nota do baixo, que a regra de vozes pede).
String meiOfStaves(List<String> upper, List<String> lower) {
  return '<mei xmlns="http://www.music-encoding.org/ns/mei"><music><body>'
      '<mdiv><score><scoreDef><staffGrp>'
      '<staffDef n="1" lines="5" clef.shape="G" clef.line="2">'
      '<keySig sig="0"/><meterSig count="4" unit="4"/></staffDef>'
      '<staffDef n="2" lines="5" clef.shape="F" clef.line="4">'
      '<keySig sig="0"/><meterSig count="4" unit="4"/></staffDef>'
      '</staffGrp></scoreDef><section>'
      '${[for (var i = 0; i < upper.length; i++) '<measure n="${i + 1}">'
            '<staff n="1"><layer n="1">${upper[i]}</layer></staff>'
            '<staff n="2"><layer n="1">${lower[i]}</layer></staff></measure>'].join()}'
      '</section></score></mdiv></body></music></mei>';
}
