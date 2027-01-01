// Uma coleção de "Músicas" (o professor organiza a lista em coleções): quais músicas ela
// tem e com que nome cada uma aparece nela. A lista (`MusicCollectionCubit`) só a mostra;
// quem a guarda e a muda é o app do professor, pelo `MusicOrganizer`.
//
// A coleção guarda o título de cada música porque o arquivo pode não estar neste aparelho
// (as coleções vêm da conta, os arquivos não): a linha então diz que falta o arquivo.
import 'package:equatable/equatable.dart';

/// Uma música para pôr numa coleção: o resumo do conteúdo e o título dela.
typedef MusicPick = ({String hash, String title});

/// Uma música dentro de uma coleção.
class MusicShelfSong extends Equatable {
  const MusicShelfSong({required this.title, this.name});

  /// O título da partitura, guardado para quando o arquivo não está no aparelho.
  final String title;

  /// O nome dela só nesta coleção; `null` é o título.
  final String? name;

  @override
  List<Object?> get props => [title, name];
}

/// Uma coleção aberta na lista.
class MusicShelf extends Equatable {
  const MusicShelf({required this.id, required this.name, required this.songs});

  final String id;
  final String name;

  /// As músicas, pelo resumo do conteúdo (`musicHash`).
  final Map<String, MusicShelfSong> songs;

  @override
  List<Object?> get props => [id, name, songs];
}
