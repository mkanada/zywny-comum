// LP06 — as músicas do aluno: a interface da coleção e o que as três
// implementações (pasta, memória e Web) dividem.
//
// O app não traz música nenhuma (LP00, decisões 1 e 11): lê as do aluno.

import 'dart:typed_data';

import 'package:meta/meta.dart';

import 'package:zywny_comum/leitura/music_track/music_hash.dart';

import 'music_shelf.dart';

/// As extensões aceitas (LP00, decisão 9). O `.mxl` é o compactado: quem o
/// lê é o Verovio, o app não abre o zip.
const kMusicExtensions = ['.musicxml', '.xml', '.mxl'];

/// Se [name] é de uma música que a coleção aceita (sem diferenciar maiúscula).
bool isMusicFileName(String name) {
  final lower = name.toLowerCase();
  return kMusicExtensions.any(
    (ext) => lower.length > ext.length && lower.endsWith(ext),
  );
}

/// Recusa um nome que a coleção não guarda: outra extensão ou um caminho (o
/// nome vai para o fim de uma pasta, sem subpasta).
void checkMusicFileName(String name) {
  if (name.contains('/') || name.contains('\\') || !isMusicFileName(name)) {
    throw ArgumentError.value(
      name,
      'name',
      'precisa ser um arquivo de música (${kMusicExtensions.join(', ')}), sem pasta',
    );
  }
}

/// O nome que um arquivo novo leva: o próprio, ou com " (2)", " (3)"… antes
/// da extensão, se [taken] diz que o nome já está ocupado.
String freeMusicName(String name, bool Function(String) taken) {
  if (!taken(name)) return name;
  // O nome já passou por `isMusicFileName`, então tem a extensão no fim.
  final dot = name.lastIndexOf('.');
  final stem = name.substring(0, dot);
  final ext = name.substring(dot);
  for (var n = 2; ; n++) {
    final candidate = '$stem ($n)$ext';
    if (!taken(candidate)) return candidate;
  }
}

/// Uma música da coleção: o nome do arquivo e o resumo do conteúdo.
@immutable
class MusicEntry {
  const MusicEntry({required this.name, required this.hash});

  final String name;

  /// O resumo do conteúdo (`musicHash`); é a identidade da música.
  final String hash;

  /// O nome sem a extensão, para a tela ("Ode à Alegria").
  String get title {
    final lower = name.toLowerCase();
    for (final ext in kMusicExtensions) {
      if (lower.endsWith(ext)) {
        return name.substring(0, name.length - ext.length);
      }
    }
    return name;
  }
}

/// A ordem da coleção: pelo nome, sem diferenciar maiúscula; empate pelo
/// nome exato, para a ordem ser sempre a mesma.
int compareMusicEntries(MusicEntry a, MusicEntry b) {
  final byLower = a.name.toLowerCase().compareTo(b.name.toLowerCase());
  return byLower != 0 ? byLower : a.name.compareTo(b.name);
}

/// As músicas do aluno. A ordem de [list] é pelo nome (sem diferenciar
/// maiúscula e minúscula).
abstract interface class MusicCollection {
  /// Onde as músicas estão, para a tela: o caminho da pasta, ou `null` (a
  /// pasta do app, o navegador, ou nenhuma pasta escolhida ainda).
  String? get place;

  /// O aluno escolhe uma pasta (desktop) em vez de acrescentar arquivos
  /// (Android, Web).
  bool get picksFolder;

  /// Sem pasta escolhida ainda (só faz sentido com [picksFolder]).
  bool get needsFolder;

  Future<List<MusicEntry>> list();

  /// Os bytes de [entry], ou `null` se o arquivo sumiu.
  Future<Uint8List?> bytesOf(MusicEntry entry);

  /// Troca a pasta (só com [picksFolder]).
  Future<void> setFolder(String path);

  /// Acrescenta uma música (só sem [picksFolder]). Nome repetido com conteúdo
  /// diferente ganha " (2)", " (3)"… antes da extensão; conteúdo repetido
  /// (mesmo resumo) não entra de novo.
  Future<void> add(String name, Uint8List bytes);

  /// Tira [entry] (só sem [picksFolder]). Do desktop o app nunca apaga nada.
  Future<void> remove(MusicEntry entry);
}

/// Acrescenta [files] à coleção e diz quantas entraram e quantas já estavam
/// (mesmo conteúdo). Para a mensagem da tela ("3 músicas novas, 1 já estava").
///
/// O repetido é conferido pelo resumo, antes de [MusicCollection.add]: assim a
/// conta não depende de como cada coleção trata o repetido por dentro.
///
/// `songs` são todas as de [files], novas e repetidas, uma vez cada, com o título do
/// nome do arquivo (o da partitura só se sabe depois de medir).
Future<({int added, int repeated, List<MusicPick> songs})> addMusicFiles(
  MusicCollection collection,
  List<({String name, Uint8List bytes})> files,
) async {
  final known = {for (final e in await collection.list()) e.hash: e.title};
  final songs = <String, String>{};
  var added = 0;
  var repeated = 0;
  for (final file in files) {
    final hash = musicHash(file.bytes);
    final old = known[hash];
    if (old != null) {
      repeated++;
      songs[hash] = old;
      continue;
    }
    await collection.add(file.name, file.bytes);
    final title = MusicEntry(name: file.name, hash: hash).title;
    known[hash] = title;
    songs[hash] = title;
    added++;
  }
  return (
    added: added,
    repeated: repeated,
    songs: [for (final e in songs.entries) (hash: e.key, title: e.value)],
  );
}

/// Tira da [collection] as músicas de [hashes]. A lista da coleção é lida uma
/// vez (não uma por música). Devolve quantas saíram; o hash que não está mais
/// lá é ignorado.
Future<int> removeMusicByHash(
  MusicCollection collection,
  Set<String> hashes,
) async {
  if (hashes.isEmpty) return 0;
  var removed = 0;
  for (final entry in await collection.list()) {
    if (!hashes.contains(entry.hash)) continue;
    await collection.remove(entry);
    removed++;
  }
  return removed;
}
