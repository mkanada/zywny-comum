// LP06 — a coleção em memória: para os testes das telas e da fonte dos
// passos seguintes (LP08, LP12, LP15). Não grava nada.

import 'dart:typed_data';

import 'music_collection.dart';

import 'package:zywny_comum/leitura/music_track/music_hash.dart';

class MemoryMusicCollection implements MusicCollection {
  /// [files] já está na coleção (sem passar por [add]); com [picksFolder],
  /// [setFolder] só guarda o texto do caminho.
  MemoryMusicCollection({
    this.picksFolder = false,
    Map<String, Uint8List> files = const {},
  }) : _files = Map.of(files);

  @override
  final bool picksFolder;

  final Map<String, Uint8List> _files;
  String? _folder;

  @override
  String? get place => picksFolder ? _folder : null;

  @override
  bool get needsFolder => picksFolder && _folder == null;

  @override
  Future<List<MusicEntry>> list() async {
    final entries = [
      for (final e in _files.entries)
        MusicEntry(name: e.key, hash: musicHash(e.value)),
    ];
    entries.sort(compareMusicEntries);
    return entries;
  }

  @override
  Future<Uint8List?> bytesOf(MusicEntry entry) async => _files[entry.name];

  @override
  Future<void> setFolder(String path) async {
    if (!picksFolder) {
      throw UnsupportedError('esta coleção não escolhe pasta');
    }
    _folder = path;
  }

  @override
  Future<void> add(String name, Uint8List bytes) async {
    if (picksFolder) {
      throw UnsupportedError('esta coleção escolhe pasta, não recebe arquivos');
    }
    checkMusicFileName(name);
    final hash = musicHash(bytes);
    if (_files.values.any((b) => musicHash(b) == hash)) return;
    _files[freeMusicName(name, _files.containsKey)] = bytes;
  }

  @override
  Future<void> remove(MusicEntry entry) async {
    if (picksFolder) {
      throw UnsupportedError(
        'esta coleção escolhe pasta: o app não apaga nada',
      );
    }
    _files.remove(entry.name);
  }
}
