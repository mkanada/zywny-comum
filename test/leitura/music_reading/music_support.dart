// As músicas de teste do medidor (T18), lidas pelo Verovio de verdade: o
// MusicXML escrito à mão em `fixtures/src/` (e os MEI mínimos que cada teste
// escreve) passam pelo Verovio, como na linha de comando. Sem a `libverovio.so`
// (`just native`), os testes que as usam são pulados (`musicVerovioSkip`).
import 'dart:io';

import 'package:zywny_comum/leitura/music_reading/music_toolkit.dart';

import 'package:zywny_comum/leitura/music_reading/music_verovio.dart';

import 'verovio_toolkit.dart';
import '../support/render_helper.dart';

const musicFixtures = 'test/leitura/music_reading/fixtures';

/// O motivo de pular os testes sem o Verovio (null com ele).
String? get musicVerovioSkip =>
    verovioAvailable ? null : 'libverovio.so ausente';

VerovioToolkit? _toolkit;

VerovioToolkit get _shared => _toolkit ??= openVerovioToolkit();

/// O Verovio compartilhado dos testes (para quem lê a música e pede mais a ele).
VerovioToolkit openMusicToolkit() => _shared;

/// O MusicXML de uma partitura de `fixtures/src/`.
String musicFixtureText(String name) =>
    File('$musicFixtures/src/$name.musicxml').readAsStringSync();

/// A música de um texto (MusicXML ou MEI), com a transposição do Verovio se
/// houver (semitons `-2`, intervalo `+P4` ou tom `C`).
MusicRead musicOfText(String data, {String? transpose}) =>
    loadMusic(_shared, data, transpose: transpose);

/// A música de uma partitura de `fixtures/src/`. O nome é o do arquivo
/// (`ode`); com `.t<X>` depois (`ode.t-2`, `menor.t5`), o Verovio a transpõe
/// por `X` semitons.
MusicRead musicOfFixture(String name) {
  final match = RegExp(r'^(.+?)\.t(-?\d+)$').firstMatch(name);
  final base = match == null ? name : match.group(1)!;
  final text = File('$musicFixtures/src/$base.musicxml').readAsStringSync();
  return musicOfText(text, transpose: match?.group(2));
}

/// Um MEI mínimo com um compasso de [meter] e as partes que o teste pede: o
/// Verovio o lê como qualquer outra partitura.
String minimalMei({
  String measures = '',
  String meter = '<meterSig count="4" unit="4"/>',
  String keySig = '<keySig sig="0"/>',
}) =>
    '''
<mei xmlns="http://www.music-encoding.org/ns/mei"><music><body><mdiv><score>
<scoreDef><staffGrp><staffDef n="1" lines="5" clef.shape="G" clef.line="2">$keySig$meter</staffDef></staffGrp></scoreDef>
<section>$measures</section>
</score></mdiv></body></music></mei>
''';

/// O Verovio com a partitura de `fixtures/src/` carregada (com `.t<X>` depois do
/// nome, transposta), para quem lê dele mais do que o `readMusic` (por exemplo
/// `musicNoteIds` e `musicSnapshotOf`).
MusicVerovio musicVerovioOfFixture(String name) {
  musicOfFixture(name);
  return ToolkitMusicVerovio(_shared);
}
