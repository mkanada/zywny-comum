// EC03 — o painel do Eco, no lugar da partitura durante a rodada. Um véu opaco
// (a cor do papel) cobre a partitura, que fica por baixo com todas as notas
// escondidas, e diz de quem é a vez: "Ouça" (o app toca o trecho) ou "Sua vez"
// (o aluno repete). Mostra também os tempos do compasso, "Trecho 3 de 8" e a
// fileira de trechos. Quem decide quando ele sai é `ExerciseRoundBody`: some com
// o resultado, e a partitura volta com as notas à vista.
//
// Recebe pelo construtor tudo o que lê (o player, a linha do tempo, a escada e as
// voltas da prática, o relógio e o plano). A escada e as voltas são as mesmas
// fontes do `PracticeCubit` (`repeatView` e `rewinds`), passadas como leituras:
// assim o teste monta o painel sem o motor de MIDI e de som.
import 'package:flutter/material.dart';
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_comum/practice/repeat_ladder.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'package:zywny_comum/leitura/course/exercise/echo_plan.dart';

import 'echo_panel_cubit.dart';
import 'echo_panel_state.dart';
import 'echo_panel_texts.dart';

/// O painel do Eco sobre a rodada. O [EchoPanelCubit] confere a música a cada
/// 50 ms (no relógio [clock]) e o painel só se refaz quando o estado muda.
class EchoPanelLayer extends StatelessWidget {
  const EchoPanelLayer({
    super.key,
    required this.player,
    required this.timeline,
    required this.repeat,
    required this.rewinds,
    required this.clock,
    required this.plan,
    required this.studentColor,
    this.phone = false,
  });

  /// O player da rodada (a posição da música).
  final ScorePlayer player;

  /// A linha do tempo da partitura da rodada.
  final ScoreTimeline timeline;

  /// A escada de repetição da prática (`PracticeCubit.repeatView`).
  final StateStreamable<RepeatStatus?> repeat;

  /// As voltas da prática (`PracticeCubit.rewinds`), lidas a cada tique.
  final Map<int, int> Function() rewinds;

  /// O relógio do app (CT05c): a conferência de 50 ms é dele.
  final AppClock clock;

  /// Os trechos do eco desta rodada.
  final EchoPlan plan;

  /// A cor da parte do aluno (a cor de "Sua vez").
  final Color studentColor;

  /// No celular, o texto e os desenhos são menores.
  final bool phone;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => EchoPanelCubit(
        player: player,
        timeline: timeline,
        repeat: repeat,
        rewinds: rewinds,
        clock: clock,
        plan: plan,
      )..start(),
      child: BlocBuilder<EchoPanelCubit, EchoPanelState>(
        builder: (context, state) => _EchoPanelView(
          state: state,
          studentColor: studentColor,
          phone: phone,
        ),
      ),
    );
  }
}

/// O desenho do painel num estado: um véu de papel com o centro e a fileira.
class _EchoPanelView extends StatelessWidget {
  const _EchoPanelView({
    required this.state,
    required this.studentColor,
    required this.phone,
  });

  final EchoPanelState state;
  final Color studentColor;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    final (icon, title, color) = _look(c);
    // Um toque no painel não chega à partitura por baixo.
    return AbsorbPointer(
      child: ColoredBox(
        color: c.surface,
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(phone ? t.space.l : t.space.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: phone ? 64 : 88, color: color),
                const ZGap(ZSpace.m),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: phone
                          ? t.text.title.fontSize
                          : t.text.display.fontSize,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                ),
                if (state.phase != EchoPhase.idle) ...[
                  const ZGap(ZSpace.l),
                  _Beats(lit: state.beat, count: state.beats, color: color),
                ],
                const ZGap(ZSpace.l),
                Text(
                  echoChunkText(state.chunk, state.chunkCount),
                  style: t.text.body.copyWith(
                    fontSize: phone
                        ? t.text.body.fontSize
                        : t.text.section.fontSize,
                    color: c.inkCaption,
                  ),
                ),
                const ZGap(ZSpace.m),
                _ChunkStrip(results: state.chunkResults),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// O ícone, o título e a cor de quem é a vez.
  (IconData, String, Color) _look(ZywnyColors c) => switch (state.phase) {
    EchoPhase.idle => (Icons.hearing, kEchoIntro, c.inkMuted),
    // O cinza do app na partitura (`kPracticeAppHandColor`) é claro demais para
    // um ícone sobre o papel branco (2:1); o cinza de legenda tem 6,5:1.
    EchoPhase.listen => (
      Icons.hearing,
      state.again ? kEchoListenAgain : kEchoListen,
      c.inkCaption,
    ),
    EchoPhase.play => (Icons.piano, kEchoPlay, studentColor),
  };
}

/// Os tempos do compasso: o que está aceso é o tempo atual.
class _Beats extends StatelessWidget {
  const _Beats({required this.lit, required this.count, required this.color});

  /// O tempo aceso (de 0), ou -1 se nenhum.
  final int lit;

  /// Quantos tempos o compasso tem.
  final int count;

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            margin: EdgeInsets.symmetric(horizontal: context.zt.space.xs),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i == lit ? color : Colors.transparent,
              border: Border.all(
                color: i == lit ? color : context.zt.colors.border,
                width: 2,
              ),
            ),
          ),
      ],
    );
  }
}

/// A fileira de trechos: cada um com o número e como está (feito de primeira,
/// feito com repetição, o atual, os que faltam).
class _ChunkStrip extends StatelessWidget {
  const _ChunkStrip({required this.results});

  final List<EchoChunkStatus> results;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: context.zt.space.xs,
      runSpacing: context.zt.space.xs,
      children: [
        for (var i = 0; i < results.length; i++)
          _ChunkBox(number: i + 1, status: results[i]),
      ],
    );
  }
}

class _ChunkBox extends StatelessWidget {
  const _ChunkBox({required this.number, required this.status});

  final int number;
  final EchoChunkStatus status;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    final (fill, ink, border) = switch (status) {
      EchoChunkStatus.pending => (c.chip, c.inkMuted, Colors.transparent),
      EchoChunkStatus.current => (c.accentSoft, c.accentDark, c.accentDark),
      EchoChunkStatus.clean => (c.good, c.surface, c.good),
      EchoChunkStatus.repeated => (c.surface, c.ink, c.ok),
    };
    return Semantics(
      label: 'Trecho $number, ${echoChunkStatusText(status)}',
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(t.radius.s),
          border: Border.all(color: border, width: 2),
        ),
        child: ExcludeSemantics(
          child: Text('$number', style: t.text.label.copyWith(color: ink)),
        ),
      ),
    );
  }
}
