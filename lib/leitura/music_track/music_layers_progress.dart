// A conta das camadas feitas da leitura pela música: quantas o aluno fechou desde a
// última comemoração e de quantas em quantas ela vem. No aprendizado é o
// `SightProgress` da trilha `SightTrack.music`, que serve também aos outros treinos;
// aqui fica só o que esta trilha usa (`clean`, `need`, `afterLayer`).

import 'package:shared_preferences/shared_preferences.dart';
import 'package:zywny_bloc/zywny_bloc.dart';

/// De quantas em quantas camadas feitas vem a comemoração.
const kMusicLayersToCelebrate = 3;

/// As camadas feitas desde a última comemoração.
class MusicLayersProgress extends Equatable {
  const MusicLayersProgress({
    this.clean = 0,
    this.need = kMusicLayersToCelebrate,
  });

  /// Quantas camadas foram feitas na conta de agora.
  final int clean;

  /// Quantas levam à comemoração.
  final int need;

  /// Mais uma camada feita: ao chegar a [need], a comemoração, e a conta recomeça.
  ({MusicLayersProgress progress, bool milestone}) afterLayer() {
    final next = clean + 1;
    return next < need
        ? (
            progress: MusicLayersProgress(clean: next, need: need),
            milestone: false,
          )
        : (progress: MusicLayersProgress(need: need), milestone: true);
  }

  @override
  List<Object?> get props => [clean, need];
}

/// Guarda a conta no aparelho. Sem armazenamento, ela começa do zero a cada vez:
/// a comemoração atrasa, mas a etapa feita (`MusicTrackStore`) não se perde.
class MusicLayersStore {
  MusicLayersStore({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const key = 'music_layers_clean';

  final SharedPreferencesAsync _prefs;

  Future<MusicLayersProgress> load() async {
    try {
      final clean = await _prefs.getInt(key) ?? 0;
      return MusicLayersProgress(
        clean: clean.clamp(0, kMusicLayersToCelebrate - 1),
      );
    } on Object {
      return const MusicLayersProgress();
    }
  }

  Future<void> save(MusicLayersProgress progress) async {
    try {
      await _prefs.setInt(key, progress.clean);
    } on Object {
      // Sem gravar, vale só nesta execução.
    }
  }
}
