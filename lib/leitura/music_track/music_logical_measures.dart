// LP04: a numeração dos compassos da rodada (T18, trilha "Leitura pela música").
// Fica fora de `lib/music_reading/` porque lê o documento renderizado (o
// `ScoreTimeline` do score_bridge, que puxa `dart:ui`); o medidor só recebe o
// resultado, um mapa de id de compasso para número.
//
// Decisões:
// - a numeração é a do `TrailPath` (J01, zywny-comum) sobre o documento que a
//   rodada desenha: a mesma conta que `exerciseRange` e a prática acumulativa
//   (EX22) já usam. Não há regra de anacruse nem de casa aqui: o `TrailPath`
//   cola o compasso incompleto no vizinho e descarta as casas que não são a
//   última, e o número sai dele;
// - o compasso se liga ao número pelo `id` dele na cena (o mesmo que o
//   `MusicMeasure.id` guarda, vindo do Verovio). Um compasso que o `TrailPath`
//   descarta (casa de uma passagem) não aparece no mapa;
// - o número é base 1, como o `MeasureRange` da rodada.
import 'dart:convert';

import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/trail/trail_path.dart';

/// O número lógico (base 1) de cada compasso da cena, pelo `id` dele. Só entram
/// os compassos que o caminho sem repetições usa.
Map<String, int> logicalMeasureNumbers(ScoreTimeline timeline) {
  final numbers = <String, int>{};
  final path = TrailPath.fromTimeline(timeline);
  for (final logical in path.logical) {
    for (final occurrence in logical.measures) {
      final id = timeline.measures[occurrence.occurrence].id;
      numbers.putIfAbsent(id, () => logical.number);
    }
  }
  return numbers;
}

/// O mesmo número, a partir do retrato do Verovio (o JSON do bridge, `vsb-json`:
/// a cena e o timemap que o desenho também leva), sem renderizar de novo. A
/// numeração não depende da página (os ids, o timemap e as casas são os mesmos),
/// então sai igual à de [logicalMeasureNumbers] sobre o documento desenhado
/// (conferido nos hinos, 80 de 80 iguais). É o que a medida usa: um desenho a
/// menos por música.
Map<String, int> logicalMeasureNumbersOfBridge(String bridge) =>
    logicalMeasureNumbers(
      ScoreTimeline(VsbDocument.fromBytes(utf8.encode(bridge))),
    );
