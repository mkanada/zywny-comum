// Abre o Verovio de verdade para os testes da leitura (a `libverovio.so` e os dados do
// bridge). Sem Flutter: só os bindings `package:verovio`.
import 'dart:io';

import 'package:verovio/verovio.dart';
import 'package:zywny_comum/render/verovio_paths.dart';

export 'package:verovio/verovio.dart' show VerovioToolkit;

/// Abre o Verovio; lança se faltar a lib ou os dados.
VerovioToolkit openVerovioToolkit() {
  final resource = _findResource();
  if (resource == null) throw StateError('sem dados do Verovio');
  final library = _findLibrary();
  return VerovioToolkit.withResourcePath(resource, libraryPath: library);
}

/// A `libverovio.so`: `VEROVIO_LIBRARY_PATH`, o build do bridge ou o nome
/// puro (o próprio binding procura no cwd e no pacote). `null` = tenta sem
/// caminho explícito.
String? _findLibrary() {
  final env = Platform.environment['VEROVIO_LIBRARY_PATH'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  final bridge = '${verovioBridgeDir()}/verovio/bindings/dart/libverovio.so';
  if (File(bridge).existsSync()) return File(bridge).absolute.path;
  return null;
}

/// Os dados do Verovio (a pasta com o Bravura etc.): `VEROVIO_RESOURCE_PATH`
/// ou o checkout do bridge. `null` = indisponível.
String? _findResource() {
  final env = Platform.environment['VEROVIO_RESOURCE_PATH'];
  if (env != null && env.isNotEmpty && Directory(env).existsSync()) {
    return Directory(env).absolute.path;
  }
  final bridge = '${verovioBridgeDir()}/verovio/data';
  if (Directory(bridge).existsSync()) {
    return Directory(bridge).absolute.path;
  }
  return null;
}
