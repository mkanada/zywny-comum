import 'dart:math';

import 'package:meta/meta.dart';

import 'rhythm_grooves.dart';

// JZ26 (J15) — as células rítmicas com nome do método: as doze de `c6e` e os
// oito ritmos de `c19a` e `c19b`. Cada uma é um molde de duas mãos? Não: aqui
// são moldes de uma linha só (a mão direita), num compasso de 4/4; as de
// `c6e` (um compasso) se repetem duas vezes para que se possa tocar "de cor"
// em dois compassos, como o método pede. O molde usa a sintaxe do `rhythm`
// (`X` ataque, `A` acento, `-` segura, `.` pausa).
//
// O app sorteia células (`cells:`) e, no modo de cor (`show: name`), mostra só
// o nome antes do fim. A biblioteca é Dart puro, lida também pelo validador do
// curso (sem Flutter).

/// Uma célula rítmica com nome: o molde da mão direita, em dois compassos, e
/// a grade (partes por compasso: 8 colcheias, 12 tercinas de colcheia).
@immutable
class RhythmCell {
  const RhythmCell({
    required this.name,
    required this.label,
    required this.right,
    this.grid = 8,
    this.time = '4/4',
    this.source = '',
    this.idea = '',
  });

  /// O identificador (o valor de `cells:`), sem acento, em minúsculas.
  final String name;

  /// O nome que o aluno lê no modo "de cor" ("Charleston", "Red Garland").
  final String label;

  /// Os dois compassos do molde da mão direita, com `|` entre eles.
  final String right;

  /// Quantos símbolos tem cada compasso do molde.
  final int grid;

  final String time;

  /// A partitura do método de onde vem (e o capítulo).
  final String source;

  /// A ideia do ritmo.
  final String idea;

  /// Os compassos do molde (sem validar as figuras: as pausas longas são
  /// divididas no desenho da partitura).
  List<List<RhythmSymbol>> get rightBars {
    String? problem;
    final bars = parseRhythmMolde(
      right,
      error: (message) {
        problem ??= message;
      },
    );
    if (bars == null) {
      throw StateError('a célula `$name` não lê: $problem');
    }
    if (bars.length != 2) {
      throw StateError('a célula `$name` tem ${bars.length} compassos: são 2');
    }
    for (final bar in bars) {
      if (bar.length != grid) {
        throw StateError(
          'a célula `$name` tem ${bar.length} símbolos e grid $grid',
        );
      }
    }
    return bars;
  }

  @override
  String toString() => 'RhythmCell($name)';
}

/// As doze células de `c6e` (uma por compasso no método, repetidas aqui em
/// dois para a rodada de cor).
const _cellsC6e = <RhythmCell>[
  RhythmCell(
    name: 'c6e-01',
    label: 'Semínimas e colcheias',
    right: 'X - X X X - X - | X - X X X - X -',
    source: 'c6e (J15)',
    idea: 'semínima, duas colcheias, duas semínimas',
  ),
  RhythmCell(
    name: 'c6e-02',
    label: 'Colcheias e semínimas',
    right: 'X X X - X X X - | X X X - X X X -',
    source: 'c6e (J15)',
    idea: 'duas colcheias, semínima, duas colcheias, semínima',
  ),
  RhythmCell(
    name: 'c6e-03',
    label: 'Síncope no começo',
    right: '. X X - . X X - | . X X - . X X -',
    source: 'c6e (J15)',
    idea: 'pausa de colcheia, colcheia, semínima, pausa de colcheia, colcheia, semínima',
  ),
  RhythmCell(
    name: 'c6e-04',
    label: 'Longa e curta',
    right: 'X - - X . . . . | X - - X . . . .',
    source: 'c6e (J15)',
    idea: 'semínima pontuada, colcheia, pausa de dois tempos',
  ),
  RhythmCell(
    name: 'c6e-05',
    label: 'Entrada atrasada',
    right: '. . X X - - X - | . . X X - - X -',
    source: 'c6e (J15)',
    idea: 'pausa de um tempo, colcheia, semínima pontuada e semínima',
  ),
  RhythmCell(
    name: 'c6e-06',
    label: 'Ligada',
    right: 'X X - X X - X - | X X - X X - X -',
    source: 'c6e (J15)',
    idea: 'colcheia, semínima, colcheia, semínima, semínima',
  ),
  RhythmCell(
    name: 'c6e-07',
    label: 'Pausa e entrada',
    right: '. X - X X - . . | . X - X X - . .',
    source: 'c6e (J15)',
    idea: 'pausa de colcheia, semínima, colcheia, semínima e pausa',
  ),
  RhythmCell(
    name: 'c6e-08',
    label: 'Contratempos',
    right: 'X - . X . X . . | X - . X . X . .',
    source: 'c6e (J15)',
    idea: 'semínima e três colcheias nos contratempos',
  ),
  RhythmCell(
    name: 'c6e-09',
    label: 'Pausa e contratempo',
    right: '. X . X X - . . | . X . X X - . .',
    source: 'c6e (J15)',
    idea: 'colcheias no contratempo e semínima',
  ),
  RhythmCell(
    name: 'c6e-10',
    label: 'Tercinas',
    grid: 12,
    right: 'X X X X - - X X X X - - | X X X X - - X X X X - -',
    source: 'c6e (J15)',
    idea: 'tercinas de colcheia e semínimas',
  ),
  RhythmCell(
    name: 'c6e-11',
    label: 'Colcheias e pausa',
    right: 'X X . X . X X - | X X . X . X X -',
    source: 'c6e (J15)',
    idea: 'colcheias, pausas de colcheia, colcheias e semínima',
  ),
  RhythmCell(
    name: 'c6e-12',
    label: 'Preparação',
    right: '. . . . . X X - | . . . . . X X -',
    source: 'c6e (J15)',
    idea: 'pausa de dois tempos e meio, colcheia e semínima',
  ),
];

/// Os oito ritmos de `c19a` (1 a 4) e `c19b` (5 a 8).
const _cellsC19a = <RhythmCell>[
  RhythmCell(
    name: 'charleston',
    label: 'Charleston',
    right: 'X - - X . . . . | X - - X . . . .',
    source: 'c19a (J15)',
    idea: 'Charleston: no 1 e no "2 e"',
  ),
  RhythmCell(
    name: 'charleston-invertido',
    label: 'Charleston invertido',
    right: '. X - - X - . . | . X - - X - . .',
    source: 'c19a (J15)',
    idea: 'Charleston invertido: no "1 e" e no 3',
  ),
  RhythmCell(
    name: 'red-garland',
    label: 'Red Garland',
    right: '. . . X . . . X | . . . X . . . X',
    source: 'c19a (J15)',
    idea: 'no "2 e" e no "4 e", à maneira de Red Garland',
  ),
  RhythmCell(
    name: 'freddie-green',
    label: 'Freddie Green',
    right: 'X - X - X - X - | X - X - X - X -',
    source: 'c19a (J15)',
    idea: 'semínimas leves, à maneira do violão de Freddie Green',
  ),
];

const _cellsC19b = <RhythmCell>[
  RhythmCell(
    name: 'charleston-deslocado',
    label: 'Charleston deslocado',
    right: '. . X - - X . . | . . . . X - - X',
    source: 'c19b (J15)',
    idea: 'Charleston deslocado em dois compassos',
  ),
  RhythmCell(
    name: 'pergunta-e-resposta',
    label: 'Pergunta e resposta',
    right: 'X X . . . . . . | . . . X . X . .',
    source: 'c19b (J15)',
    idea: 'duas colcheias e a resposta no compasso seguinte',
  ),
  RhythmCell(
    name: 'antecipacoes',
    label: 'Antecipações',
    right: '. . . . . . . X | . . . . . . . X',
    source: 'c19b (J15)',
    idea: 'duas antecipações, uma em cada compasso',
  ),
  RhythmCell(
    name: 'longo-e-curto',
    label: 'Longo e curto',
    right: 'X - - - - - . X | . . X - . . . .',
    source: 'c19b (J15)',
    idea: 'nota longa e curta, depois curta depois de pausa',
  ),
];

/// Todas as células, na ordem do método.
const kRhythmCells = <RhythmCell>[..._cellsC6e, ..._cellsC19a, ..._cellsC19b];

/// O nome de cada conjunto que o `cells:` aceita.
const kRhythmCellSets = <String, List<RhythmCell>>{
  'c6e': _cellsC6e,
  'c19': [..._cellsC19a, ..._cellsC19b],
  'c19a': _cellsC19a,
  'c19b': _cellsC19b,
  'all': kRhythmCells,
};

/// Os valores que o `cells:` aceita: os conjuntos e os nomes das células.
List<String> get rhythmCellChoices => [
  ...kRhythmCellSets.keys,
  ...kRhythmCells.map((c) => c.name),
];

/// A célula de [name], ou `null`.
RhythmCell? rhythmCellNamed(String name) {
  for (final cell in kRhythmCells) {
    if (cell.name == name) return cell;
  }
  return null;
}

/// As células de [choice]: um conjunto (`c6e`, `c19`, `all`…) ou uma célula
/// pelo nome; `null` se o valor não existe.
List<RhythmCell>? rhythmCellsFor(String choice) {
  final set = kRhythmCellSets[choice];
  if (set != null) return set;
  final cell = rhythmCellNamed(choice);
  return cell == null ? null : [cell];
}

/// Sorteia [count] células de [pool] sem repetir a anterior (J15). Com uma
/// célula só no conjunto, a sequência a repete.
List<RhythmCell> pickRhythmCells(List<RhythmCell> pool, int count, Random rng) {
  if (pool.isEmpty) {
    throw ArgumentError('o sorteio de células está vazio');
  }
  final out = <RhythmCell>[];
  while (out.length < count) {
    final candidates = pool.length == 1
        ? pool
        : pool.where((c) => c.name != out.lastOrNull?.name).toList();
    out.add(candidates[rng.nextInt(candidates.length)]);
  }
  return out;
}
