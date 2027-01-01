// A passada de uma etapa da música é limpa? (LP24, "Passada limpa"): nenhuma volta,
// nenhum erro e, no tempo real, o andamento da etapa. Dart puro, sem Flutter: a
// rotina (TC05, `lib/rotina/`) usa a mesma regra para as etapas que o professor
// manda. `music_source.dart` reexporta `musicItemPassClean`.

import '../course/exercise/score_round.dart';

import 'package:zywny_comum/leitura/music_track/music_item.dart';

/// A passada [result] da etapa [stage] é limpa: nenhuma volta, nenhum erro e, no
/// tempo real, no andamento da etapa (ver o arquivo).
bool musicItemPassClean(RoundResult result, MusicStage stage) =>
    musicPassFault(result, stage) == null;

/// O que tira a limpeza da passada, ou `null` se ela é limpa.
MusicPassFault? musicPassFault(RoundResult result, MusicStage stage) {
  if (result.rewinds.isNotEmpty) return MusicPassFault.rewind;
  final errors = result.errors;
  if (errors != null ? errors > 0 : result.hits < result.total) {
    return MusicPassFault.errors;
  }
  final speed = stage.speed;
  if (speed != null && result.speed + 1e-6 < speed) {
    return MusicPassFault.slow;
  }
  return null;
}

/// As três causas que tiram a limpeza de uma passada.
enum MusicPassFault { rewind, errors, slow }
