// As fontes de verdade nos testes do zywny_ui (DS01): os goldens não podem
// depender da rede. Os arquivos de test/fonts/ são os mesmos (mesmo sha256)
// que o google_fonts baixa; cada um é carregado com o nome de família que o
// google_fonts põe no TextStyle (`IBMPlexSans_regular`, `SourceSerif4_600`…).
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _fontes = {
  'IBMPlexSans_regular': 'IBMPlexSans-Regular.ttf',
  'IBMPlexSans_italic': 'IBMPlexSans-Italic.ttf',
  'IBMPlexSans_500': 'IBMPlexSans-Medium.ttf',
  'IBMPlexSans_600': 'IBMPlexSans-SemiBold.ttf',
  'IBMPlexSans_700': 'IBMPlexSans-Bold.ttf',
  'SourceSerif4_regular': 'SourceSerif4-Regular.ttf',
  'SourceSerif4_600': 'SourceSerif4-SemiBold.ttf',
  'SourceSerif4_700': 'SourceSerif4-Bold.ttf',
};

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final MapEntry(key: familia, value: arquivo) in _fontes.entries) {
    await _carregar(familia, File('test/fonts/$arquivo'));
  }
  final material = _materialFonts();
  await _carregar('Roboto', File('${material.path}/Roboto-Regular.ttf'));
  await _carregar(
    'MaterialIcons',
    File('${material.path}/MaterialIcons-Regular.otf'),
  );
  await testMain();
}

/// A pasta das fontes do Material no cache do Flutter.
Directory _materialFonts() {
  final raiz = Platform.environment['FLUTTER_ROOT'];
  if (raiz != null && raiz.isNotEmpty) {
    final pasta = Directory('$raiz/bin/cache/artifacts/material_fonts');
    if (pasta.existsSync()) {
      return pasta;
    }
  }
  // No `flutter test` o executável é
  // `<raiz>/bin/cache/artifacts/engine/linux-x64/flutter_tester`: cinco pastas
  // acima fica `<raiz>/bin`.
  var bin = Directory(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 4; i++) {
    bin = bin.parent;
  }
  final doExecutavel = Directory('${bin.path}/cache/artifacts/material_fonts');
  if (doExecutavel.existsSync()) {
    return doExecutavel;
  }
  final fixa = Directory(
    '/home/mauricio/development_tools/flutter/bin/cache/artifacts/material_fonts',
  );
  if (fixa.existsSync()) {
    return fixa;
  }
  throw StateError('não achei a pasta material_fonts do Flutter');
}

Future<void> _carregar(String familia, File arquivo) async {
  if (!arquivo.existsSync()) {
    throw StateError('falta a fonte ${arquivo.path}');
  }
  final loader = FontLoader(familia)
    ..addFont(Future.value(ByteData.sublistView(arquivo.readAsBytesSync())));
  await loader.load();
}
