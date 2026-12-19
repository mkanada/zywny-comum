// EX22 — as melhorias de repertório que são só conta (Dart puro, sem Flutter):
// os passos de `hand: sequence`, as partes da prática acumulativa, a cortina e a linha "Para a próxima" (o pior
// compasso e o andamento em que ele saiu limpo numa parte). O validador de
// linha de comando pode importar este arquivo.
import 'package:zywny_comum/practice/hand.dart';

/// Os passos de `hand: sequence` (EX22, Pike 16 e Valerio): esquerda, depois
/// direita, depois as duas juntas a 80% do andamento. Só o último passo é a
/// rodada; os outros dois precisam passar em `accuracy` para liberar o seguinte.
const kHandSequence = [
  (hand: Hand.esquerda, speed: 1.0),
  (hand: Hand.direita, speed: 1.0),
  (hand: Hand.ambas, speed: 0.8),
];

/// Uma parte da prática acumulativa (EX22): os compassos [from]..[to] (base 1,
/// inclusivos). Com [untilNext], a parte acaba no primeiro ataque do compasso
/// seguinte (o tempo forte), e não no fim de [to]: é o que deixa o aluno
/// atravessar a barra de compasso sem parar (Pike 27).
typedef PracticePart = ({int from, int to, bool untilNext});

/// As partes de `practice: cumulative` sobre [count] compassos a partir do
/// compasso [first] (base 1): primeiro cada compasso sozinho até o tempo forte
/// do seguinte (o último vai até o fim), depois cada dois compassos do mesmo
/// jeito, e por fim a passagem toda. Com um compasso só, é uma parte; com dois,
/// a etapa de dois compassos já é a passagem toda, e ela não se repete.
List<PracticePart> cumulativeParts({required int first, required int count}) {
  if (count < 1) return const [];
  final last = first + count - 1;
  return [
    for (var m = first; m <= last; m++) (from: m, to: m, untilNext: m < last),
    for (var m = first; m < last; m++)
      (from: m, to: m + 1, untilNext: m + 1 < last),
    if (count > 2) (from: first, to: last, untilNext: false),
  ];
}

/// O passo [step] limitado a 0..[count]-1 (um passo fora da cadeia cai no
/// vizinho, e não lança).
int clampStep(int step, int count) =>
    step < 0 ? 0 : (step >= count ? count - 1 : step);

/// Os compassos cobertos pela cortina (EX22) no instante [ms]. Os que já
/// passaram (antes de [current], base 0) somem. O seguinte ao atual fica
/// coberto até o começo do último tempo do atual ([lastBeatMs], o instante de
/// cada compasso, base 0): é o que força o olhar adiante. [count] são os
/// compassos da partitura.
Set<int> curtainCovered({
  required int current,
  required double ms,
  required List<double> lastBeatMs,
  required int count,
}) {
  final covered = {for (var i = 0; i < current && i < count; i++) i};
  final next = current + 1;
  if (next < count && current < lastBeatMs.length && ms < lastBeatMs[current]) {
    covered.add(next);
  }
  return covered;
}

/// Uma rodada de uma parte da prática acumulativa (EX22): os compassos que ela
/// tocou ([from]..[to], base 1, inclusivos), o andamento em bpm (`null` se a
/// rodada não tinha andamento) e os erros de cada compasso (a ocorrência, base
/// 0, como `RoundResult.measureErrors`).
typedef CumulativeRun = ({int from, int to, int? tempo, Map<int, int> errors});

/// O compasso com mais erros (a ocorrência, base 0), como `worstMeasures` do
/// resumo: quem tem mais erros, e entre os empatados, o primeiro. `null` sem
/// erro nenhum.
int? worstMeasureOf(Map<int, int> errors) {
  int? worst;
  for (final entry in errors.entries) {
    if (entry.value <= 0) continue;
    if (worst == null) {
      worst = entry.key;
      continue;
    }
    final most = errors[worst]!;
    if (entry.value > most || (entry.value == most && entry.key < worst)) {
      worst = entry.key;
    }
  }
  return worst;
}

/// O andamento (bpm) em que o compasso [measure] (ocorrência, base 0) saiu
/// limpo numa parte que o cobriu: o mais alto que não passe de [atMost] (o
/// andamento da passagem que acabou de falhar; `null` aceita qualquer). Um
/// compasso que nenhuma parte cobriu sem erro não tem andamento: `null`.
int? cleanTempoOf(int measure, Iterable<CumulativeRun> runs, {int? atMost}) {
  int? best;
  for (final run in runs) {
    final tempo = run.tempo;
    if (tempo == null) continue;
    if (atMost != null && tempo > atMost) continue;
    // A ocorrência (base 0) conta como o compasso escrito (base 1) mais um,
    // como no resto do resumo: com voltas, os dois números podem não bater.
    if (measure + 1 < run.from || measure + 1 > run.to) continue;
    if ((run.errors[measure] ?? 0) > 0) continue;
    if (best == null || tempo > best) best = tempo;
  }
  return best;
}

/// A linha "Para a próxima" do resumo de uma passagem completa (EX22, Pike 26):
/// o pior compasso ([worstMeasureOf]) e o andamento em que ele saiu limpo numa
/// parte da prática acumulativa, não acima do [tempo] da passagem. `null`
/// quando não há pior compasso, ou quando nenhuma parte o tocou limpo (não
/// houve rodada do reforço daquele compasso).
String? reinforcementStartLine(
  Map<int, int> errors,
  Iterable<CumulativeRun> runs, {
  required int? tempo,
}) {
  // Sem andamento não há o que dizer em ♩ (a passagem em espera).
  if (tempo == null) return null;
  final worst = worstMeasureOf(errors);
  if (worst == null) return null;
  final clean = cleanTempoOf(worst, runs, atMost: tempo);
  if (clean == null) return null;
  return 'Para a próxima: comece a ♩ $clean, o andamento em que o compasso '
      '${worst + 1} saiu limpo';
}
