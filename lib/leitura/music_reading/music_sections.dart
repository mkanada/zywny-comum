// LM08: os trechos (T18, decisão 13: "em trechos e depois inteira"). Dart puro,
// sem Flutter. A música grande é cortada em trechos de kMusicSectionMin a
// kMusicSectionMax compassos, nos fins de frase; cada trecho passa pelos filtros
// 2 e 3 sozinho.
//
// Decisões deste passo:
// - fim de frase (decisão 5 do LM00): qualquer um destes basta: é o último
//   compasso; o compasso fecha uma barra de repetição ou a seguinte a abre; o
//   último evento da melodia que começa antes do fim do compasso é uma pausa; ou
//   esse evento é um ataque de pelo menos kMusicPhraseLongNote que acaba no fim
//   do compasso ou depois. "O último evento" vem da linha inteira, não só do
//   compasso (um compasso sem nota da melodia herda o evento de antes).
// - o corte é em índices de compasso, não em milissegundos: não depende do
//   timemap, então a casa (LM03) não o afeta;
// - peça sem compasso não tem trecho (lista vazia);
// - se nenhum fim de frase cai na faixa de corte, corta no maior compasso da
//   faixa; se a sobra do último trecho ficar curta, ela fica (é o que sobra).
import 'music_limits.dart';
import 'music_parts.dart';
import 'music_piece.dart';

/// Um trecho: do compasso [first] ao [last] (índices, os dois inclusive).
class MusicSection {
  const MusicSection(this.first, this.last);

  /// Índice (base 0) do primeiro compasso do trecho.
  final int first;

  /// Índice do último compasso do trecho (inclusive).
  final int last;

  /// Quantos compassos o trecho tem.
  int get length => last - first + 1;

  /// Se o evento (pelo onset) cai dentro do trecho.
  bool contains(MusicPiece piece, double onset) =>
      onset >= piece.measures[first].start && onset < piece.measures[last].end;
}

/// Se a frase acaba no fim do compasso [m] (índice). Ver as decisões do arquivo.
bool musicPhraseEndsAt(MusicPiece piece, MusicParts parts, int m) {
  final measures = piece.measures;
  if (m == measures.length - 1) return true;
  if (measures[m].repeatEnd || measures[m + 1].repeatStart) return true;
  final end = measures[m].end;
  final last = _lastEventStartingBefore(parts.melody, end);
  if (last == null) return false;
  if (last.rest) return true;
  return last.attack &&
      last.length >= kMusicPhraseLongNote &&
      last.end >= end - kMusicTimeTolerance;
}

/// O último evento da melodia que começa antes de [time] (os eventos vêm em
/// ordem de tempo); null se nenhum começa antes.
MusicEvent? _lastEventStartingBefore(List<MusicEvent> events, double time) {
  MusicEvent? found;
  for (final event in events) {
    if (event.onset >= time - kMusicTimeTolerance) break;
    found = event;
  }
  return found;
}

/// Os trechos da peça, em ordem, cobrindo todos os compassos.
List<MusicSection> musicSections(MusicPiece piece, MusicParts parts) {
  final n = piece.measures.length;
  if (n == 0) return const [];
  if (n <= kMusicSectionMax) return [MusicSection(0, n - 1)];
  final sections = <MusicSection>[];
  var start = 0;
  while (start < n) {
    if (n - start <= kMusicSectionMax) {
      sections.add(MusicSection(start, n - 1));
      break;
    }
    final end = _sectionEnd(piece, parts, start);
    sections.add(MusicSection(start, end));
    start = end + 1;
  }
  return sections;
}

/// O último compasso do trecho que começa em [start]: o maior fim de frase na
/// faixa que não deixa sobra curta; se nenhum serve, o maior fim de frase; sem
/// fim de frase, o último compasso da faixa.
int _sectionEnd(MusicPiece piece, MusicParts parts, int start) {
  final n = piece.measures.length;
  final first = start + kMusicSectionMin - 1;
  final last = start + kMusicSectionMax - 1;
  int? longest;
  int? fitting;
  for (var m = first; m <= last; m++) {
    if (!musicPhraseEndsAt(piece, parts, m)) continue;
    longest = m;
    final rest = n - 1 - m;
    if (rest == 0 || rest >= kMusicSectionMin) fitting = m;
  }
  return fitting ?? longest ?? last;
}
