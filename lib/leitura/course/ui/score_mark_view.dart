// I05 — `zywny-score`: partitura pequena com toque para ouvir.
//
// Renderiza os bytes do I02 com `lessonScoreLayout(largura)`, mostra com o
// `ScoreView` do `score_bridge`, `highlight` pinta as notas daquelas alturas
// (cor de destaque das configurações) e a legenda vai embaixo. Toque = ouvir
// do começo (o sintetizador do app, mesmo caminho do "ouvir o trecho", U03:
// `ScoreAudioScheduler` com o `PerformanceTrack`); tocar de novo para.
// Respeita a saída de som escolhida: quem chama resolve o `SoundEngine`
// (app ou teclado MIDI) a partir de `SettingsCubit` e passa pronto.
//
// BL23: o que a partitura desenha e se está tocando é do `ScoreMarkCubit`
// (`score_mark_cubit.dart`), criado com uma `key` pela marca, a largura e a cor
// de destaque: quando uma delas muda, a partitura é renderizada de novo.

import 'dart:async';

import 'package:zywny_comum/render/score_size_log.dart';

import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';

import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'package:zywny_comum/render/score_renderer.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';

import 'package:zywny_comum/leitura/course/ui/course_chrome.dart';

import 'score_mark_cubit.dart';

/// Só repassa ao [ScoreMarkCubit] a mudança da largura ou da cor de destaque
/// (no `didUpdateWidget`, fora do `build`). Não guarda estado nem objeto de
/// framework: é o único `StatefulWidget` da partitura, e só pede a renderização.
class _ScoreRenderSync extends StatefulWidget {
  const _ScoreRenderSync({
    required this.widthPx,
    required this.highlightColor,
    required this.child,
  });

  final double widthPx;
  final Color highlightColor;
  final Widget child;

  @override
  State<_ScoreRenderSync> createState() => _ScoreRenderSyncState();
}

class _ScoreRenderSyncState extends State<_ScoreRenderSync> {
  @override
  void didUpdateWidget(_ScoreRenderSync old) {
    super.didUpdateWidget(old);
    if (old.widthPx == widget.widthPx &&
        old.highlightColor == widget.highlightColor) {
      return;
    }
    unawaited(
      context.read<ScoreMarkCubit>().renderizar(
        widget.widthPx,
        widget.highlightColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Partitura pequena de uma marca `zywny-score`.
class ScoreMarkView extends StatelessWidget {
  const ScoreMarkView({
    super.key,
    required this.mark,
    required this.files,
    required this.highlightColor,
    required this.clock,
    this.haloWidth = 1.0,
    this.engine,
    this.renderer,
    this.widthPx,
  });

  final ScoreMark mark;
  final CourseFiles files;

  /// O relógio do app (CT05b), repassado ao cubit da partitura.
  final AppClock clock;

  /// Cor de destaque das configurações (`SettingsState.highlightColor`).
  final Color highlightColor;

  /// Brilho em volta da nota (`SettingsState.haloWidth`); `0` desliga.
  final double haloWidth;

  /// Motor já resolvido para a saída escolhida (`SettingsState.output`); `null`
  /// mostra a partitura muda (o toque não faz nada).
  final SoundEngine? engine;

  /// Para teste: renderizador falso em vez do Verovio real.
  final ScoreRenderer? renderer;

  /// Para teste: largura em pixels do dispositivo (sem ela, a da caixa).
  final double? widthPx;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.space.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) =>
                _box(context, constraints.maxWidth),
          ),
          if (mark.caption != null && mark.caption!.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: t.space.xs),
              child: Text(
                mark.caption!,
                textAlign: TextAlign.center,
                style: t.text.caption,
              ),
            ),
        ],
      ),
    );
  }

  /// A caixa da partitura: o espaço reservado enquanto carrega, o aviso se não
  /// deu, e a partitura (com o toque que liga e para o som). Um Cubit por marca;
  /// outra largura ou cor pede outra renderização ao mesmo Cubit, que mantém a
  /// partitura anterior à vista até a nova ficar pronta.
  Widget _box(BuildContext context, double maxWidth) {
    final finite = maxWidth.isFinite;
    final widthPx =
        this.widthPx ?? lessonScorePaperPx(context, finite ? maxWidth : 640);
    return BlocProvider(
      key: ValueKey<Object>(mark),
      create: (_) => ScoreMarkCubit(
        mark: mark,
        files: files,
        clock: clock,
        renderer: renderer,
      )..renderizar(widthPx, highlightColor),
      child: _ScoreRenderSync(
        widthPx: widthPx,
        highlightColor: highlightColor,
        child: BlocBuilder<ScoreMarkCubit, ScoreMarkState>(
          builder: (context, state) =>
              _content(context, state, finite ? maxWidth : 640),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, ScoreMarkState state, double boxWidth) {
    if (state.loading) return _loadingBox(context);
    final cubit = context.read<ScoreMarkCubit>();
    final document = cubit.document;
    final controller = cubit.controller;
    final viewController = cubit.viewController;
    if (state.error != null ||
        document == null ||
        controller == null ||
        viewController == null) {
      return _renderError(context);
    }
    final engine = this.engine;
    return GestureDetector(
      onTap: engine == null ? null : () => cubit.toggle(engine),
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: context.zt.colors.borderSoft),
              borderRadius: BorderRadius.circular(context.zt.radius.s),
            ),
            clipBehavior: Clip.antiAlias,
            child: _scoreBox(document, controller, viewController, boxWidth),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: _playBadge(context, state.playing),
          ),
        ],
      ),
    );
  }

  /// A partitura inteira, sem rolagem própria, na altura que as páginas pedem
  /// na largura [boxWidth].
  Widget _scoreBox(
    VsbDocument document,
    ScoreCubit controller,
    ScoreViewCubit viewController,
    double boxWidth,
  ) {
    // Altura limitada: a `LessonView` é uma coluna rolável (altura ilimitada)
    // e o `ScoreView` contínuo é uma lista — sem caixa com altura, a lista não
    // monta. A altura sai da largura da caixa e da proporção das páginas
    // gravadas (todas as páginas, sem teto: a rolagem é a da lição).
    var total = 0.0;
    for (final page in document.pages) {
      if (page.widthPx > 0) {
        total += boxWidth * page.heightPx / page.widthPx;
      }
    }
    final height = total < 120.0 ? 120.0 : total;
    // Sem rolagem própria: a lista interna com a mesma direção da coluna da
    // lição roubaria o gesto e confundiria o `ensureVisible` dos testes — a
    // rolagem é só a da lição.
    return ScrollConfiguration(
      behavior: const ScrollBehavior().copyWith(
        physics: const NeverScrollableScrollPhysics(),
      ),
      child: SizedBox(
        height: height,
        child: ScoreSizeLog(
          label: 'lição ${mark.caption ?? ''}',
          document: document,
          continuous: true,
          child: ScoreView(
            // Redesenho (outra largura) = documento novo: estado novo.
            key: ObjectKey(document),
            document: document,
            controller: controller,
            viewController: viewController,
            mode: ScorePageMode.continuousScroll,
            haloSigmaScale: haloWidth,
          ),
        ),
      ),
    );
  }

  /// O espaço da partitura enquanto ela não chega.
  Widget _loadingBox(BuildContext context) {
    return Container(
      height: 180,
      decoration: BoxDecoration(
        color: context.zt.colors.chip,
        borderRadius: BorderRadius.circular(context.zt.radius.s),
      ),
      child: const Center(child: CircularProgressIndicator()),
    );
  }

  /// O selo do canto da partitura: "ouvir", ou "parar" enquanto toca.
  Widget _playBadge(BuildContext context, bool playing) {
    final t = context.zt;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space.s,
        vertical: t.space.xs,
      ),
      decoration: BoxDecoration(
        color: t.colors.ink.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(t.radius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            playing ? Icons.stop : Icons.play_arrow,
            size: 16,
            color: t.colors.onAccent,
          ),
          const ZGap.horizontal(ZSpace.xs),
          Text(
            playing ? 'parar' : 'ouvir',
            style: TextStyle(
              fontSize: t.text.captionSmall.fontSize,
              color: t.colors.onAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _renderError(BuildContext context) {
    final source = mark.source;
    final file = switch (source) {
      AbcSource() => 'abc em linha',
      FileSource() => source.path,
    };
    return Container(
      padding: EdgeInsets.all(context.zt.space.m),
      decoration: BoxDecoration(
        border: Border.all(color: context.zt.colors.border),
        borderRadius: BorderRadius.circular(context.zt.radius.s),
      ),
      child: Text(
        'Não consegui desenhar esta partitura ($file, linha ${mark.line}).',
        style: context.zt.text.caption,
      ),
    );
  }
}
