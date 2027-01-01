// A tela da explicação da primeira vez (`music_intro.dart`): as explicações que o
// aluno ainda não viu, numa folha só (UX16, N11): uma seção por assunto, com o
// texto e o exemplo na pauta (`ScoreMarkView`, que o aluno toca para ouvir), e um
// "Entendi" no fim. O "já vi" é o registro (`MusicIntroStore`), por chave.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'package:zywny_comum/leitura/course/ui/exercise_deps.dart';
import 'package:zywny_comum/leitura/course/ui/score_mark_view.dart';

import 'package:zywny_comum/leitura/music_track/music_intro.dart';
import 'package:zywny_comum/leitura/music_track/music_intro_store.dart';
import 'package:zywny_comum/leitura/music_track/music_item.dart';

/// Mostra, numa folha só, as explicações de [intros] que o aluno ainda não viu, na
/// ordem da lista, e as marca como vistas antes de abrir (como antes: a que se
/// abriu não volta nesta execução). Sem efeito se já viu todas.
Future<void> showMusicIntroSheet(
  BuildContext context,
  ExerciseDeps deps,
  List<MusicIntro> intros, {
  MusicIntroStore? store,
}) async {
  final registro = store ?? MusicIntroStore();
  final novas = <MusicIntro>[];
  for (final intro in intros) {
    if (!await registro.seen(intro.key)) novas.add(intro);
  }
  if (novas.isEmpty || !context.mounted) return;
  for (final intro in novas) {
    await registro.markSeen(intro.key);
  }
  if (!context.mounted) return;
  SoundEngine? engine;
  try {
    engine = await deps.ensureEngine();
  } on Object {
    engine = null;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (_) => MusicIntroDialog(intros: novas, deps: deps, engine: engine),
  );
}

/// As explicações de uma etapa do [item] (LP24.7, `musicItemIntroKeys`), na ordem:
/// a da camada, a das etapas, a da "notas e duração" (só na etapa `hold`, ND10) e a
/// da volta na hora. Quem abre a etapa e o parabéns as mostram antes da rodada, numa
/// folha só (N11), e só as que o aluno ainda não viu.
Future<void> showMusicItemIntros(
  BuildContext context,
  ExerciseDeps deps,
  MusicItem item, {
  MusicIntroStore? store,
}) => showMusicIntroSheet(context, deps, [
  for (final key in musicItemIntroKeys(item.layer, item.stage))
    ?musicIntroOfKey(key),
], store: store);

/// A folha das explicações [intros]: o título de cada uma, o texto e o exemplo, com
/// um "Entendi" no fim.
class MusicIntroDialog extends StatelessWidget {
  const MusicIntroDialog({
    super.key,
    required this.intros,
    required this.deps,
    this.engine,
  });

  final List<MusicIntro> intros;
  final ExerciseDeps deps;

  /// O som do exemplo (`null`: o exemplo é só para ver).
  final SoundEngine? engine;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Dialog(
      backgroundColor: t.colors.surface,
      insetPadding: EdgeInsets.all(t.space.l),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            t.space.l,
            t.space.l,
            t.space.l,
            t.space.m,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Primeira vez por aqui', style: t.text.captionSmall),
              if (engine != null)
                Padding(
                  padding: EdgeInsets.only(top: t.space.xxs),
                  child: Text(
                    'Toque na partitura para ouvir o exemplo.',
                    style: t.text.captionSmall,
                  ),
                ),
              for (var i = 0; i < intros.length; i++) ...[
                if (i > 0) ...[
                  const ZGap(ZSpace.l),
                  const Divider(),
                  const ZGap(ZSpace.s),
                ] else
                  const ZGap(ZSpace.xs),
                _section(context, intros[i]),
              ],
              const ZGap(ZSpace.m),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Entendi'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Uma seção: o título, o texto e o exemplo.
  Widget _section(BuildContext context, MusicIntro intro) {
    final t = context.zt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(intro.title, style: t.text.title),
        const ZGap(ZSpace.m),
        for (final paragraph in intro.text.split('\n\n'))
          Padding(
            padding: EdgeInsets.only(bottom: t.space.s),
            child: Text(paragraph, style: t.text.body),
          ),
        _example(intro),
      ],
    );
  }

  /// O exemplo na pauta (toque para ouvir, se há som).
  Widget _example(MusicIntro intro) => ScoreMarkView(
    mark: ScoreMark(
      line: 0,
      source: AbcSource(intro.abc),
      clef: intro.bass ? Clef.bass : Clef.treble,
      caption: intro.caption,
    ),
    files: const _NoFiles(),
    clock: deps.clock,
    highlightColor: deps.settings.state.highlightColor,
    haloWidth: deps.settings.state.haloWidth,
    engine: engine,
    renderer: deps.rendererFactory(),
  );
}

/// O exemplo é ABC em linha: nenhum arquivo de curso a ler.
class _NoFiles implements CourseFiles {
  const _NoFiles();

  @override
  String get label => 'explicação';

  @override
  Future<List<String>> list() async => const [];

  @override
  Future<Uint8List> read(String path) =>
      Future.error(ArgumentError('Arquivo ausente: $path'));
}
