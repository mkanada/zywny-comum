// Os pedaços da tela do exercício (`ExerciseScreen`): o pedido de teclado, a
// faixa de controles, o corpo da rodada com a partitura, o contador de erros e
// o painel do resultado. Só recebem valores e callbacks: o estado é da tela.

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/score_audio_scheduler.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/midi/midi_device_picker.dart';
import 'package:zywny_comum/practice/count_in_overlay.dart';
import 'package:zywny_comum/practice/meter_result.dart';
import 'package:zywny_comum/practice/practice_controller.dart';
import 'package:zywny_comum/render/score_size_log.dart';
import 'package:zywny_comum/ui/score_paging.dart';
import 'package:zywny_comum/ui/side_panel.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_midi/midi_device_manager.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';
import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';
import 'package:zywny_comum/leitura/course/exercise/round_misses.dart';

import '../exercise/score_round_runner.dart';

import 'package:zywny_comum/leitura/course/score/lesson_score.dart'
    show kDefaultPaperWidthPx, kLessonPageHeight;
import 'package:zywny_comum/leitura/course/ui/course_chrome.dart';
import 'package:zywny_comum/leitura/course/ui/curtain_layer.dart';
import 'package:zywny_comum/leitura/course/ui/echo_panel_layer.dart';

import 'package:zywny_comum/leitura/course/ui/exercise_repeat.dart';

import 'hold_capsule_layer.dart';

import 'package:zywny_comum/leitura/virtual_student/virtual_listen_gesture.dart';

/// O andamento da rodada com tempo: de 25% a 200% do escrito, de 5 em 5%.
/// [onChanged] recebe a fração (1,0 é o escrito); `null` desliga o controle.
class ExerciseSpeedSlider extends StatelessWidget {
  const ExerciseSpeedSlider({
    super.key,
    required this.speed,
    required this.onChanged,
  });

  final double speed;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Slider(
      value: (speed * 100).clamp(25.0, 200.0),
      min: 25,
      max: 200,
      divisions: 35,
      label: '${(speed * 100).round()}%',
      onChanged: onChanged == null ? null : (value) => onChanged(value / 100),
    );
  }
}

/// Sem teclado conectado: "Conecte o teclado" com o botão do U15 — e nada
/// mais. Conectou, a tela segue sozinha (ouvindo `connected`).
class ExerciseKeyboardGate extends StatelessWidget {
  const ExerciseKeyboardGate({
    super.key,
    required this.deviceManager,
    this.onVirtual,
  });

  final MidiDeviceManager deviceManager;

  /// Abre o aluno virtual, que toca sem teclado; `null` se ele não toca o exercício.
  final VoidCallback? onVirtual;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(t.space.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.piano_off, size: 48, color: t.colors.inkCaption),
            const ZGap(ZSpace.m),
            Text('Conecte o teclado', style: t.text.section),
            const ZGap(ZSpace.xs),
            Text(
              'Este exercício se toca no teclado MIDI.',
              textAlign: TextAlign.center,
              style: t.text.caption,
            ),
            const ZGap(ZSpace.l),
            FilledButton.icon(
              onPressed: () =>
                  unawaited(showMidiDevicePicker(context, deviceManager)),
              icon: const Icon(Icons.piano),
              label: const Text('Conectar teclado'),
            ),
            if (onVirtual != null) ...[
              const ZGap(ZSpace.s),
              TextButton.icon(
                onPressed: onVirtual,
                icon: const Icon(Icons.hearing),
                label: const Text('Ver o aluno virtual tocar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A faixa de controles da rodada, em cima da partitura (no computador; no
/// celular, a barra lateral e a gaveta).
class ExerciseScoreControls extends StatelessWidget {
  const ExerciseScoreControls({
    super.key,
    required this.clock,
    required this.realtime,
    required this.speed,
    required this.metronome,
    required this.listening,
    required this.running,
    required this.playing,
    required this.onPlayPause,
    required this.onSpeed,
    required this.onMetronome,
    required this.onListen,
    required this.onLayout,
    this.onHoldListen,
  });

  /// O relógio do app (CT05e): o toque longo do botão de ouvir o conta.
  final AppClock clock;
  final bool realtime;
  final double speed;
  final bool metronome;
  final bool listening;
  final bool running;
  final bool playing;
  final VoidCallback? onPlayPause;
  final ValueChanged<double>? onSpeed;
  final VoidCallback? onMetronome;
  final VoidCallback? onListen;
  final VoidCallback? onLayout;

  /// O toque longo (AV09) no botão de ouvir: segurado 2 s, abre o aluno virtual.
  /// `null`: sem o gesto. Enquanto se ouve, o toque longo não faz nada.
  final VoidCallback? onHoldListen;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space.m,
        vertical: t.space.xs,
      ),
      decoration: BoxDecoration(
        color: t.colors.panelSide,
        border: Border(bottom: BorderSide(color: t.colors.borderPanel)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: playing ? 'Pausar' : 'Tocar',
            onPressed: onPlayPause,
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
          ),
          if (realtime) ...[
            Icon(Icons.speed, size: 18, color: t.colors.inkCaption),
            Expanded(
              child: ExerciseSpeedSlider(speed: speed, onChanged: onSpeed),
            ),
            SizedBox(
              width: 52,
              child: Text('${(speed * 100).round()}%', style: t.text.caption),
            ),
          ] else
            Expanded(child: Text('Toque no seu tempo.', style: t.text.caption)),
          if (realtime)
            IconButton(
              tooltip: metronome ? 'Desligar metrônomo' : 'Ligar metrônomo',
              onPressed: onMetronome,
              icon: Icon(metronome ? Icons.av_timer : Icons.timer_off_outlined),
            ),
          _listenButton(),
          IconButton(
            tooltip: 'Partitura: tamanho e aparência',
            onPressed: onLayout,
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
    );
  }

  /// O botão de ouvir: o toque curto ouve, e o longo (AV09) abre o aluno virtual.
  Widget _listenButton() {
    return VirtualListenGesture(
      clock: clock,
      enabled: !listening,
      onTap: onListen,
      onHold: onHoldListen,
      builder: (tap) => IconButton(
        tooltip: listening ? 'Parar de ouvir' : 'Ouvir antes (sem avaliar)',
        onPressed: tap,
        icon: Icon(listening ? Icons.stop : Icons.hearing),
      ),
    );
  }
}

/// O corpo da rodada: a partitura (ou o carregamento e o erro), a contagem
/// inicial, as páginas, o contador de erros e o painel do resultado.
class ExerciseRoundBody extends StatelessWidget {
  const ExerciseRoundBody({
    super.key,
    required this.loading,
    required this.error,
    required this.runner,
    required this.player,
    required this.viewController,
    required this.onPaper,
    required this.resultPanel,
    this.label = '',
    this.scheduler,
    this.phone = false,
    this.sidePanel = false,
    this.haloWidth = 1.0,
    this.barColor = kDefaultBarColor,
    this.animatedTurns = false,
    this.timedTurns = false,
    this.speed = 1.0,
    this.showErrors = true,
  });

  /// O contador de erros ao vivo ("2 erros", no canto). A tela que só toca
  /// (`listenOnly`: o "Ouvir", a prévia) não avalia nada, então não o mostra (UX16,
  /// N6).
  final bool showErrors;

  /// Tocando ou treinando: a página vira com a haste, sem os botões de canto.
  final bool animatedTurns;

  /// Treino com tempo (virada curta, sem desfoque) e o andamento dele.
  final bool timedTurns;
  final double speed;
  final Color barColor;

  final bool loading;
  final String? error;
  final ScoreRoundRunner? runner;
  final ScorePlayer? player;
  final ScoreViewCubit? viewController;

  /// Largura e altura da caixa em medida de papel (`lessonScorePaperPx` e
  /// `lessonScorePaperHeightPx`).
  final void Function(double widthPx, double heightPx) onPaper;
  final Widget? resultPanel;
  final ScoreAudioScheduler? scheduler;
  final bool phone;

  /// Celular deitado: o [resultPanel] entra pela direita, sobre a partitura,
  /// que mantém o tamanho (encolher a pauta a redesenhava menor; embaixo, o
  /// painel cobriria a pauta quase toda).
  final bool sidePanel;

  /// Id do exercício, para o log de tamanho (`ScoreSizeLog`).
  final String label;

  /// Brilho em volta da nota (`SettingsState.haloWidth`); `0` desliga.
  final double haloWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final widthPx = constraints.maxWidth.isFinite
            ? lessonScorePaperPx(context, constraints.maxWidth)
            : kDefaultPaperWidthPx;
        final heightPx = constraints.maxHeight.isFinite
            ? lessonScorePaperHeightPx(
                context,
                constraints.maxWidth,
                constraints.maxHeight,
              )
            : kLessonPageHeight.toDouble();
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => onPaper(widthPx, heightPx),
        );
        final document = runner?.document;
        final score = loading
            ? const Center(child: CircularProgressIndicator())
            : error != null || document == null
            ? _message(context, error ?? 'Não deu para montar a rodada.')
            : _scoreView(document);
        return _layers(context, constraints.maxWidth, score, document);
      },
    );
  }

  /// O texto no lugar da partitura, centralizado.
  Widget _message(BuildContext context, String text) {
    final t = context.zt;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(t.space.xl),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: t.text.body.copyWith(color: t.colors.inkCaption),
        ),
      ),
    );
  }

  /// A partitura da rodada; a página vira no tempo que o treino pede. Com
  /// `curtain: true` (EX22), a cortina cobre os compassos já tocados.
  Widget _scoreView(VsbDocument document) {
    final turn = ScorePageTurn.of(document, timed: timedTurns, speed: speed);
    Widget view(
      Iterable<String> ids,
      Widget? Function(BuildContext, String, Rect)? overlay,
    ) => ScoreView(
      document: document,
      controller: runner!.controller,
      viewController: viewController,
      curtain: player?.curtain,
      ghosts: runner!.ghosts,
      // Os compassos escondidos (T17): a pausa de compasso no lugar deles.
      standIns: runner!.standIns,
      // A parte do aluno na leitura pela música (LP11): a faixa atrás dos trechos.
      bands: runner!.bands,
      haloSigmaScale: haloWidth,
      barColor: barColor,
      barWidth: turn.barWidth,
      revealBlurSigma: turn.revealBlurSigma,
      maxSweepDuration: turn.maxSweepDuration,
      overlayIds: ids,
      overlayBuilder: overlay,
    );
    final cover = runner!.round.curtain ? player : null;
    // A cápsula do modo `hold` (ND07) sai da nota que o aluno segura. A cortina
    // só existe no tempo real (ND03), então as duas não se encontram.
    final holds = runner!.round.mode == PlayMode.hold;
    assert(
      cover == null || !holds,
      'a cortina é do tempo real; a cápsula do modo hold não tem cortina',
    );
    return ScoreSizeLog(
      label: 'exercício $label',
      document: document,
      child: cover != null
          ? CurtainLayer(
              player: cover,
              timeline: runner!.timeline,
              clock: runner!.clock,
              builder: view,
            )
          : holds
          ? HoldCapsuleLayer(
              practice: runner!.practice,
              scheduler: runner!.scheduler,
              timeline: runner!.timeline,
              document: document,
              builder: view,
              studentColor: runner!.studentColor,
            )
          : view(const [], null),
    );
  }

  /// As camadas sobre a partitura: a contagem, as páginas, os erros ao vivo e
  /// o resumo da rodada (de lado, no celular deitado).
  Widget _layers(
    BuildContext context,
    double maxWidth,
    Widget score,
    VsbDocument? document,
  ) {
    final side = sidePanel && resultPanel != null;
    final echoPanel = _echoPanel();
    return Stack(
      children: [
        Positioned.fill(child: score),
        // O painel do Eco (EC03) cobre a partitura até o resultado: o aluno ouve e
        // toca, sem ver as notas. Fica abaixo da contagem e do aviso da escada.
        ?echoPanel,
        // Contagem inicial (I08, U09): o número no centro da área da partitura.
        // `active` só com o agendador tocando: o `Ticker` da contagem pede um
        // quadro a cada vsync, e na Web cada quadro repinta a cena inteira; parado,
        // não há contagem a consultar.
        if (scheduler case final s?)
          Positioned.fill(
            child: BlocSelector<ScoreAudioScheduler, SchedulerState, bool>(
              bloc: s,
              selector: (state) => state.running,
              builder: (context, running) => CountInOverlay(
                active: running && !loading && error == null,
                read: () => s.countInTick,
                phone: phone,
              ),
            ),
          ),
        // Mais de uma página, parada à vista: os botões de canto do hino.
        ?_pagerLayer(document, echo: echoPanel != null),
        // Erros da rodada, ao vivo: o modo espera deixa tentar até acertar, e o
        // número é o que se quer ver diminuir.
        if (showErrors)
          if (runner case final r?
              when r.isLoaded &&
                  !loading &&
                  error == null &&
                  resultPanel == null)
            Positioned(
              top: context.zt.space.s,
              right: context.zt.space.s,
              child: IgnorePointer(
                child: BlocSelector<PracticeCubit, PracticeState, int>(
                  bloc: r.practice,
                  selector: (s) => s.wrongCount,
                  builder: (context, n) => ExerciseErrorChip(count: n),
                ),
              ),
            ),
        // A escada da volta na hora (LP25): "Errou" e "Acertou" por 2 s, e a faixa
        // com o compasso e o degrau enquanto ele repete.
        if (runner case final r?
            when r.isLoaded && !loading && error == null && resultPanel == null)
          _repeatLayer(r),
        if (resultPanel case final panel? when !side)
          Positioned(left: 0, right: 0, bottom: 0, child: panel),
        // Celular deitado: o resumo entra pela direita sobre a partitura, sem
        // mudar o tamanho dela (como o resumo do hino).
        if (resultPanel case final panel? when side)
          _sideResult(
            context,
            min(maxWidth * 0.6, kPhoneSidePanelWidth),
            panel,
          ),
      ],
    );
  }

  /// O painel do Eco (EC03) sobre a partitura, ou `null` quando a rodada não é do
  /// Eco, não está montada ou já tem resultado (aí a partitura volta à vista).
  Widget? _echoPanel() {
    final r = runner;
    final p = player;
    if (r == null || p == null || !r.isLoaded || loading || error != null) {
      return null;
    }
    final plan = r.round.echo;
    if (plan == null || resultPanel != null) return null;
    return Positioned.fill(
      // A chave é a rodada: outra rodada, outro cubit (o painel não herda o
      // tempo da anterior).
      child: EchoPanelLayer(
        key: ObjectKey(r),
        player: p,
        timeline: r.timeline,
        repeat: r.practice.repeatView,
        rewinds: () => r.practice.rewinds,
        clock: r.clock,
        plan: plan,
        studentColor: r.studentColor,
        phone: phone,
      ),
    );
  }

  /// As páginas à vista (os botões de canto do hino), com a partitura carregada.
  /// Com o painel do Eco por cima ([echo]), a partitura não tem páginas à vista.
  Widget? _pagerLayer(VsbDocument? document, {required bool echo}) {
    final vc = viewController;
    if (vc == null || loading || error != null || echo) return null;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: ScorePager(
        controller: vc,
        pageCount: document?.pages.length ?? 0,
        animated: animatedTurns,
      ),
    );
  }

  /// A escada da volta na hora, sobre a partitura .
  Widget _repeatLayer(ScoreRoundRunner r) => Positioned.fill(
    child: ExerciseRepeatLayer(
      status: r.practice.repeatView,
      measureLabel: r.measureLabelOf,
      repeatedMeasures: r.repeatedMeasuresOf,
      phone: phone,
      echo: r.round.echo != null,
    ),
  );

  /// O resumo de lado, sobre a partitura, com a largura [width].
  Widget _sideResult(BuildContext context, double width, Widget panel) {
    return Positioned(
      top: 0,
      right: 0,
      bottom: 0,
      width: width,
      child: Material(
        color: context.zt.colors.surface,
        elevation: 8,
        child: SafeArea(
          left: false,
          child: Center(child: SingleChildScrollView(child: panel)),
        ),
      ),
    );
  }
}

/// "2 erros" no canto da partitura durante a rodada.
class ExerciseErrorChip extends StatelessWidget {
  const ExerciseErrorChip({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final bad = count > 0;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: t.space.s,
        vertical: t.space.xs,
      ),
      decoration: BoxDecoration(
        color: bad ? t.colors.badTint.withValues(alpha: 0.12) : t.colors.chip,
        borderRadius: BorderRadius.circular(t.radius.pill),
      ),
      child: Text(
        count == 1 ? '1 erro' : '$count erros',
        style: t.text.label.copyWith(
          color: bad ? t.colors.bad : t.colors.inkCaption,
        ),
      ),
    );
  }
}

/// Fim da rodada, na linguagem do U12: "11 de 12 de primeira · 91%", o
/// `reason` do `PassCheck`, e Outra rodada / Voltar (aprovou: o painel diz e o
/// botão principal vira Voltar).
class ExerciseResultPanel extends StatelessWidget {
  const ExerciseResultPanel({
    super.key,
    required this.result,
    required this.verdict,
    required this.onRetry,
    required this.onBack,
    required this.retryLabel,
    required this.backLabel,
    this.onRepeat,
    this.onMeasure,
    this.errors,
    this.previousBest,
    this.keyLine,
    this.startLine,
    this.notice,
    this.side = false,
    this.meters = const [],
    this.pass = const PassCriteria(),
    this.onListenBack,
    this.playingBack = false,
    this.onListenWritten,
    this.playback,
  });

  final RoundResult result;
  final PassVerdict verdict;

  /// Uma linha que diz o que o resultado é (AV01: "Aluno virtual: nada foi
  /// gravado"); `null` no resultado de um aluno de verdade.
  final String? notice;

  /// Os medidores que o `pass` pede, na ordem da tabela (EX08); vazio sem eles.
  final List<MeterResult> meters;

  /// O `pass` do exercício: a faixa do `swing` vira a meta do cartão.
  final PassCriteria pass;

  /// "Ouvir o que toquei" (EX08): toca de volta a gravação; `null` sem gravação.
  final VoidCallback? onListenBack;

  /// A gravação está tocando agora: o botão vira "Parar".
  final bool playingBack;

  /// "Ouvir o escrito", como na revelação do `listen-score`.
  final VoidCallback? onListenWritten;

  /// A curva de velocity da gravação, enquanto ela toca (EX08).
  final Widget? playback;

  /// Os tons já tocados e o resultado de cada um (EX05); `null` sem tons.
  final String? keyLine;

  /// "Para a próxima: comece a ♩ N…" (EX22): o pior compasso e o andamento em
  /// que ele saiu limpo numa parte; `null` quando não há o que dizer.
  final String? startLine;

  /// Leva a partitura ao compasso (a ocorrência) de um dos
  /// `PassVerdict.measures`; `null` sem partitura (as perguntas).
  final void Function(int index)? onMeasure;

  /// Celular deitado: o painel fica na lateral, ao lado da partitura, e não
  /// embaixo dela.
  final bool side;

  /// Teclas erradas na rodada (exercícios no teclado; `null` nas perguntas).
  final int? errors;

  /// O melhor % antes desta rodada (`null`: primeira vez).
  final int? previousBest;

  /// O texto do botão que pede a próxima rodada (`nextRoundLabel` da origem).
  final String retryLabel;
  final VoidCallback? onRetry;

  /// Refaz a mesma rodada ("Tocar de novo"); `null` quando a fonte não repete.
  final VoidCallback? onRepeat;
  final VoidCallback onBack;

  /// O texto do botão que sai do exercício (`ExerciseSource.backLabel`).
  final String backLabel;

  /// "2 erros · 1 nota não tocada · novo recorde (antes: 80%)": só o que há a
  /// dizer. Rodada sem erro não repete "nenhum erro" (o veredito já diz) e o
  /// "seu melhor" some; fica o recorde, quando houve. O texto dos erros é o de
  /// [roundErrorsText] (UX01).
  String? _progressLine() {
    final errorsText = roundErrorsText(result: result, wrongKeys: errors);
    final parts = <String>[
      if (errorsText != null && errorsText != 'nenhum erro') errorsText,
      if (previousBest case final best? when result.percent > best)
        'novo recorde (antes: $best%)',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final approved = verdict.exercisePassed;
    return Container(
      padding: EdgeInsets.fromLTRB(t.space.l, t.space.m, t.space.l, t.space.l),
      decoration: _decoration(t),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._summary(t, approved),
          ..._startLine(t),
          ..._remarks(t),
          if (meters.isNotEmpty) ..._meterCards(),
          if (verdict.measures.isNotEmpty && onMeasure != null)
            ..._measureChips(t),
          if (playback case final strip?) ...[const ZGap(ZSpace.s), strip],
          const ZGap(ZSpace.m),
          ..._buttons(approved),
        ],
      ),
    );
  }

  /// O fundo e a borda do painel: de lado, a borda da esquerda e sem raio;
  /// embaixo, a de cima e o canto de cima arredondado.
  BoxDecoration _decoration(ZywnyTokens t) => BoxDecoration(
    color: t.colors.surface,
    border: side
        ? Border(left: BorderSide(color: t.colors.borderPanel))
        : Border(top: BorderSide(color: t.colors.borderPanel)),
    borderRadius: side
        ? null
        : BorderRadius.vertical(top: Radius.circular(t.radius.l)),
  );

  /// O veredito, grande e na cor do que aconteceu (verde: a rodada contou;
  /// âmbar: não contou, sem alarme), e sob ele o número que decide, com a
  /// porcentagem: "16 de 16 de primeira · 100%".
  List<Widget> _summary(ZywnyTokens t, bool approved) {
    final counted = approved || verdict.roundPassed;
    return [
      Text(
        approved ? 'Exercício aprovado!' : verdict.reason,
        style: t.text.title.copyWith(
          color: counted ? t.colors.good : t.colors.ok,
        ),
      ),
      const ZGap(ZSpace.xs),
      Text(
        '${result.hits} de ${result.total} de primeira · ${result.percent}%',
        style: t.text.body,
      ),
      if (_progressLine() case final line?) Text(line, style: t.text.caption),
      if (keyLine case final line?) Text(line, style: t.text.caption),
    ];
  }

  /// O retorno em frases que não vale nota (`RoundResult.remarks`, JZ11).
  List<Widget> _remarks(ZywnyTokens t) => [
    for (final line in result.remarks) ...[
      const ZGap(ZSpace.xs),
      Text(line, style: t.text.caption.copyWith(color: t.colors.ink)),
    ],
  ];

  /// A linha "Para a próxima" (EX22), se a origem a dá, e a do [notice] (AV01).
  List<Widget> _startLine(ZywnyTokens t) => [
    if (startLine case final line?) ...[
      const ZGap(ZSpace.xs),
      Text(line, style: t.text.caption.copyWith(color: t.colors.ink)),
    ],
    if (notice case final line?) ...[
      const ZGap(ZSpace.xs),
      Text(line, style: t.text.caption),
    ],
  ];

  /// Um cartão por medidor pedido (EX08): o nome, o número, a meta, a frase e
  /// se passou. Os compassos com problema levam à página deles.
  List<Widget> _meterCards() => [
    const ZGap(ZSpace.s),
    for (final meter in meters)
      _MeterCard(
        key: ValueKey('medidor-${meter.id}'),
        meter: meter,
        meta: _meterMeta(meter),
        onMeasure: onMeasure,
      ),
  ];

  /// A meta de um medidor, como o `pass` a escreveu.
  String? _meterMeta(MeterResult meter) {
    if (meter.id == 'swing') {
      return switch (meter.range ?? pass.swing) {
        (final from, final to) => 'faixa $from-$to%',
        // `swing: auto` sem nada para medir.
        null => 'faixa do andamento',
      };
    }
    if (meter.id == 'rubato') {
      final (from, to) = meter.range ?? pass.rubato!;
      return 'faixa $from-$to%';
    }
    if (meter.id == 'offbeat-accent') {
      return switch (meter.range ?? pass.offbeatAccent) {
        (final from, final to) => 'faixa $from-$to',
        null => null,
      };
    }
    final target = meter.target?.round();
    if (target == null) return null;
    return switch (meter.id) {
      'steadiness' || 'together' || 'click-return' => 'até $target ms',
      'click-turn' => 'até $target',
      'evenness' => 'até $target',
      'legato' || 'staccato' || 'dynamics' || 'pedal' => 'mínimo $target%',
      _ => 'mínimo $target',
    };
  }

  /// "Onde errou": um botão por compasso com erro, que leva a ele.
  List<Widget> _measureChips(ZywnyTokens t) {
    return [
      const ZGap(ZSpace.s),
      Text('Onde errou', style: t.text.caption),
      const ZGap(ZSpace.xs),
      Wrap(
        spacing: t.space.xs,
        runSpacing: t.space.xs,
        children: [
          for (final m in verdict.measures)
            ActionChip(
              key: ValueKey('erro-compasso-$m'),
              label: Text('compasso ${m + 1}'),
              visualDensity: VisualDensity.compact,
              onPressed: () => onMeasure!(m),
            ),
        ],
      ),
    ];
  }

  /// Um botão principal e, abaixo, as ações discretas numa linha só:
  /// aprovado, voltar (e tentar de novo); senão, tentar de novo, e o resto.
  List<Widget> _buttons(bool approved) {
    final primary = approved
        ? FilledButton(onPressed: onBack, child: Text(backLabel))
        : FilledButton(onPressed: onRetry, child: Text(retryLabel));
    return [
      primary,
      const ZGap(ZSpace.xs),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          if (onListenBack case final listen?)
            TextButton.icon(
              key: const ValueKey('ouvir-o-que-toquei'),
              onPressed: listen,
              icon: Icon(playingBack ? Icons.stop : Icons.hearing),
              label: Text(playingBack ? 'Parar' : 'Ouvir o que toquei'),
            ),
          if (onListenWritten case final listen?)
            TextButton(
              key: const ValueKey('ouvir-o-escrito'),
              onPressed: listen,
              child: const Text('Ouvir o escrito'),
            ),
          if (approved) TextButton(onPressed: onRetry, child: Text(retryLabel)),
          if (!approved && onRepeat != null)
            TextButton(onPressed: onRepeat, child: const Text('Tocar de novo')),
          if (!approved) TextButton(onPressed: onBack, child: Text(backLabel)),
        ],
      ),
    ];
  }
}

/// Um medidor no resumo (EX08): o nome, o número, a meta, a frase e um ícone
/// de passou, não passou ou sem dado (o medidor não reprova sem dado).
class _MeterCard extends StatelessWidget {
  const _MeterCard({
    super.key,
    required this.meter,
    required this.meta,
    this.onMeasure,
  });

  final MeterResult meter;
  final String? meta;
  final void Function(int index)? onMeasure;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final (icon, color) = switch (meter.passed) {
      true => (Icons.check_circle_outline, t.colors.good),
      false => (Icons.error_outline, t.colors.bad),
      null => (Icons.remove_circle_outline, t.colors.inkCaption),
    };
    return Padding(
      padding: EdgeInsets.only(bottom: t.space.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const ZGap.horizontal(ZSpace.s),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _heading(t),
                Text(meter.sentence, style: t.text.caption),
                if (meter.measures.isNotEmpty && onMeasure != null)
                  _measureChips(t),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// O nome, o número e a meta, numa linha.
  Widget _heading(ZywnyTokens t) => Row(
    children: [
      Text(PassCheck.meterName(meter.id), style: t.text.label),
      const ZGap.horizontal(ZSpace.s),
      Text(_valueText, style: t.text.caption.copyWith(color: t.colors.ink)),
      if (meta case final text?) ...[
        const ZGap.horizontal(ZSpace.xs),
        Text(text, style: t.text.caption),
      ],
    ],
  );

  /// O número com a unidade do medidor; `—` quando não há o que medir.
  String get _valueText {
    if (meter.value.isNaN) return '—';
    final value = meter.value.round();
    return switch (meter.id) {
      'steadiness' || 'together' || 'click-return' => '$value ms',
      'legato' || 'staccato' || 'dynamics' || 'pedal' || 'swing' => '$value%',
      _ => '$value',
    };
  }

  /// Os compassos com problema, cada um leva à página dele.
  Widget _measureChips(ZywnyTokens t) => Wrap(
    spacing: t.space.xs,
    children: [
      for (final m in meter.measures)
        ActionChip(
          key: ValueKey('${meter.id}-compasso-$m'),
          label: Text('compasso ${m + 1}'),
          visualDensity: VisualDensity.compact,
          onPressed: () => onMeasure!(m),
        ),
    ],
  );
}
