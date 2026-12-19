// BL23 (I05): a partitura pequena da lição (`ScoreMarkView`). O Cubit renderiza a
// marca na largura pedida, guarda a partitura e o que a mostra (o documento, o
// controlador de cores, o do ScoreView), e liga o toque para ouvir (o agendador do
// som, criado na primeira vez que se toca). Quem o cria põe uma `key` com a marca
// (só a marca: a largura e a cor chegam por `renderizar`). Outra largura refaz o
// desenho e a partitura anterior segue à vista até a nova ficar pronta.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_audio/score_audio_scheduler.dart';
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/render/score_renderer.dart';
import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';

import '../score/lesson_score.dart';

/// Quem agenda uma ação para depois do quadro atual (o registro de quem abriu a
/// lição). Fora do `build`, porque o registro avisa quem escuta.
typedef AfterFrame = void Function(void Function() action);

/// Agenda [action] para depois do quadro atual (o padrão dos Cubits da lição).
void afterNextFrame(void Function() action) {
  WidgetsBinding.instance.addPostFrameCallback((_) => action());
}

/// A partitura: se ainda carrega, se não deu para desenhar ([error]) e se o toque
/// está tocando agora.
class ScoreMarkState extends Equatable {
  const ScoreMarkState({this.loading = true, this.error, this.playing = false});

  final bool loading;

  /// O que impediu de desenhar a partitura, ou `null`.
  final String? error;

  /// O toque para ouvir está tocando.
  final bool playing;

  ScoreMarkState copyWith({
    bool? loading,
    String? error,
    bool clearError = false,
    bool? playing,
  }) => ScoreMarkState(
    loading: loading ?? this.loading,
    error: clearError ? null : (error ?? this.error),
    playing: playing ?? this.playing,
  );

  @override
  List<Object?> get props => [loading, error, playing];
}

/// A renderização e o som de uma marca `zywny-score`. [renderer] é o falso dos
/// testes (ou `null`, o Verovio real); [afterFrame] agenda a liberação da
/// partitura antiga para depois do quadro (o `ScoreView` a segura até lá).
class ScoreMarkCubit extends Cubit<ScoreMarkState> {
  ScoreMarkCubit({
    required this.mark,
    required this.files,
    required this.clock,
    this.renderer,
    this.afterFrame = afterNextFrame,
  }) : super(const ScoreMarkState());

  final ScoreMark mark;
  final CourseFiles files;

  /// O relógio do app (CT05b): o agendador do toque da partitura o recebe.
  final AppClock clock;
  final ScoreRenderer? renderer;
  final AfterFrame afterFrame;

  /// A cor de destaque das notas da marca (ver [renderizar]).
  Color _highlight = const Color(0xFF000000);

  /// A largura do papel da última renderização pedida (`null` antes da primeira).
  double? _widthPx;

  /// Conta os pedidos: só vale o resultado do último.
  int _pedido = 0;

  /// O que a partitura desenhada usa (fica `null` até desenhar).
  VsbDocument? document;
  ScoreCubit? controller;
  ScoreViewCubit? viewController;
  PerformanceTrack? _track;
  ScoreAudioScheduler? _scheduler;

  /// Pede a partitura na [widthPx] (a largura do papel) com a cor [highlight].
  /// Outra largura refaz o desenho, e a partitura anterior segue à vista até a
  /// nova ficar pronta (o "carregando" só aparece na primeira vez). Outra cor só
  /// pinta de novo a que está. Uma falha vira `error`.
  Future<void> renderizar(double widthPx, Color highlight) async {
    _highlight = highlight;
    if (widthPx == _widthPx) {
      _applyHighlight();
      return;
    }
    _widthPx = widthPx;
    final pedido = ++_pedido;
    try {
      final source = await scoreSourceFor(mark, files);
      final layout = lessonScoreLayout(widthPx);
      final renderer = this.renderer ?? createScoreRenderer();
      final rendered = await renderer.render(
        ScoreRenderRequest(
          source: source.bytes,
          fileName: source.fileName,
          pageWidth: layout.pageWidth,
          pageHeight: layout.pageHeight,
          options: layout.options,
        ),
      );
      // A tela saiu, ou já pediram outra largura: esta renderização ficou velha.
      if (isClosed || pedido != _pedido) return;
      _trocar(rendered.document);
      emit(state.copyWith(loading: false, clearError: true, playing: false));
      _applyHighlight();
    } on Object catch (e) {
      if (isClosed || pedido != _pedido) return;
      emit(state.copyWith(loading: false, error: '$e'));
    }
  }

  /// Põe a partitura [doc] no lugar da anterior. O som da anterior para já, e o
  /// que ela usava é solto depois do quadro, como antes.
  void _trocar(VsbDocument doc) {
    final scheduler = _scheduler;
    final velhoController = controller;
    final velhoView = viewController;
    final haviaAntiga = document != null;
    scheduler?.stop();
    document = doc;
    controller = ScoreCubit()..attachDocument(doc);
    viewController = ScoreViewCubit();
    _track = PerformanceTrack.fromDocument(doc);
    _scheduler = null;
    if (!haviaAntiga) return;
    afterFrame(() {
      unawaited(scheduler?.close());
      velhoController?.close();
      velhoView?.close();
    });
  }

  void _applyHighlight() {
    final track = _track;
    final controller = this.controller;
    if (track == null || controller == null) return;
    final wanted = {for (final p in mark.highlight) p.midi};
    if (wanted.isEmpty) return;
    final ids = <String>{};
    for (final event in track.events) {
      if (wanted.contains(event.pitch)) {
        ids.add(event.id);
        ids.addAll(event.tied);
      }
    }
    controller.setColors({for (final id in ids) id: _highlight});
  }

  /// O toque da partitura: liga o som (no [engine] de agora) ou para. Sem
  /// partitura pronta, não faz nada.
  Future<void> toggle(SoundEngine engine) async {
    final track = _track;
    if (track == null) return;
    final scheduler = _scheduler ??= ScoreAudioScheduler(
      engine: engine,
      track: track,
      clock: clock,
      autoTick: true,
    );
    if (state.playing) {
      scheduler.stop();
      emit(state.copyWith(playing: false));
      return;
    }
    try {
      await engine.start();
    } on Object {
      // Motor falso ou já aberto: segue para o play mesmo assim.
    }
    if (isClosed) return;
    // Tocar de novo para: a parada é manual (sem temporizador próprio — um
    // `Future.delayed` aqui travaria o `tap` do teste no relógio falso).
    scheduler.play(0);
    emit(state.copyWith(playing: true));
  }

  @override
  Future<void> close() {
    unawaited(_scheduler?.close());
    _scheduler = null;
    controller?.close();
    controller = null;
    viewController?.close();
    viewController = null;
    document = null;
    _track = null;
    return super.close();
  }
}
