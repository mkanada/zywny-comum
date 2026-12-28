import 'chord_degree.dart';
import 'scale.dart';

// O dedilhado das escalas (EX06 e ES01) e dos arpejos do `play-pattern`.
//
// **Escalas:** a maior, a menor harmônica e a menor melódica têm dedilhado nos
// 12 tons, nas duas mãos, em qualquer número de oitavas. Cada caso é um ciclo
// de 7 dedos (um por grau, da tônica em diante), mais o dedo da primeira nota e
// o do topo. A tabela é pela **tecla** da tônica: fá♯ e sol♭ maior são o mesmo
// dedilhado.
//
// De onde vêm os ciclos:
//  - **lidos num livro:** Pike, *How to Play Piano* (dó e sol maior, lá e ré
//    menor harmônica, numa oitava; exemplos 121, 124 e 125) e o Hanon nº 39
//    escaneado, conferido só em dó, fá, sol♭, si maior e mi♭ menor (H01);
//  - **do padrão** (o dedilhado escolar de escalas, não lido em livro aqui):
//    todo o resto, marcado com `[padrão]` na tabela. A conferência no teclado é
//    o ES09.
//
// Os ciclos partem dos do Hanon (`hanon_scales.dart`, no app) com correções em
// quatro casos, em que o polegar caía em tecla preta (ES00, fato 6).
//
// Regras que a tabela cumpre (testadas em `fingering_test.dart`): o polegar
// nunca numa tecla preta, nunca o mesmo dedo em duas notas seguidas, o 5 só nas
// pontas e, na troca de posição, o polegar passa por baixo e o 3 ou o 4 cruzam
// por cima.
//
// **Cromática, blues e diminuta** (ES08) ficam à parte de [scaleFingering]
// ([chromaticFingering] e [colorScaleFingering]), para o `play-pattern` dos
// cursos não passar a escrever esses dedos. A cromática é por regra; o blues e
// a diminuta (tom e semitom) são a tabela padrão **não conferida no teclado**.
// Nelas as regras de passagem não são todas as de cima: há dedo que salta outro
// (a 3ª menor do blues, a preta seguida de branca na cromática) e, no blues e
// na diminuta, o 2 também cruza por cima do polegar.
//
// **Arpejos:** só o que Pike traz (exemplos 126 e 127), pela família de tônica.
// Fora dela, noutra qualidade de acorde ou com a esquerda em mais de uma oitava
// não há dedilhado: o `pattern_score` não escreve nada.

/// O dedilhado de uma mão num tom: o [cycle] (o dedo de cada grau, da tônica em
/// diante, que se repete a cada oitava), e os dedos da primeira nota e do topo
/// quando não são o da tônica do ciclo.
class _Cycle {
  const _Cycle(this.cycle, {this.first, this.top});

  final List<int> cycle;
  final int? first;
  final int? top;

  /// Os dedos da tônica até a tônica [octaves] oitavas acima (o ciclo tem um
  /// dedo por nota da escala: 7, 6 no blues, 8 na diminuta).
  List<int> fingers(int octaves) {
    final last = cycle.length * octaves;
    return [
      first ?? cycle[0],
      for (var i = 1; i < last; i++) cycle[i % cycle.length],
      top ?? cycle[0],
    ];
  }
}

// Mão direita. O nome do ciclo é o primeiro tom que o usa.

/// 1 2 3 1 2 3 4, com o 5 no topo.
const _rC = _Cycle([1, 2, 3, 1, 2, 3, 4], top: 5);

/// 1 2 3 4 1 2 3, com o 4 no topo.
const _rF = _Cycle([1, 2, 3, 4, 1, 2, 3], top: 4);
const _rBb = _Cycle([4, 1, 2, 3, 1, 2, 3]);
const _rEb = _Cycle([3, 1, 2, 3, 4, 1, 2]);
const _rAb = _Cycle([3, 4, 1, 2, 3, 1, 2]);
const _rDb = _Cycle([2, 3, 1, 2, 3, 4, 1]);
const _rGb = _Cycle([2, 3, 4, 1, 2, 3, 1]);

// Mão esquerda.

/// 5, depois 4 3 2 1 3 2 1.
const _lC = _Cycle([1, 4, 3, 2, 1, 3, 2], first: 5);

/// 4, depois 3 2 1 4 3 2 1.
const _lB = _Cycle([1, 3, 2, 1, 4, 3, 2], first: 4);
const _lGb = _Cycle([4, 3, 2, 1, 3, 2, 1]);

/// 3 2 1 4 3 2 1: os tons de bemol.
const _lFlats = _Cycle([3, 2, 1, 4, 3, 2, 1]);

/// Sol♯ menor melódica descendo (o fá♯ não leva o polegar).
const _lGsDown = _Cycle([3, 2, 1, 3, 2, 1, 4]);
const _lBbm = _Cycle([2, 1, 3, 2, 1, 4, 3]);
const _lEbm = _Cycle([2, 1, 4, 3, 2, 1, 3]);

typedef _Hands = ({_Cycle right, _Cycle left});

/// Escala maior, pela classe de altura da tônica (dó = 0).
const Map<int, _Hands> _major = {
  0: (right: _rC, left: _lC), // dó: Pike; Hanon
  7: (right: _rC, left: _lC), // sol: Pike
  2: (right: _rC, left: _lC), // ré [padrão]
  9: (right: _rC, left: _lC), // lá [padrão]
  4: (right: _rC, left: _lC), // mi [padrão]
  11: (right: _rC, left: _lB), // si: Hanon
  5: (right: _rF, left: _lC), // fá: Hanon (o topo com 4 é [padrão])
  10: (right: _rBb, left: _lFlats), // si♭ [padrão]
  3: (right: _rEb, left: _lFlats), // mi♭ [padrão]
  8: (right: _rAb, left: _lFlats), // lá♭ [padrão]
  1: (right: _rDb, left: _lFlats), // ré♭ [padrão]
  6: (right: _rGb, left: _lGb), // sol♭: Hanon
};

/// Escala menor harmônica.
const Map<int, _Hands> _harmonicMinor = {
  9: (right: _rC, left: _lC), // lá: Pike
  2: (right: _rC, left: _lC), // ré: Pike
  4: (right: _rC, left: _lC), // mi [padrão]
  11: (right: _rC, left: _lB), // si [padrão]
  7: (right: _rC, left: _lC), // sol [padrão]
  0: (right: _rC, left: _lC), // dó [padrão]
  5: (right: _rF, left: _lC), // fá [padrão]
  6: (right: _rAb, left: _lGb), // fá♯ [padrão]
  1: (right: _rAb, left: _lFlats), // dó♯ [padrão]
  8: (right: _rAb, left: _lFlats), // sol♯ [padrão]
  10: (right: _rBb, left: _lBbm), // si♭ [padrão; esquerda corrigida]
  3: (right: _rEb, left: _lEbm), // mi♭: Hanon
};

/// Menor melódica subindo (6ª e 7ª elevadas). Onde difere da harmônica: a
/// direita de fá♯ e de dó♯ (o polegar cairia no ré♯ e no lá♯).
final Map<int, _Hands> _melodicUp = {
  ..._harmonicMinor, // [padrão], salvo o mi♭ (Hanon)
  6: (right: _rDb, left: _lGb), // fá♯ [padrão; direita corrigida]
  1: (right: _rDb, left: _lFlats), // dó♯ [padrão; direita corrigida]
};

/// Menor melódica descendo (as notas da natural). Onde difere da harmônica: a
/// esquerda de sol♯ (o polegar cairia no fá♯).
final Map<int, _Hands> _melodicDown = {
  ..._harmonicMinor, // [padrão], salvo o mi♭ (Hanon)
  8: (right: _rAb, left: _lGsDown), // sol♯ [padrão; esquerda corrigida]
};

// Blues (1 ♭3 4 ♭5 5 ♭7), pela classe de altura da tônica. **Não conferido no
// teclado** (ES09).

/// 1 2 3 4 1 3, com o 4 no topo (dó, ré, lá e mi).
const _rBlues = _Cycle([1, 2, 3, 4, 1, 3], top: 4);
const _rBluesF = _Cycle([1, 2, 3, 4, 1, 2], top: 3);
const _rBluesG = _Cycle([1, 3, 1, 2, 3, 4], top: 5);

/// 5, depois 4 3 2 1 2 1: os seis tons têm a tônica e a 5ª em tecla branca.
const _lBlues = _Cycle([1, 4, 3, 2, 1, 2], first: 5);

const Map<int, _Hands> _blues = {
  0: (right: _rBlues, left: _lBlues), // dó
  5: (right: _rBluesF, left: _lBlues), // fá
  7: (right: _rBluesG, left: _lBlues), // sol
  2: (right: _rBlues, left: _lBlues), // ré
  9: (right: _rBlues, left: _lBlues), // lá
  4: (right: _rBlues, left: _lBlues), // mi
};

// Diminuta de tom e semitom (8 notas), só em dó, ré♭ e ré (as três que há).
// **Não conferida no teclado** (ES09).

/// 1 2 3 1 2 3 1 2 (dó e ré).
const _rDim = _Cycle([1, 2, 3, 1, 2, 3, 1, 2], top: 3);
const _lDim = _Cycle([1, 3, 2, 1, 3, 2, 1, 2], first: 4);

/// Ré♭: o polegar no fá♭ (tecla mi), no lá e no dó.
const _rDimDb = _Cycle([2, 3, 1, 2, 1, 2, 3, 1]);
const _lDimDb = _Cycle([3, 2, 1, 3, 2, 1, 2, 1]);

const Map<int, _Hands> _diminishedWholeHalf = {
  0: (right: _rDim, left: _lDim), // dó
  1: (right: _rDimDb, left: _lDimDb), // ré♭
  2: (right: _rDim, left: _lDim), // ré
};

/// Teclas pretas, pela classe de altura.
const _blackKeys = {1, 3, 6, 8, 10};

/// O dedo de cada nota da cromática de [octaves] oitavas a partir da tônica de
/// [key], da tônica ao topo (13 notas em uma oitava, 25 em duas), por regra: 3
/// nas teclas pretas; nas brancas, 1, salvo o 2 em dó e fá na direita e em mi e
/// si na esquerda. A descida usa os mesmos dedos, de trás para a frente.
List<int> chromaticFingering(
  KeySpec key, {
  required bool right,
  required int octaves,
}) {
  final seconds = right ? const {0, 5} : const {4, 11};
  return [
    for (var i = 0; i <= 12 * octaves; i++)
      if (_blackKeys.contains((key.tonic + i) % 12))
        3
      else
        seconds.contains((key.tonic + i) % 12) ? 2 : 1,
  ];
}

/// O dedilhado do blues e da diminuta de tom e semitom, como [scaleFingering]
/// (da tônica ao topo; a descida usa os mesmos). **Não conferido no teclado.**
/// `null` sem tabela: outra escala, blues fora de dó, fá, sol, ré, lá e mi,
/// diminuta fora de dó, ré♭ e ré, ou menos de uma oitava.
List<int>? colorScaleFingering(
  ScaleKind kind,
  KeySpec key, {
  required bool right,
  required int octaves,
}) {
  final table = switch (kind) {
    ScaleKind.blues => _blues,
    ScaleKind.diminishedWh => _diminishedWholeHalf,
    _ => null,
  };
  final hands = table?[key.tonic];
  if (hands == null || octaves < 1) return null;
  return (right ? hands.right : hands.left).fingers(octaves);
}

/// Tônicas da família do dó maior, para os arpejos.
const _arpeggioFamily = {'C', 'G', 'D', 'A', 'E', 'B'};

/// Arpejo de tríade, mão direita: 1 2 3 em cada oitava e o 5 no topo (Pike,
/// exemplo 126: 1 2 3 1 2 3 5).
const _rightArpeggioOctave = [1, 2, 3];

/// Arpejo de tríade, mão esquerda, uma oitava: 5 3 2 1.
const _leftArpeggio = [5, 3, 2, 1];

/// O dedo de cada nota de uma escala de [kind] de [octaves] oitavas, na mão
/// direita ([right]) ou na esquerda. `null` quando não há dedilhado: só a maior,
/// a menor harmônica e a menor melódica têm (e [octaves] ao menos 1).
///
/// A lista vem sempre **da tônica para o topo** (8 notas em uma oitava, 15 em
/// duas), mesmo com [descending]: quem desce a lê de trás para a frente.
///
/// [descending] pede os dedos da **descida**, que só mudam na menor melódica:
/// ela desce com as notas da natural, e o dedilhado é o dessas notas. Sem ele, a
/// lista é a da subida (na melódica, com a 6ª e a 7ª elevadas; quem desce com as
/// mesmas notas, como no jazz, usa essa mesma lista).
///
/// Numa escala que sobe e desce, o topo soa uma vez só e leva o dedo da lista
/// da **descida** (na direita de fá♯ e dó♯ menor melódica ele é 3, e na subida
/// sozinha é 2; nos outros casos as duas listas concordam).
List<int>? scaleFingering(
  ScaleKind kind,
  KeySpec key, {
  required bool right,
  required int octaves,
  bool descending = false,
}) {
  final table = switch (kind) {
    ScaleKind.major => _major,
    ScaleKind.harmonicMinor => _harmonicMinor,
    ScaleKind.melodicMinor => descending ? _melodicDown : _melodicUp,
    _ => null,
  };
  final hands = table?[key.tonic];
  if (hands == null || octaves < 1) return null;
  return (right ? hands.right : hands.left).fingers(octaves);
}

/// O dedilhado de um arpejo de tríade de [octaves] oitavas, na mão direita ou
/// na esquerda. O mesmo serve à tríade maior e à menor (a 3ª muda de altura,
/// não de dedo; Pike só traz o maior, então o menor é o mesmo padrão, não
/// conferido no livro). O arpejo tem uma nota a mais que as oitavas (o topo).
/// `null` sem tabela: tônica fora da família, ou mão esquerda em mais de uma
/// oitava.
List<int>? arpeggioFingering(
  KeySpec key, {
  required bool right,
  required int octaves,
}) {
  if (!_arpeggioFamily.contains(key.spelling)) return null;
  if (!right) return octaves == 1 ? _leftArpeggio : null;
  return [for (var n = 0; n < octaves; n++) ..._rightArpeggioOctave, 5];
}
