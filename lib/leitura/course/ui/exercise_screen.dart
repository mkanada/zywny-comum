// I09 — tela do exercício (paisagem no celular): barra com título,
// "rodada N", meta e sair; o corpo da rodada com a partitura; no fim, o
// painel de resultado na linguagem do U12 com Outra rodada / Voltar.
//
// BL30b, passo 14: esta é a base, só com a partitura. O que é do curso (as perguntas,
// a grade, "Minhas frases" e o aluno virtual) está em `course_exercise_screen.dart`,
// que estende esta tela pelos ganchos `@protected` de `ExerciseScreenState`.
//
// BL30b: a tela não tem `setState`. O estado mora em três Cubits, criados aqui
// e fechados aqui: a rodada (`ExerciseRoundCubit`), a escuta (`ExerciseListenCubit`)
// e as opções de estudo (`StudyOptionsCubit`). A tela fica como dona do
// `WidgetsBindingObserver`, da `GlobalKey` do trilho e do que precisa de
// `BuildContext` (diálogos, `SnackBar`, `Navigator`, a festa do fim).

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zywny_bloc/zywny_bloc.dart';

import 'package:zywny_comum/diag/diag_screens.dart';
import 'package:zywny_comum/midi/midi_device_picker.dart';
import 'package:zywny_comum/ui/orientation.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'exercise/exercise_round_cubit.dart';
import 'exercise/exercise_round_state.dart';
import 'exercise/exercise_texts.dart';
import 'exercise_deps.dart';
import 'exercise_source.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';
import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';
import 'package:zywny_comum/practice/hand.dart';

import 'package:zywny_comum/leitura/course/ui/capture_velocity_strip.dart';

import 'package:zywny_comum/leitura/course/ui/course_chrome.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/barra_do_exercicio.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/convite_deitar.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/convite_deitar_cubit.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/exercise_layout.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/exercise_listen_cubit.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/moldura_do_celular.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/painel_opcoes_estudo.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/study_options_cubit.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/trilho_da_rodada.dart';

import 'package:zywny_comum/leitura/course/ui/exercise_widgets.dart';

import 'package:zywny_comum/leitura/course/ui/screen_awake.dart';

/// Costura de teste: avisa quando a rodada começa (o aluno simulado toca a partir
/// daqui). `null` no app.
typedef ExerciseRoundHook = void Function(
  ScoreRoundRunner runner,
  Future<RoundResult?> result,
);

/// A tela do exercício de partitura. Quem abre um curso usa `CourseExerciseScreen`,
/// que estende esta classe.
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
  final ExerciseDeps deps;

  /// Costura de teste (ver `ExerciseRoundHook`).
  final ExerciseRoundHook? onRound;

  /// Se a fonte já não tem mais rodadas (o nivelamento acabou): o botão do painel
  /// do resultado, que pediria a próxima, sai da tela. `null` no que não acaba.
  final bool Function()? isFinished;

  // `State` sem tipo: a subclasse devolve o estado dela, que recebe o widget dela.
  @override
  State createState() => ExerciseScreenState<ExerciseScreen>();
}

/// O estado da tela do exercício. A subclasse sobrescreve os ganchos `@protected`
/// (o Cubit, o que desenha no lugar da partitura, os toques do aluno virtual).
class ExerciseScreenState<T extends ExerciseScreen> extends State<T>
    with WidgetsBindingObserver {
  // framework: WidgetsBindingObserver, GlobalKey (o botão de ouvir do trilho: o
  // gesto de AV09 mede onde o toque cai por ele).
  final GlobalKey _railListenKey = GlobalKey();

  /// A escuta da tela ("ouvir antes", "ouvir o que toquei").
  @protected
  late final ExerciseListenCubit escuta = ExerciseListenCubit(
    clock: widget.deps.clock,
  );

  /// As opções de estudo (andamento, metrônomo, gaveta).
  @protected
  final StudyOptionsCubit opcoes = StudyOptionsCubit();

  /// O convite "Deite o celular" (UX06): se o aluno já dispensou a faixa.
  final ConviteDeitarCubit _convite = ConviteDeitarCubit();

  /// A rodada: criada em [initState] por [criarCubit], e fechada em [dispose].
  @protected
  late final ExerciseRoundCubit rodada;

  /// Celular ou tablet (Android/iOS): tela cheia e orientação livre no exercício.
  static bool get _isPhone =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// Cria o Cubit da rodada. A base faz só a rodada de partitura; o curso cria a sua,
  /// com a pergunta, a grade e o aluno virtual.
  @protected
  ExerciseRoundCubit criarCubit(
    ExerciseRoundConfig config, {
    required ExerciseListenCubit listen,
    required StudyOptionsCubit options,
    required Future<void> Function() celebrar,
  }) => ExerciseRoundCubit(
    config,
    listen: listen,
    options: options,
    celebrar: celebrar,
  );

  /// Há outro corpo no lugar da partitura (a pergunta ou a grade). A base não o
  /// desenha; o curso diz quando há.
  @protected
  bool get temOutroFluxo => false;

  /// O corpo que está no lugar da partitura quando [temOutroFluxo] é verdadeiro.
  @protected
  Widget outroFluxo() => const SizedBox.shrink();

  /// O toque longo no botão de ouvir, quando ele vale (`pronto`: a partitura está pronta).
  /// A base não tem o gesto.
  @protected
  VoidCallback? segurarOuvir({required bool pronto}) => null;

  /// O que o toque na tela faz sem teclado (ver `ExerciseKeyboardGate`).
  @protected
  VoidCallback? semTeclado() => null;

  /// A linha do painel do resultado que diz o que ele é (`null` num aluno de verdade).
  @protected
  String? get aviso => null;

  /// O que fica acima do corpo da partitura (a pastilha do aluno virtual).
  @protected
  Widget? acima() => null;

  /// O que fica abaixo do corpo da partitura (a tira do teclado do aluno virtual).
  @protected
  Widget? abaixo() => null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    rodada = criarCubit(
      (
        source: widget.source,
        deps: widget.deps,
        // A semente desta tela (CT09): o app sorteia; o roteiro dá uma fixa.
        rng: Random(widget.deps.seeds.next()),
        onRound: widget.onRound,
      ),
      listen: escuta,
      options: opcoes,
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
    rodada.iniciar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ScreenAwake.release();
    if (_isPhone) {
      unawaited(
        SystemChrome.setPreferredOrientations(kFollowDeviceOrientations),
      );
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    // A escuta antes da rodada: ela solta o som e fecha a cabeça da faixa, sem
    // avisar a tela (que está saindo).
    unawaited(escuta.close());
    unawaited(rodada.close());
    unawaited(opcoes.close());
    unawaited(_convite.close());
    super.dispose();
  }

  /// Tocar no play: a escuta para, a rodada montada começa; sem teclado, avisa e
  /// abre o seletor, e a partitura continua no lugar.
  void _playPressed() {
    final runner = rodada.runner;
    final player = rodada.player;
    if (runner == null || player == null) return;
    if (widget.source.listenOnly) {
      rodada.acao(
        escuta.state.listening
            ? 'botão: parar de ouvir'
            : 'botão: ouvir o exemplo',
      );
      unawaited(rodada.toggleListen());
      return;
    }
    if (rodada.state.running) {
      rodada.acao(runner.paused ? 'botão: retomar' : 'botão: pausar');
      rodada.togglePause();
      return;
    }
    rodada.acao('botão: tocar');
    if (!rodada.hasKeyboard) {
      _askKeyboard();
      return;
    }
    rodada.tocarMontada();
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
        unawaited(rodada.novaRodada(rodada.loadWidthOrDefault));
    }
  }

  void _exit() {
    rodada.cancelarRodada();
    escuta.parar();
    Navigator.of(context).pop();
  }

  /// O painel de layout da partitura (`abrirPainelDeLayout`): vale para todo
  /// exercício. Se algo mudou, a rodada se redesenha: parada à vista, a mesma; no
  /// meio de uma, recomeça.
  Future<void> _openLayoutPanel() async {
    final changed = await abrirPainelDeLayout(
      context,
      settings: widget.deps.settings,
      widthPx: rodada.loadWidthOrDefault,
    );
    if (!changed || !mounted) return;
    final widthPx = rodada.loadWidthPx;
    if (widthPx == null || rodada.isQuestion) return;
    unawaited(
      rodada.novaRodada(
        widthPx,
        repeat: rodada.idle && widget.source.canRepeatRound,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DiagSessionScope(
    kind: 'exercicio',
    name: widget.source.id,
    child: BlocBuilder<ExerciseRoundCubit, ExerciseRoundState>(
      bloc: rodada,
      builder: (context, roundState) =>
          BlocBuilder<ExerciseListenCubit, ExerciseListenState>(
            bloc: escuta,
            builder: (context, listenState) =>
                BlocBuilder<StudyOptionsCubit, StudyOptionsState>(
                  bloc: opcoes,
                  builder: (context, optionsState) => _buildScreen(context),
                ),
          ),
    ),
  );

  Widget _buildScreen(BuildContext context) {
    final appBar = _appBar(context);
    final flow = CourseTextScale(
      settings: widget.deps.settings,
      child: rodada.gated
          ? ExerciseKeyboardGate(
              deviceManager: widget.deps.deviceManager,
              onVirtual: semTeclado(),
            )
          : temOutroFluxo
          ? outroFluxo()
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
    final round = rodada.state;
    final railShown =
        !rodada.gated &&
        !temOutroFluxo &&
        round.result == null &&
        round.error == null;
    return MolduraDoCelular(
      appBar: appBar,
      flow: flow,
      railShown: railShown,
      rail: railShown ? _scoreRail() : null,
      options: railShown && opcoes.state.optionsOpen ? _scoreOptions() : null,
    );
  }

  /// O cabeçalho do exercício (`barraDoExercicio`): sair, o título, a rodada e o
  /// objetivo (o da rotina, se o sink tem um: UX21 E13).
  AppBar _appBar(BuildContext context) => barraDoExercicio(context, (
    titulo: widget.source.title,
    // Com o resultado na tela, o painel já diz quanto falta: a meta do topo
    // (calculada antes da rodada) e a legenda saem, para não haver duas contas.
    objetivo: rodada.state.result != null
        ? ''
        : widget.deps.timeSink.metaDaBarra ?? widget.source.goal,
    // A tela que só toca (UX16, N6) não tem rodada: a legenda "rodada 1" sai.
    legenda: widget.source.listenOnly || rodada.state.result != null
        ? null
        : legendaDaRodada(
            rodada: rodada.state.roundNumber,
            ladder: widget.source.tempoLine,
            tom: rodada.runner?.round.keyLabel,
            planejadas: widget.source.roundsPlanned,
          ),
    // O app do aluno não tem o botão (issue 36).
    uso: widget.deps.usoNoCurso ? rodada.state.courseUse : null,
    aoSair: _exit,
  ));

  /// O erro no lugar do exercício, centralizado.
  @protected
  Widget errorText(String message) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(context.zt.space.xl),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: context.zt.text.body.copyWith(
            color: context.zt.colors.inkCaption,
          ),
        ),
      ),
    );
  }

  Widget _scoreFlow() {
    final round = rodada.state;
    // A barra aparece já no carregamento (desligada): se surgisse só com a rodada
    // pronta, a caixa da partitura encolheria depois de a página ter sido medida.
    final showControls = round.result == null && round.error == null;
    final ready = rodada.runner != null && !round.loading;
    final realtime = rodada.isRealtimeScore;
    final body = Expanded(
      child: ExerciseRoundBody(
        loading: round.loading,
        error: round.error,
        runner: rodada.runner,
        player: rodada.player,
        viewController: rodada.viewController,
        scheduler: rodada.runner?.scheduler,
        phone: _isPhone,
        sidePanel: courseCompactHeader(context),
        label: widget.source.id,
        haloWidth: widget.deps.settings.state.haloWidth,
        barColor: widget.deps.settings.state.barColor,
        animatedTurns: round.running || escuta.state.listening,
        // Seguindo o aluno (`rubato`), a página não anda com o relógio.
        timedTurns:
            round.running &&
            realtime &&
            !(rodada.runner?.followsStudent ?? false),
        speed: rodada.runner?.scheduler.speed ?? 1.0,
        onPaper: rodada.onPaper,
        resultPanel: resultPanel(widthPx: rodada.loadWidthPx, scored: true),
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
        ?acima(),
        body,
        ?abaixo(),
      ],
    );
  }

  /// Os controles da rodada: tocar, andamento, metrônomo, recomeçar, ouvir e o
  /// layout. Fora de [ready], os que dependem da rodada ficam desligados.
  Widget _controls(bool ready, bool realtime) {
    return ExerciseScoreControls(
      clock: widget.deps.clock,
      realtime: realtime,
      speed: opcoes.state.chosenSpeed ?? widget.source.startSpeed,
      metronome: opcoes.state.metronomeOn,
      listening: escuta.state.listening,
      running: rodada.state.running,
      playing: rodada.playing,
      onPlayPause: ready ? _playPressed : null,
      onSpeed: ready && widget.source.tempoLine == null
          ? rodada.definirAndamento
          : null,
      // Com `rubato` não há clique depois da contagem.
      onMetronome: ready && !(rodada.runner?.followsStudent ?? false)
          ? rodada.alternarMetronomo
          : null,
      onListen: ready ? rodada.toggleListen : null,
      onHoldListen: segurarOuvir(pronto: ready),
      onLayout: _openLayoutPanel,
    );
  }

  /// O painel do fim da rodada; `null` antes do fim. A próxima rodada se monta na
  /// largura [widthPx] (`null`: a caixa ainda não foi medida, e o botão fica
  /// desligado). Com [scored] (a rodada de partitura), os compassos com erro levam
  /// à página deles e, no celular deitado, o painel vai para o lado.
  @protected
  ExerciseResultPanel? resultPanel({
    required double? widthPx,
    required bool scored,
  }) {
    final round = rodada.state;
    final result = round.result;
    final verdict = round.verdict;
    if (result == null || verdict == null) return null;
    final finished = widget.isFinished?.call() ?? false;
    final runner = rodada.runner;
    final capture = runner != null && runner.isLoaded
        ? runner.practice.capture
        : null;
    // Só a rodada de partitura tem gravação para tocar de volta.
    final playable = scored && capture != null && capture.notes.isNotEmpty;
    final playingBack = escuta.state.playingBack;
    return ExerciseResultPanel(
      result: result,
      verdict: verdict,
      notice: aviso,
      keyLine: linhaDosTons(round.history, widget.source),
      // A linha "Para a próxima" (EX22) só vem do resumo de uma passagem.
      startLine: scored ? widget.source.startLineOf(result) : null,
      errors: round.errors,
      previousBest: round.previousBest,
      meters: result.meters.values.toList(),
      pass: widget.source.pass,
      onListenBack: playable ? rodada.toggleCapturePlayback : null,
      playingBack: playingBack,
      onListenWritten: playable ? rodada.toggleListen : null,
      playback: playable && playingBack
          ? CaptureVelocityStrip(
              notes: capture.notes,
              durationMs: escuta.state.playbackEndMs,
              playheadMs: escuta.playhead,
            )
          : null,
      retryLabel: widget.source.nextRoundLabel,
      backLabel: widget.source.backLabel,
      onRetry: finished
          ? _exit
          : widthPx == null
          ? null
          : () => unawaited(rodada.novaRodada(widthPx)),
      onRepeat: widthPx == null || !widget.source.canRepeatRound
          ? null
          : () => unawaited(rodada.novaRodada(widthPx, repeat: true)),
      onBack: _exit,
      onMeasure: scored ? rodada.irParaCompasso : null,
      side: scored && courseCompactHeader(context),
    );
  }

  /// A barra lateral da rodada no celular: o mesmo desenho do hino (`PhoneRail`).
  /// O compasso acompanha a partitura.
  Widget _scoreRail() {
    final ready = rodada.runner != null && !rodada.state.loading;
    return TrilhoDaRodada(
      clock: widget.deps.clock,
      player: rodada.player,
      handLabel: rodada.runner?.round.hand.shortLabel ?? '',
      playing: rodada.playing,
      speed: opcoes.state.chosenSpeed ?? widget.source.startSpeed,
      listening: escuta.state.listening,
      listenKey: _railListenKey,
      onPlayPause: ready ? _playPressed : null,
      onListen: ready ? rodada.toggleListen : null,
      onHold: segurarOuvir(pronto: ready),
      onOptions: opcoes.abrirOpcoes,
    );
  }

  /// A gaveta "Opções de estudo" da rodada (`PainelOpcoesEstudo`): andamento e
  /// metrônomo, o que a faixa de cima mostra no computador.
  Widget _scoreOptions() {
    return PainelOpcoesEstudo(
      realtime: rodada.isRealtimeScore,
      speed: opcoes.state.chosenSpeed ?? widget.source.startSpeed,
      metronomeOn: opcoes.state.metronomeOn,
      ladder: widget.source.tempoLine,
      onClose: opcoes.fecharOpcoes,
      onSpeed: rodada.definirAndamento,
      onMetronome: rodada.runner?.followsStudent ?? false
          ? null
          : rodada.alternarMetronomo,
      onLayout: () {
        opcoes.fecharOpcoes();
        unawaited(_openLayoutPanel());
      },
    );
  }
}
