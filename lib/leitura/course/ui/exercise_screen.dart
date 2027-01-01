// I09 — tela do exercício (paisagem no celular): barra com título,
// "rodada N", meta e sair; o corpo da rodada com a partitura; no fim, o
// painel de resultado na linguagem do U12 com Outra rodada / Voltar.
//
// A tela não tem `setState`. O estado mora em três Cubits, criados aqui e fechados
// aqui: a rodada (`ExerciseRoundCubit`), a escuta (`ExerciseListenCubit`) e as opções de
// estudo (`StudyOptionsCubit`). A tela fica como dona deles e do que precisa de
// `BuildContext` (diálogos, `SnackBar`, `Navigator`, a festa do fim).
//
// Cópia da tela do exercício do aprendizado, só com a rodada de partitura: perguntas,
// grade de acordes e aluno virtual ficaram lá.

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zywny_bloc/zywny_bloc.dart';

import 'package:zywny_comum/diag/diag_screens.dart';
import 'package:zywny_comum/midi/midi_device_picker.dart';
import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_comum/ui/orientation.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../exercise/score_round.dart' show RoundResult;
import '../exercise/score_round_runner.dart';
import 'capture_velocity_strip.dart';
import 'course_chrome.dart';
import 'course_flow.dart';
import 'exercise/barra_do_exercicio.dart';
import 'exercise/convite_deitar.dart';
import 'exercise/convite_deitar_cubit.dart';
import 'exercise/exercise_layout.dart';
import 'exercise/exercise_listen_cubit.dart';
import 'exercise/exercise_round_cubit.dart';
import 'exercise/exercise_round_state.dart';
import 'exercise/exercise_texts.dart';
import 'exercise/moldura_do_celular.dart';
import 'exercise/painel_opcoes_estudo.dart';
import 'exercise/study_options_cubit.dart';
import 'exercise/trilho_da_rodada.dart';
import 'exercise_source.dart';
import 'exercise_widgets.dart';
import 'screen_awake.dart';

/// Costura de teste: avisa quando a rodada começa (o aluno simulado toca a partir
/// daqui). `null` no app.
typedef ExerciseRoundHook = void Function(
  ScoreRoundRunner runner,
  Future<RoundResult?> result,
);

class ExerciseScreen extends StatefulWidget {
  const ExerciseScreen.source({
    super.key,
    required this.source,
    required this.deps,
    this.onRound,
    this.isFinished,
  });

  /// De onde vêm as rodadas, o título e a passagem (ver `ExerciseSource`).
  final ExerciseSource source;

  /// O que a tela usa do app, inclusive as sementes das rodadas (`deps.seeds`, CT09).
  final CourseScreenDeps deps;

  /// Costura de teste (ver `ExerciseRoundHook`).
  final ExerciseRoundHook? onRound;

  /// Se a fonte já não tem mais rodadas (o nivelamento acabou): o botão do painel
  /// do resultado, que pediria a próxima, sai da tela. `null` no que não acaba.
  final bool Function()? isFinished;

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  late final ExerciseListenCubit _listen = ExerciseListenCubit(
    clock: widget.deps.clock,
  );
  final StudyOptionsCubit _options = StudyOptionsCubit();

  /// O botão de ouvir do trilho do celular (o alvo do toque longo, AV09).
  final GlobalKey _railListenKey = GlobalKey();

  /// O convite "Deite o celular" (UX06): se o aluno já dispensou a faixa.
  final ConviteDeitarCubit _convite = ConviteDeitarCubit();

  /// A rodada: criada em [initState], que é quem a fecha em [dispose].
  late final ExerciseRoundCubit _round;

  /// Celular ou tablet (Android/iOS): tela cheia e orientação livre no exercício.
  static bool get _isPhone =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _round = ExerciseRoundCubit(
      (
        source: widget.source,
        deps: widget.deps,
        // A semente desta tela (CT09): o app sorteia; o roteiro dá uma fixa.
        rng: Random(widget.deps.seeds.next()),
        onRound: widget.onRound,
      ),
      listen: _listen,
      options: _options,
      celebrar: _celebrate,
    );
    // Tela acesa enquanto o exercício está aberto: as mãos ficam no teclado, não na
    // tela, e o celular escurecia no meio da rodada. Segura-se por conta
    // (`ScreenAwake`), não por liga/desliga.
    ScreenAwake.acquire();
    if (_isPhone) {
      unawaited(
        SystemChrome.setPreferredOrientations(kFollowDeviceOrientations),
      );
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    }
    _round.iniciar();
  }

  @override
  void dispose() {
    ScreenAwake.release();
    if (_isPhone) {
      unawaited(
        SystemChrome.setPreferredOrientations(kFollowDeviceOrientations),
      );
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    // A escuta antes da rodada: ela solta o som e fecha a cabeça da faixa, sem
    // avisar a tela (que está saindo).
    unawaited(_listen.close());
    unawaited(_round.close());
    unawaited(_options.close());
    unawaited(_convite.close());
    super.dispose();
  }

  /// Tocar no play: a escuta para, a rodada montada começa; sem teclado, avisa e
  /// abre o seletor, e a partitura continua no lugar.
  void _playPressed() {
    final runner = _round.runner;
    final player = _round.player;
    if (runner == null || player == null) return;
    if (widget.source.listenOnly) {
      _round.acao(
        _listen.state.listening
            ? 'botão: parar de ouvir'
            : 'botão: ouvir o exemplo',
      );
      unawaited(_round.toggleListen());
      return;
    }
    if (_round.state.running) {
      _round.acao(runner.paused ? 'botão: retomar' : 'botão: pausar');
      _round.togglePause();
      return;
    }
    _round.acao('botão: tocar');
    if (!_round.hasKeyboard) {
      _askKeyboard();
      return;
    }
    _round.tocarMontada();
  }

  /// Sem teclado, o play não toca: diz o que falta e oferece o seletor.
  void _askKeyboard() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(kConnectKeyboardText),
        action: SnackBarAction(
          label: kConnectKeyboardLabel,
          onPressed: () => unawaited(
            showMidiDevicePicker(context, widget.deps.deviceManager),
          ),
        ),
      ),
    );
  }

  /// A festa da fonte (o parabéns da camada da música), depois do resultado na
  /// tela: o que o aluno escolhe nela decide o passo seguinte.
  Future<void> _celebrate() async {
    final after = await widget.source.celebrate(context);
    if (!mounted) return;
    switch (after) {
      case ExerciseAfter.panel:
        return;
      case ExerciseAfter.exit:
        _exit();
      case ExerciseAfter.nextRound:
        unawaited(_round.novaRodada(_round.loadWidthOrDefault));
    }
  }

  void _exit() {
    _round.cancelarRodada();
    _listen.parar();
    Navigator.of(context).pop();
  }

  /// O painel de layout da partitura (`abrirPainelDeLayout`): vale para todo
  /// exercício. Se algo mudou, a rodada se redesenha: parada à vista, a mesma; no
  /// meio de uma, recomeça.
  Future<void> _openLayoutPanel() async {
    final changed = await abrirPainelDeLayout(
      context,
      settings: widget.deps.settings,
      widthPx: _round.loadWidthOrDefault,
    );
    if (!changed || !mounted) return;
    final widthPx = _round.loadWidthPx;
    if (widthPx == null) return;
    unawaited(
      _round.novaRodada(
        widthPx,
        repeat: _round.idle && widget.source.canRepeatRound,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DiagSessionScope(
    kind: 'exercicio',
    name: widget.source.id,
    child: BlocBuilder<ExerciseRoundCubit, ExerciseRoundState>(
      bloc: _round,
      builder: (context, roundState) =>
          BlocBuilder<ExerciseListenCubit, ExerciseListenState>(
            bloc: _listen,
            builder: (context, listenState) =>
                BlocBuilder<StudyOptionsCubit, StudyOptionsState>(
                  bloc: _options,
                  builder: (context, optionsState) => _buildScreen(context),
                ),
          ),
    ),
  );

  Widget _buildScreen(BuildContext context) {
    final appBar = _appBar(context);
    final flow = CourseTextScale(
      settings: widget.deps.settings,
      child: _round.gated
          ? ExerciseKeyboardGate(deviceManager: widget.deps.deviceManager)
          : _scoreFlow(),
    );
    if (!_isPhone) {
      return Scaffold(
        backgroundColor: context.zt.colors.surface,
        appBar: appBar,
        // Como no hino: o corpo fica na área segura (o recorte da câmera não corta a
        // partitura). O topo já é do cabeçalho.
        body: SafeArea(child: flow),
      );
    }
    final round = _round.state;
    final railShown =
        !_round.gated && round.result == null && round.error == null;
    return MolduraDoCelular(
      appBar: appBar,
      flow: flow,
      railShown: railShown,
      rail: railShown ? _scoreRail() : null,
      options: railShown && _options.state.optionsOpen ? _scoreOptions() : null,
    );
  }

  /// O cabeçalho do exercício (`barraDoExercicio`): sair, o título, a rodada e o
  /// objetivo (o da rotina, se o sink tem um: UX21 E13).
  AppBar _appBar(BuildContext context) => barraDoExercicio(context, (
    titulo: widget.source.title,
    // Com o resultado na tela, o painel já diz quanto falta: a meta do topo
    // (calculada antes da rodada) e a legenda saem, para não haver duas contas.
    objetivo: _round.state.result != null
        ? ''
        : widget.deps.timeSink.metaDaBarra ?? widget.source.goal,
    // A tela que só toca (UX16, N6) não tem rodada: a legenda "rodada 1" sai.
    legenda: widget.source.listenOnly || _round.state.result != null
        ? null
        : legendaDaRodada(
            rodada: _round.state.roundNumber,
            ladder: widget.source.tempoLine,
            tom: _round.runner?.round.keyLabel,
            planejadas: widget.source.roundsPlanned,
          ),
    // O app do aluno não tem o botão (issue 36).
    uso: widget.deps.usoNoCurso ? _round.state.courseUse : null,
    aoSair: _exit,
  ));

  Widget _scoreFlow() {
    final round = _round.state;
    // A barra aparece já no carregamento (desligada): se surgisse só com a rodada
    // pronta, a caixa da partitura encolheria depois de a página ter sido medida.
    final showControls = round.result == null && round.error == null;
    final ready = _round.runner != null && !round.loading;
    final realtime = _round.isRealtimeScore;
    final body = Expanded(
      child: ExerciseRoundBody(
        loading: round.loading,
        error: round.error,
        runner: _round.runner,
        player: _round.player,
        viewController: _round.viewController,
        scheduler: _round.runner?.scheduler,
        phone: _isPhone,
        sidePanel: courseCompactHeader(context),
        label: widget.source.id,
        haloWidth: widget.deps.settings.state.haloWidth,
        barColor: widget.deps.settings.state.barColor,
        animatedTurns: round.running || _listen.state.listening,
        timedTurns: round.running && realtime,
        speed: _round.runner?.scheduler.speed ?? 1.0,
        onPaper: _round.onPaper,
        resultPanel: _resultPanel(widthPx: _round.loadWidthPx, scored: true),
        // A tela que só toca não avalia: sem o contador de erros (UX16, N6).
        showErrors: !widget.source.listenOnly,
      ),
    );
    // No celular, os controles ficam na barra lateral da direita, como nos hinos;
    // nos outros aparelhos, na faixa de cima.
    return Column(
      children: [
        // UX06: a faixa só aparece no celular em pé (`ConviteDeitar` decide). Esta
        // função só é chamada com a partitura (`_buildScreen`): perguntas, grade e
        // teclado pedido têm os seus corpos. A tela que só toca não a mostra (UX16, N6).
        if (showControls && !widget.source.listenOnly)
          ConviteDeitar(cubit: _convite, temPartitura: true),
        if (showControls && !_isPhone) _controls(ready, realtime),
        body,
      ],
    );
  }

  /// Os controles da rodada: tocar, andamento, metrônomo, recomeçar, ouvir e o
  /// layout. Fora de [ready], os que dependem da rodada ficam desligados.
  Widget _controls(bool ready, bool realtime) {
    return ExerciseScoreControls(
      clock: widget.deps.clock,
      realtime: realtime,
      speed: _options.state.chosenSpeed ?? widget.source.startSpeed,
      metronome: _options.state.metronomeOn,
      listening: _listen.state.listening,
      running: _round.state.running,
      playing: _round.playing,
      onPlayPause: ready ? _playPressed : null,
      onSpeed: ready && widget.source.tempoLine == null
          ? _round.definirAndamento
          : null,
      onMetronome: ready ? _round.alternarMetronomo : null,
      onListen: ready ? _round.toggleListen : null,
      onLayout: _openLayoutPanel,
    );
  }

  /// O painel do fim da rodada; `null` antes do fim. A próxima rodada se monta na
  /// largura [widthPx] (`null`: a caixa ainda não foi medida, e o botão fica
  /// desligado). Com [scored] (a rodada de partitura), os compassos com erro levam
  /// à página deles e, no celular deitado, o painel vai para o lado.
  ExerciseResultPanel? _resultPanel({
    required double? widthPx,
    required bool scored,
  }) {
    final round = _round.state;
    final result = round.result;
    final verdict = round.verdict;
    if (result == null || verdict == null) return null;
    final finished = widget.isFinished?.call() ?? false;
    final runner = _round.runner;
    final capture = runner != null && runner.isLoaded
        ? runner.practice.capture
        : null;
    // Só a rodada de partitura tem gravação para tocar de volta.
    final playable = scored && capture != null && capture.notes.isNotEmpty;
    final playingBack = _listen.state.playingBack;
    return ExerciseResultPanel(
      result: result,
      verdict: verdict,
      keyLine: linhaDosTons(round.history, widget.source),
      // A linha "Para a próxima" (EX22) só vem do resumo de uma passagem.
      startLine: scored ? widget.source.startLineOf(result) : null,
      errors: round.errors,
      previousBest: round.previousBest,
      meters: result.meters.values.toList(),
      pass: widget.source.pass,
      onListenBack: playable ? _round.toggleCapturePlayback : null,
      playingBack: playingBack,
      onListenWritten: playable ? _round.toggleListen : null,
      playback: playable && playingBack
          ? CaptureVelocityStrip(
              notes: capture.notes,
              durationMs: _listen.state.playbackEndMs,
              playheadMs: _listen.playhead,
            )
          : null,
      retryLabel: widget.source.nextRoundLabel,
      backLabel: widget.source.backLabel,
      onRetry: finished
          ? _exit
          : widthPx == null
          ? null
          : () => unawaited(_round.novaRodada(widthPx)),
      onRepeat: widthPx == null || !widget.source.canRepeatRound
          ? null
          : () => unawaited(_round.novaRodada(widthPx, repeat: true)),
      onBack: _exit,
      onMeasure: scored ? _round.irParaCompasso : null,
      side: scored && courseCompactHeader(context),
    );
  }

  /// A barra lateral da rodada no celular: o mesmo desenho do hino (`PhoneRail`).
  /// O compasso acompanha a partitura.
  Widget _scoreRail() {
    final ready = _round.runner != null && !_round.state.loading;
    return TrilhoDaRodada(
      clock: widget.deps.clock,
      player: _round.player,
      handLabel: _round.runner?.round.hand.shortLabel ?? '',
      playing: _round.playing,
      speed: _options.state.chosenSpeed ?? widget.source.startSpeed,
      listening: _listen.state.listening,
      listenKey: _railListenKey,
      onPlayPause: ready ? _playPressed : null,
      onListen: ready ? _round.toggleListen : null,
      onHold: null,
      onOptions: _options.abrirOpcoes,
    );
  }

  /// A gaveta "Opções de estudo" da rodada (`PainelOpcoesEstudo`): andamento e
  /// metrônomo, o que a faixa de cima mostra no computador.
  Widget _scoreOptions() {
    return PainelOpcoesEstudo(
      realtime: _round.isRealtimeScore,
      speed: _options.state.chosenSpeed ?? widget.source.startSpeed,
      metronomeOn: _options.state.metronomeOn,
      ladder: widget.source.tempoLine,
      onClose: _options.fecharOpcoes,
      onSpeed: _round.definirAndamento,
      onMetronome: _round.alternarMetronomo,
      onLayout: () {
        _options.fecharOpcoes();
        unawaited(_openLayoutPanel());
      },
    );
  }
}
