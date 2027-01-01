// BL30b: a rodada da tela do exercício (`exercise_screen.dart`): pedir, montar,
// tocar, pausar e terminar uma rodada de partitura; a partitura e o player; o teclado.
// O que só o curso acrescenta (a pergunta, a grade, o aluno que toca no lugar do
// teclado) está em `course_round_cubit.dart`, que estende esta classe pelos ganchos
// `@protected`. Os motores (`ScoreRoundRunner`, `PracticeController`) não mudam: aqui
// se decide o que a tela mostra e quando eles começam, param ou são soltos.
//
// A escuta ("ouvir antes", "ouvir o que toquei") é o `ExerciseListenCubit`, e as
// opções de estudo (andamento, metrônomo, gaveta) são o `StudyOptionsCubit`; este
// Cubit lê e move os dois. O que precisa de `BuildContext` (diálogos, SnackBar,
// `Navigator`, a festa do fim) fica na tela, que o chama por `celebrar` e pelos
// métodos daqui.

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_midi_command/flutter_midi_command.dart' show MidiDevice;
import 'package:meta/meta.dart' show protected;
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/audio_playback_clock.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_audio/score_audio_scheduler.dart';
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/diag/diag_score_watch.dart';
import 'package:zywny_comum/practice/input_latency.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_diag/diag_log.dart';
import 'package:zywny_midi/midi_device_manager.dart';
import 'package:zywny_midi/midi_input_service.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_time_sink.dart';

import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_visit.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';
import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';

import 'package:zywny_comum/leitura/course/score/lesson_score.dart'
    show kDefaultPaperWidthPx;

import '../exercise_deps.dart';
import '../exercise_source.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/exercise_listen_cubit.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/exercise_player.dart';

import 'exercise_round_detail_of.dart';
import 'exercise_round_state.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/exercise_rounds.dart';

import 'exercise_texts.dart';

import 'package:zywny_comum/leitura/course/ui/exercise/study_options_cubit.dart';

/// O que a rodada recebe da tela (o que o construtor de `ExerciseScreen` traz).
typedef ExerciseRoundConfig = ({
  ExerciseSource source,
  ExerciseDeps deps,
  Random rng,
  void Function(ScoreRoundRunner runner, Future<RoundResult?> result)? onRound,
});

/// O pedido de montar uma rodada da partitura: a largura da caixa, o número do
/// pedido e a checagem de que ele ainda vale ([stale] é verdadeiro depois de outro
/// pedido).
typedef _ScoreMount = ({double widthPx, int token, bool Function() stale});

/// A rodada de uma tela de exercício. A tela ouve o estado e chama os métodos; os
/// objetos da rodada (executor, player, vista, grade, sessão do aluno) são deste
/// Cubit, e `close` os solta.
class ExerciseRoundCubit extends Cubit<ExerciseRoundState> {
  ExerciseRoundCubit(
    ExerciseRoundConfig config, {
    required this.listen,
    required this.options,
    required this.celebrar,
  }) : source = config.source,
       deps = config.deps,
       _rng = config.rng,
       _onRound = config.onRound,
       super(const ExerciseRoundState());

  /// De onde vêm as rodadas, o título e a passagem (ver `ExerciseSource`).
  final ExerciseSource source;

  /// Configurações, teclado, progresso e motor da tela.
  final ExerciseDeps deps;

  /// A escuta da tela (o "ouvir antes" e o "ouvir o que toquei").
  final ExerciseListenCubit listen;

  /// As opções de estudo (andamento e metrônomo).
  final StudyOptionsCubit options;

  /// A festa do fim da rodada (o parabéns, a escolha do passo seguinte). Precisa
  /// de `BuildContext`, então é a tela que a faz.
  final Future<void> Function() celebrar;

  final Random _rng;
  final void Function(ScoreRoundRunner runner, Future<RoundResult?> result)?
  _onRound;

  ScoreRoundRunner? _runner;
  ScorePlayer? _player;
  ScoreViewCubit? _viewController;

  /// O motor de som da rodada de partitura (`null` sem ela).
  @protected
  SoundEngine? motorDaRodada;

  /// A entrada de treino desta tela (os minutos), quando ela está aberta.
  @protected
  ExerciseVisit? visit;
  StreamSubscription<MidiDeviceState>? _keyboardSub;
  MidiDevice? _tecladoVisto;
  double? _loadWidthPx;
  double? _loadHeightPx;

  /// Conta os pedidos de rodada: só o último vale (ver [novaRodada]).
  @protected
  int roundToken = 0;
  AppTimer? _followTimer;
  VoidCallback? _diagOffState;
  VoidCallback? _diagOffXml;
  DiagScoreWatch? _diagScore;
  bool _fechando = false;

  /// O detalhe do executor de `_runner` já foi entregue (ou não se entrega, como numa
  /// rodada que não vale para o aluno). Volta a `false` quando um executor novo entra (TC13).
  bool _detalheEntregue = true;

  /// A rodada ainda é desta tela (o Cubit não foi fechado nem a tela saiu).
  @protected
  bool get vivo => !isClosed && !_fechando;

  /// O executor da rodada de partitura (`null` sem ela).
  ScoreRoundRunner? get runner => _runner;

  /// O player da partitura (`null` sem ela).
  ScorePlayer? get player => _player;

  /// A vista da partitura (`null` sem ela).
  ScoreViewCubit? get viewController => _viewController;

  /// Há quem toque a rodada: o teclado conectado ou quem toca no lugar dele.
  bool get hasKeyboard =>
      deps.deviceManager.state.connected != null || !valeParaOAluno;

  /// Sem teclado, a tela pede o teclado no lugar da partitura: só os exercícios
  /// que não se veem sem ele (D-LIC-SEM-TECLADO).
  bool get gated =>
      source.needsMidi && !source.canViewWithoutKeyboard && !hasKeyboard;

  /// Precisa de teclado para tocar, e não há teclado nem quem toque no lugar dele.
  bool get waitsForKeyboard =>
      source.listenOnly || (source.needsMidi && !hasKeyboard);

  /// Uma rodada de perguntas (o treino de leitura tem uma, a de ouvido).
  bool get isQuestion => source.isQuestion;

  /// A rodada de partitura é com tempo real (ou o exercício assim pede).
  bool get isRealtimeScore =>
      _runner?.round.mode == PlayMode.realtime || source.isRealtime;

  /// Rodada montada e parada, esperando o play (ou a escuta de volta).
  bool get idle =>
      _runner != null &&
      !state.running &&
      !listen.state.listening &&
      state.result == null &&
      state.error == null;

  /// Rodada tocando (não pausada): o botão mostra "Pausar".
  bool get playing => source.listenOnly
      ? listen.state.listening
      : state.running && !(_runner?.paused ?? false);

  /// A largura da caixa da partitura, se já foi medida.
  double? get loadWidthPx => _loadWidthPx;

  /// A largura da caixa, ou a do papel padrão enquanto ela não foi medida.
  double get loadWidthOrDefault => _loadWidthPx ?? kDefaultPaperWidthPx;

  /// Ao contrário do "ouvir antes" da escada, quando a rodada volta a ser a mesma.
  bool get repeatsAfterListen =>
      (source.listenOnly || source.repeatsAfterListen) && source.canRepeatRound;

  /// Costura: a rodada começa de acordo com o que a tela sabe no início (chamado
  /// uma vez, depois de criar o Cubit).
  void iniciar() {
    _diagOffState = DiagLog.retrato('exercicio', _diagnostico);
    _tecladoVisto = deps.deviceManager.state.connected;
    _keyboardSub = deps.deviceManager.stream.listen(_onMidiState);
    // Uma rodada que não vale para o aluno não abre entrada de treino: o tempo na tela
    // seria tempo de treino de quem não está tocando (AV01).
    visit = beginVisit();
    if (gated) return;
    emitir(state.copyWith(startedRound: true));
    // Perguntas não precisam da largura da partitura para sortear.
    if (isQuestion) unawaited(novaRodada(kDefaultPaperWidthPx));
  }

  /// Uma ação do aluno (ou do app, em nome dele) no log, com o estado.
  void acao(String what) {
    DiagLog.log('acao', '${source.id}: $what');
    DiagLog.logState('depois de "$what"');
  }

  /// Renderiza e começa uma rodada nova na caixa de [widthPx]. Com [repeat], refaz
  /// a última, igual (ver `ExerciseSource.repeatRound`).
  Future<void> novaRodada(double widthPx, {bool repeat = false}) async {
    // Uma rodada pedida por cima de outra que ainda carrega (a caixa mudou de
    // tamanho ao esconder as barras do sistema, ao girar) deixa a antiga velha:
    // ela desiste a cada espera e descarta o que já montou.
    final token = ++roundToken;
    bool stale() => !vivo || token != roundToken;
    _diagRequest(widthPx, repeat: repeat, token: token);
    // A rodada que o aluno deixou no meio entrega o que tocou antes de a nova começar
    // (TC13): o `roundStarted` zera as teclas dela no sink.
    _entregarInterrompida();
    // A execução da rodada (TC08) começa aqui: o que o teclado tocar daqui em diante
    // é dela. Não se avisa o sink de uma rodada que não vale para o aluno (ela não conta).
    if (valeParaOAluno) deps.timeSink.roundStarted();
    soltarRodada();
    listen.parar();
    emitir(
      state.copyWith(
        repeating: repeat,
        loading: true,
        error: null,
        result: null,
        verdict: null,
        courseUse: null,
        extra: const NoRoundExtra(),
      ),
    );
    try {
      final round = repeat
          ? await source.repeatRound()
          : await source.nextRound(_rng, roundIndex: state.roundNumber);
      if (stale()) return;
      emitir(state.copyWith(courseUse: source.courseUseOf(round)));
      await _despachar(round, (widthPx: widthPx, token: token, stale: stale));
    } on UnimplementedError catch (e) {
      if (stale()) return;
      falhar('$e');
    } on Object catch (e, st) {
      DiagLog.log('erro', 'exercício: erro ao montar a rodada: $e\n$st');
      if (stale()) return;
      falhar(kRoundFailedText);
    }
  }

  /// Monta a rodada sorteada conforme o tipo: a pergunta, a grade ou a partitura.
  Future<void> _despachar(ExerciseRound round, _ScoreMount mount) async {
    if (await montarOutra(round, stale: mount.stale)) return;
    if (round is! ScoreRound) {
      falhar(kUnknownRoundText);
      return;
    }
    await _montarPartitura(
      _comIdsEstaveis(ajustar(_atChosenSpeed(round))),
      mount,
    );
  }

  /// Monta o que não é partitura (a pergunta, a grade) e diz se montou. Aqui não há nada
  /// disso: devolve falso e a rodada segue como partitura.
  @protected
  Future<bool> montarOutra(
    ExerciseRound round, {
    required bool Function() stale,
  }) async => false;

  /// A entrada de teclado do executor: a do aparelho.
  @protected
  MidiInputService get entrada => deps.midiInput;

  /// Se a rodada vale para o aluno: grava tempo, relatório, histórico e recorde.
  @protected
  bool get valeParaOAluno => true;

  /// O executor da rodada, como a subclasse quer que toque (aqui, como a fonte o mandou).
  @protected
  ScoreRound ajustar(ScoreRound round) => round;

  /// Chamado logo depois de o executor começar a rodada.
  @protected
  void aoComecar(ScoreRoundRunner runner) {}

  /// Chamado depois de a partitura mostrar os erros no fim da rodada.
  @protected
  void aoAcabar() {}

  /// Chamado no começo de soltar a rodada (o executor, o player e a vista).
  @protected
  void aoSoltar() {}

  /// Chamado no fechamento do Cubit, antes de soltar a rodada.
  @protected
  void aoFechar() {}

  /// O veredito como a tela o mostra (aqui, o mesmo da rodada).
  @protected
  PassVerdict mostrado(PassVerdict verdict) => verdict;

  /// Para a rodada, com [message] no lugar da partitura.
  @protected
  void falhar(String message) =>
      emitir(state.copyWith(loading: false, error: message));

  /// O andamento escolhido vale na rodada com tempo (começa no `pass.speed`). No
  /// modo espera não vale; no `hold` vale (ND04).
  ScoreRound _atChosenSpeed(ScoreRound round) {
    if (!round.mode.hasTempo) return round;
    options.garantirAndamento(source.startSpeed);
    return rodadaNoAndamento(round, options.state.chosenSpeed!);
  }

  Future<void> _montarPartitura(ScoreRound round, _ScoreMount mount) async {
    _diagRound(round);
    final engine = await deps.ensureEngine();
    if (mount.stale()) return;
    if (engine == null) {
      DiagLog.log('erro', 'exercício: não deu para abrir o som');
      falhar(kNoSoundText);
      return;
    }
    motorDaRodada = engine;
    final runner = await _novoExecutor(engine, round);
    await _carregarPartitura(runner, round, mount.widthPx);
    if (mount.stale()) {
      runner.dispose();
      return;
    }
    final viewController = ScoreViewCubit();
    // A rodada do executor (`runner.round`): é ela que leva as notas do app que o
    // curso põe (`student:`, LP19), e a pintura as acende em cinza.
    final player = novoPlayerDaRodada(
      runner,
      runner.round,
      viewController,
      deps.settings.state.practicePendingColor,
    );
    _diagScore = DiagScoreWatch(
      viewController,
      label: 'exercício ${source.id}',
      pageCount: runner.document.pages.length,
    );
    DiagLog.log(
      'exercicio',
      'rodada ${state.roundNumber} montada: ${runner.document.pages.length} '
          'páginas, ${player.measures.length} compassos, '
          '${player.timeline.durationMs.toStringAsFixed(0)} ms, '
          'andamento ${round.speed}, pedido nº ${mount.token}',
    );
    _runner = runner;
    // O detalhe deste executor é entregue uma vez; o de uma rodada que não vale nunca é (TC13).
    _detalheEntregue = !valeParaOAluno;
    _player = player;
    _viewController = viewController;
    // Uma rodada que abre ouvindo (T17) só o faz na primeira vez: ao repetir,
    // depois da escuta, o aluno já ouviu e toca.
    await _mostrarPartitura(
      runner,
      player,
      round.listenFirst && !state.repeating,
    );
  }

  /// A partitura montada entra na tela. Sem teclado, ela fica parada à vista: o
  /// play começa a rodada. Abrindo ouvindo (T17), a rodada espera a escuta acabar.
  Future<void> _mostrarPartitura(
    ScoreRoundRunner runner,
    ScorePlayer player,
    bool listenFirst,
  ) async {
    emitir(
      state.copyWith(
        loading: false,
        running: !waitsForKeyboard && !listenFirst,
        roundNumber: state.roundNumber + 1,
      ),
    );
    // BG02: parada à vista (esperando o play ou o teclado), a partitura já mostra a
    // página da primeira nota do aluno, não a da introdução.
    if (!state.running && !listenFirst) _seekToRoundStart(runner, player);
    if (listenFirst) {
      unawaited(toggleListen());
    } else if (state.running) {
      await _playRound(runner, player);
    }
  }

  /// Carrega [round] na caixa de [widthPx] no [runner]. Se a partitura não carrega,
  /// o executor é descartado aqui e o erro segue.
  Future<void> _carregarPartitura(
    ScoreRoundRunner runner,
    ScoreRound round,
    double widthPx,
  ) async {
    try {
      await runner.load(
        round,
        widthPx: widthPx,
        heightPx: _loadHeightPx,
        layoutOverrides: deps.settings.state.scoreLayout,
      );
    } on Object {
      // O executor não vai para `_runner`, então ninguém mais o descartaria (ele já
      // escuta o teclado).
      runner.dispose();
      rethrow;
    }
  }

  /// O treino de [round] no motor [engine], ainda sem a partitura (falta o `load`).
  Future<ScoreRoundRunner> _novoExecutor(
    SoundEngine engine,
    ScoreRound round,
  ) async {
    final settings = deps.settings;
    return ScoreRoundRunner(
      midiInput: entrada,
      engine: engine,
      renderer: deps.rendererFactory(),
      clock: deps.clock,
      inputLatencyMs: await calibratedInputLatency(
        deps.deviceManager,
        settings.state.output,
      ),
      rhythmToleranceMs: settings.state.rhythmToleranceMs,
      repeatNoticeDuration: Duration(
        milliseconds: (settings.state.repeatNoticeSeconds * 1000).round(),
      ),
      correctColor: settings.state.highlightColor,
      wrongColor: settings.state.practiceWrongColor,
      pendingColor: settings.state.practicePendingColor,
      studentColor: settings.state.studentPartColor,
      onWaitTarget: (ms) => _player?.waitTarget = ms,
      onRewind: _onRewind,
      onRecount: _onRecount,
      // Com tempo real, o metrônomo é o da barra (ligado por padrão); espera, sem.
      metronomeOn: round.mode == PlayMode.realtime && options.state.metronomeOn,
      pass: source.pass,
      shownMeters: source.shownMeters,
    );
  }

  /// A volta na hora (LP24, escada LP25): o compasso [measureIndex] para o aviso e
  /// repete, a partir de [startMs]. A partitura vai para lá; o aviso e o degrau são
  /// da `ExerciseRepeatLayer`.
  void _onRewind(int measureIndex, double startMs) {
    if (!vivo) return;
    final player = _player;
    if (player != null) rewindPlayerTo(player, startMs);
  }

  /// O clique virou (JZ08): a rodada conta de novo e segue de [startMs], e a
  /// partitura espera a contagem como no começo.
  void _onRecount(double startMs) {
    final player = _player;
    final runner = _runner;
    if (!vivo || player == null || runner == null) return;
    player.pause();
    _follow(player, runner, startMs);
  }

  /// Começa a rodada já montada e espera o resultado: logo depois de montar (com
  /// teclado) ou no play. Um erro aqui vai para a tela, como o de montar.
  Future<void> _playRound(ScoreRoundRunner runner, ScorePlayer player) async {
    final token = roundToken;
    bool stale() => !vivo || token != roundToken;
    try {
      final pending = runner.start();
      aoComecar(runner);
      _follow(
        player,
        runner,
        exerciseRange(
          runner.timeline,
          runner.round.measures,
          untilNextDownbeat: runner.round.untilNextDownbeat,
        ).range.startMs,
      );
      _onRound?.call(runner, pending);
      // CT07: o roteiro de capturas toca a rodada por este executor (`deps`, sem padrão).
      deps.onRoundReady?.call(runner);
      final result = await pending;
      if (stale()) return;
      if (result == null) return; // cancelada (sair no meio): sem registro.
      await finishRound(result);
    } on Object catch (e) {
      if (stale()) return;
      emitir(state.copyWith(loading: false, error: '$e'));
    }
  }

  /// O player no começo do trecho da rodada (a página da primeira nota do aluno, e
  /// não a da introdução).
  void _seekToRoundStart(ScoreRoundRunner runner, ScorePlayer player) {
    final range = exerciseRange(
      runner.timeline,
      runner.round.measures,
      untilNextDownbeat: runner.round.untilNextDownbeat,
    ).range;
    player.seek(Duration(microseconds: (range.startMs * 1000).round()));
  }

  /// O play da rodada parada: começa a rodada, com a escuta parada antes.
  void tocarMontada() {
    final runner = _runner;
    final player = _player;
    if (runner == null || player == null) return;
    listen.parar();
    emitir(state.copyWith(running: true));
    unawaited(_playRound(runner, player));
  }

  /// O player acompanha a rodada pelo relógio do áudio e vira as páginas (sem ele a
  /// partitura ficava parada na primeira); ver `followRound`.
  void _follow(ScorePlayer player, ScoreRoundRunner runner, double startMs) {
    _followTimer?.cancel();
    _followTimer = followRound(
      player,
      runner,
      startMs,
      stillValid: () => vivo && identical(player, _player),
    );
  }

  /// O fim da rodada: o resultado entra no histórico (exceto o parcial), o painel
  /// aparece e a festa do fim roda, se a rodada vale para o aluno.
  Future<void> finishRound(RoundResult result) async {
    DiagLog.log(
      'exercicio',
      'fim da rodada ${state.roundNumber}: acertos=${result.hits}/${result.total} '
          'erros=${result.errors} compassosComErro=${result.measureErrors}',
    );
    _followTimer?.cancel();
    _followTimer = null;
    _player?.pause();
    _player?.cancelTurn();
    // Uma rodada que não vale para o aluno não grava nada. Um único desvio aqui pula a
    // fonte (`recordRound`: progresso, ouvido, nivelamento), o histórico, a emenda
    // (`chainsNextRound`), o recorde e a festa (`celebrar`).
    final vale = valeParaOAluno;
    final verdict = source.verdict([...state.history, result]);
    final previousBest = vale ? source.bestPercent : null;
    final runner = _runner;
    final errors = runner != null && runner.isLoaded
        ? runner.practice.state.wrongCount
        : null;
    final token = roundToken;
    if (vale) {
      entregarRodada(result);
      await source.recordRound(result);
      if (!vivo) return;
      // Um passo parcial (EX22: a mão esquerda, a direita) não é rodada: fica fora
      // do histórico. Depois de gravar, para a fonte já ter avançado.
      if (!result.partial) {
        emitir(state.copyWith(history: [...state.history, result]));
      }
      // Outra rodada foi pedida enquanto a gravação corria ("Reiniciar"): o painel
      // desta não entra por cima da nova.
      if (token != roundToken) return;
      if (source.chainsNextRound) {
        // A pergunta de ouvido emenda na próxima leitura, sem painel.
        unawaited(novaRodada(loadWidthOrDefault));
        return;
      }
    }
    emitir(
      state.copyWith(
        result: result,
        verdict: mostrado(verdict),
        errors: errors,
        previousBest: previousBest,
        running: false,
      ),
    );
    marcarCompassosDosMedidores(_runner, result);
    _showErrorsAtEnd();
    aoAcabar();
    if (vale) await celebrar();
  }

  /// A rodada acabou ou saiu: a partitura mostra os compassos com erro, e a
  /// primeira página com erro abre por baixo do painel.
  void _showErrorsAtEnd() {
    final runner = _runner;
    if (runner == null) return;
    // Os compassos escondidos voltam: o aluno vê o que tocou (T17).
    runner.revealHidden();
    runner.showReview();
    final pages = {for (final g in runner.ghosts.review) g.page.index}.toList()
      ..sort();
    if (pages.isNotEmpty) _viewController?.goToPage(pages.first);
  }

  /// O painel do resultado mostrou o compasso [index] (a ocorrência) com erro: a
  /// partitura vai à página dele, com a revisão por cima.
  void irParaCompasso(int index) {
    final runner = _runner;
    if (runner == null || !runner.isLoaded) return;
    final measures = runner.timeline.measures;
    if (index < 0 || index >= measures.length) return;
    _viewController?.goToPage(measures[index].page);
  }

  /// Sai da rodada: o executor para de tocar (a tela fecha depois).
  void cancelarRodada() => _runner?.cancel();

  /// Liga ou desliga o metrônomo na hora: a rodada e o "ouvir antes" que estiverem
  /// soando mudam junto, sem recomeçar.
  void alternarMetronomo() {
    options.alternarMetronomo();
    acao(
      'botão: metrônomo ${options.state.metronomeOn ? 'ligado' : 'desligado'}',
    );
    _runner?.scheduler.metronomeOn = options.state.metronomeOn;
    listen.scheduler?.metronomeOn = options.state.metronomeOn;
  }

  /// "Ouvir antes" ou parar de ouvir: abandona a rodada atual sem registrar, toca
  /// as duas mãos no andamento escolhido e recomeça uma rodada nova ao parar.
  Future<void> toggleListen() async {
    if (listen.state.listening) {
      DiagLog.log(
        'exercicio',
        'escuta parada em ${listen.scheduler?.positionMs.toStringAsFixed(0)} ms',
      );
      _afterListen();
      return;
    }
    final runner = _runner;
    if (runner == null) return;
    runner.cancel();
    // A rodada pode ser trocada enquanto o som abre: a escuta de um executor já
    // descartado tocaria por cima da rodada nova.
    bool stale() => !vivo || !identical(runner, _runner);
    final engine = await deps.ensureEngine();
    if (stale() || engine == null) return;
    try {
      await engine.start();
    } on Object {
      // Motor falso ou já aberto: segue para o play mesmo assim.
    }
    if (stale()) return;
    _startListen(runner, engine);
  }

  /// A escuta acabou (parada, ou o tempo dela passou): a partitura volta ao começo,
  /// numa rodada igual (ou nova, fora da prévia).
  void _afterListen() {
    listen.parar();
    final widthPx = _loadWidthPx;
    if (widthPx != null && vivo) {
      unawaited(novaRodada(widthPx, repeat: repeatsAfterListen));
    }
  }

  /// Ouve a rodada de [runner] na saída [engine], do começo do exercício.
  void _startListen(ScoreRoundRunner runner, SoundEngine engine) {
    listen.pararGravacao();
    final escuta = ScoreAudioScheduler(
      engine: engine,
      track: runner.track,
      clock: deps.clock,
      autoTick: true,
    );
    // Igual à rodada: o mesmo andamento (já com o `bpm` do exercício e a
    // velocidade escolhida) e o mesmo metrônomo — ouvir sem ele tirava a
    // referência que o aluno vai ter ao tocar.
    final hasTempo = runner.round.mode.hasTempo;
    final speed = hasTempo ? runner.scheduler.speed : 1.0;
    escuta.setSpeed(speed);
    escuta.beats = runner.scheduler.beats;
    escuta.clickBeats = runner.scheduler.clickBeats;
    escuta.metronomeOn = runner.scheduler.metronomeOn;
    final range = exerciseRange(
      runner.timeline,
      runner.round.measures,
      untilNextDownbeat: runner.round.untilNextDownbeat,
    ).range;
    final ms = ((range.endMs - range.startMs) / speed).ceil() + 500;
    emitir(state.copyWith(running: false));
    listen.comecar(escuta, ms: ms, aoAcabar: () => _acabouSozinha(ms));
    escuta.play(range.startMs);
    DiagLog.log(
      'exercicio',
      'escuta começou: de ${range.startMs.toStringAsFixed(0)} a '
          '${range.endMs.toStringAsFixed(0)} ms, velocidade $speed, '
          'metrônomo ${escuta.metronomeOn}, '
          'relógio do player = áudio da escuta',
    );
    _followListen(escuta, range.startMs);
  }

  void _acabouSozinha(int ms) {
    if (!vivo) return;
    DiagLog.log(
      'exercicio',
      'a escuta acabou sozinha (passaram ${ms}ms): a partitura volta ao começo',
    );
    _afterListen();
  }

  /// A partitura acompanha o que se ouve (e vira as páginas), a partir de [startMs].
  void _followListen(ScoreAudioScheduler escuta, double startMs) {
    final player = _player;
    if (player == null) return;
    _followTimer?.cancel();
    _followTimer = null;
    player
      ..clock = AudioPlaybackClock(escuta)
      ..skipHighlight = null
      ..cueFade = null
      ..seek(Duration(microseconds: (startMs * 1000).round()))
      ..play();
  }

  /// "Ouvir o que toquei" (EX08): toca de volta a gravação da rodada que acabou,
  /// pelo motor do app, no andamento em que foi tocada. De novo, para.
  void toggleCapturePlayback() {
    if (listen.state.playingBack) {
      acao('botão: parar de ouvir o que toquei');
      listen.pararGravacao();
      return;
    }
    final runner = _runner;
    final engine = motorDaRodada;
    if (runner == null || !runner.isLoaded || engine == null) return;
    acao('botão: ouvir o que toquei');
    listen.parar();
    listen.tocarGravacao(
      engine,
      runner.practice.capture,
      runner.scheduler.speed,
    );
  }

  /// O andamento escolhido: a rodada recomeça com ele na mesma largura.
  void definirAndamento(double value) {
    acao('andamento escolhido: ${(value * 100).round()}%');
    options.definirAndamento(value);
    final widthPx = _loadWidthPx;
    if (widthPx != null) unawaited(novaRodada(widthPx));
  }

  /// Pausa ou retoma a rodada com tempo real; a partitura para ou segue junto.
  void togglePause() {
    final runner = _runner;
    if (runner == null || !state.running) return;
    if (runner.paused) {
      runner.resume();
      _player?.play();
    } else {
      runner.pause();
      _player?.pause();
    }
    emitir(state.copyWith(serial: state.serial + 1));
  }

  /// A partitura ganhou a caixa [widthPx] x [heightPx]: se mudou e a rodada está
  /// parada ou começou, ela se redesenha. Com o erro na tela ela não se refaz
  /// sozinha: a mensagem muda o tamanho da caixa, e pedir de novo por isso virava
  /// um laço sem fim (issue 43).
  void onPaper(double widthPx, double heightPx) {
    if ((_loadWidthPx == widthPx && _loadHeightPx == heightPx) ||
        state.running ||
        listen.state.listening ||
        state.result != null ||
        state.error != null) {
      return;
    }
    _loadWidthPx = widthPx;
    _loadHeightPx = heightPx;
    // Parada à vista, a mesma partitura se redesenha na nova largura.
    if (state.startedRound) {
      unawaited(novaRodada(widthPx, repeat: idle && source.canRepeatRound));
    }
  }

  /// Com o sink que grava o detalhe (TC13), a rodada sai com ids estáveis (a semente do
  /// Verovio), para o professor repintar a partitura pelos ids. Sem ele, fica como a fonte
  /// mandou; uma rodada que não vale para o aluno não grava nada.
  ScoreRound _comIdsEstaveis(ScoreRound round) =>
      deps.timeSink.gravaRodadas && valeParaOAluno
      ? round.copyWith(stableIds: true)
      : round;

  /// A entrada de treino desta tela (os minutos). Não se abre numa rodada que não vale
  /// para o aluno (AV01): o tempo dela não é de treino de ninguém.
  @protected
  ExerciseVisit? beginVisit() => valeParaOAluno
      ? deps.timeSink.begin(
          treino: source.trainingId,
          exercicio: source.id,
          notes: deps.midiInput.notes,
        )
      : null;

  /// O fim de uma rodada vai ao [ExerciseTimeSink] da tela. O detalhe (TC13,
  /// `roundRecorded`) sai primeiro, também o da parcial e o da que não conta. O relatório
  /// (`roundFinished`) só vai para a rodada que conta: como no histórico, a parcial (um
  /// passo da cadeia) não é rodada. Uma rodada que não vale para o aluno não grava nada
  /// (AV01), então não chega aqui. Sai ANTES de `source.recordRound`: a fonte pode andar para o passo seguinte
  /// ao gravar a rodada, e a rodada que fecha um passo tem de levar o passo dela
  /// (TC07: a rotina conta pelo passo do item).
  @protected
  void entregarRodada(RoundResult result) {
    if (!valeParaOAluno) return;
    deps.timeSink.roundRecorded(
      detalheDaRodada(runner: _runner, fonte: source, resultado: result),
    );
    _detalheEntregue = true;
    if (result.partial) return;
    deps.timeSink.roundFinished(
      ExerciseRoundReport(
        treino: source.trainingId,
        exercicio: source.id,
        resultado: result,
        errosPorCompasso: _errosPorCompasso(result),
        aprovada: source.aprovada(result),
      ),
    );
  }

  /// A rodada que o aluno deixou no meio (sair, "Reiniciar", trocar quem toca, "Ouvir
  /// antes") entrega o que tocou, como interrompida e sem resultado (TC13). Só uma vez por
  /// executor, e só se ele já deu algum veredito. O executor de uma rodada que não vale
  /// vem com `_detalheEntregue` verdadeiro, então nunca entra aqui.
  void _entregarInterrompida() {
    final executor = _runner;
    if (_detalheEntregue || executor == null || !executor.isLoaded) return;
    if (!executor.practice.hasVerdicts) return;
    _detalheEntregue = true;
    deps.timeSink.roundRecorded(
      detalheDaRodada(runner: executor, fonte: source),
    );
  }

  /// Os erros de cada compasso da rodada, pelo número que a partitura mostra
  /// (`measureLabelOf`); sem o número, a posição do compasso na rodada (a partir de 1).
  Map<String, int> _errosPorCompasso(RoundResult result) {
    final runner = _runner;
    final porRotulo = <String, int>{};
    for (final entrada in result.measureErrors.entries) {
      // Uma casa repete o número do compasso: as duas ocorrências somam no mesmo rótulo.
      final rotulo =
          runner?.measureLabelOf(entrada.key) ?? '${entrada.key + 1}';
      porRotulo[rotulo] = (porRotulo[rotulo] ?? 0) + entrada.value;
    }
    return porRotulo;
  }

  /// Um estado novo do gerenciador de teclados: só a troca do teclado conectado
  /// chama [_onKeyboardChanged].
  void _onMidiState(MidiDeviceState estado) {
    if (estado.connected == _tecladoVisto) return;
    _tecladoVisto = estado.connected;
    _onKeyboardChanged();
  }

  void _onKeyboardChanged() {
    if (!vivo || state.startedRound) return;
    if (gated) return;
    emitir(state.copyWith(startedRound: true));
    if (isQuestion) {
      unawaited(novaRodada(kDefaultPaperWidthPx));
      return;
    }
    // A largura pode já ser conhecida (porta de teclado aberta depois da primeira
    // medição): aí a rodada começa sem esperar outro layout.
    final widthPx = _loadWidthPx;
    if (widthPx != null) unawaited(novaRodada(widthPx));
  }

  /// Solta a rodada: o executor, o player, a vista, a grade e o motorista. Não emite
  /// (quem chama emite o estado novo logo depois).
  @protected
  void soltarRodada() {
    aoSoltar();
    listen.pararGravacao();
    _followTimer?.cancel();
    _followTimer = null;
    _runner?.dispose();
    _runner = null;
    _player?.close();
    _player = null;
    _diagScore?.dispose();
    _diagScore = null;
    _viewController?.close();
    _viewController = null;
  }

  /// Registra no log o pedido de uma rodada (a caixa, se é a mesma e o número do
  /// pedido).
  void _diagRequest(
    double widthPx, {
    required bool repeat,
    required int token,
  }) {
    DiagLog.log(
      'exercicio',
      'rodada pedida: caixa ${widthPx.toStringAsFixed(0)}x'
          '${_loadHeightPx?.toStringAsFixed(0)} px, '
          '${repeat ? 'a mesma' : 'nova'}, pedido nº $token',
    );
  }

  /// Põe a rodada sorteada no log e o MusicXML dela no relatório.
  void _diagRound(ScoreRound r) {
    DiagLog.log(
      'exercicio',
      'rodada ${state.roundNumber + 1} de ${source.id}: '
          'modo=${r.mode.name} mão=${r.hand.name} velocidade=${r.speed} '
          'arquivo=${r.fileName} notas=${r.pitches.length} '
          'alturas=${r.pitches}',
    );
    final ext = r.fileName.contains('.') ? r.fileName.split('.').last : 'xml';
    _diagOffXml?.call();
    _diagOffXml = DiagLog.setAttachment(
      'exercicio.$ext',
      () => utf8.decode(r.bytes, allowMalformed: true),
    );
  }

  /// O que a tela sabe agora, para o relatório de bug.
  Map<String, Object?> _diagnostico() {
    final round = state;
    final scheduler = listen.scheduler;
    final player = _player;
    return {
      'passo': source.id,
      'titulo': source.title,
      'objetivo': source.goal,
      'rodada': round.roundNumber,
      'carregando': round.loading,
      'tocando': round.running,
      'ouvindoExemplo': listen.state.listening,
      'erroNaTela': round.error,
      'andamentoEscolhido': options.state.chosenSpeed,
      'metronomo': options.state.metronomeOn,
      'resultado': round.result == null
          ? null
          : {'acertos': round.result!.hits, 'total': round.result!.total},
      'erros': round.errors,
      'veredito': round.verdict?.toString(),
      'historico': [for (final r in round.history) '${r.hits}/${r.total}'],
      'caixaDaPartituraPx': [_loadWidthPx, _loadHeightPx],
      'escuta': scheduler == null
          ? null
          : {
              'tocando': scheduler.isRunning,
              'posicaoMs': double.parse(
                scheduler.positionMs.toStringAsFixed(1),
              ),
            },
      'player': player == null
          ? null
          : {
              'tocando': player.isPlaying,
              'posicaoMs': player.position.inMicroseconds / 1000.0,
              'compasso':
                  '${player.state.measureIndex + 1}'
                  '/${player.measures.length}',
              'paginaDaVista': _viewController?.isAttached ?? false
                  ? 'corrente ${_viewController!.currentPage + 1}, '
                        'exibida ${_viewController!.displayedPage.index + 1}'
                  : 'vista desligada',
            },
    };
  }

  /// Emite o estado novo, se o Cubit ainda está vivo.
  @protected
  void emitir(ExerciseRoundState novo) {
    if (!vivo) return;
    emit(novo);
  }

  @override
  Future<void> close() {
    _fechando = true;
    unawaited(_keyboardSub?.cancel());
    _keyboardSub = null;
    _diagOffState?.call();
    _diagOffXml?.call();
    _entregarInterrompida();
    visit?.end();
    aoFechar();
    soltarRodada();
    return super.close();
  }
}
