import 'package:flutter/material.dart';

import 'package:zywny_ui/zywny_ui.dart';

import '../practice/hand.dart';
import '../practice/study_mode.dart';
import 'side_panel.dart';
import 'widgets.dart';

/// Peças de tela do celular em paisagem — artboards `Celular*` do artefato
/// "zywny — interface de estudo": barra lateral de 84 px, selos de status do
/// treino e a gaveta "Opções de estudo" (botão ⋯). São só apresentação; quem
/// tem o estado (player, MIDI, motor de áudio) é `lib/main.dart`.

/// Largura da barra lateral (`width:84px` nos artboards).
const double kPhoneRailWidth = 84;

/// As chaves que o tutorial (`lib/tutorial/`) usa para apontar os botões da
/// barra lateral. Nulas fora dele: cada botão só leva a sua chave se houver.
class PhoneRailKeys {
  const PhoneRailKeys({
    this.play,
    this.listen,
    this.restart,
    this.measure,
    this.tempo,
    this.hand,
    this.options,
  });

  final GlobalKey? play;
  final GlobalKey? listen;
  final GlobalKey? restart;
  final GlobalKey? measure;
  final GlobalKey? tempo;
  final GlobalKey? hand;
  final GlobalKey? options;
}

class PhoneRail extends StatelessWidget {
  const PhoneRail({
    super.key,
    this.tourKeys,
    required this.playing,
    required this.onPlayPause,
    required this.measure,
    required this.totalMeasures,
    required this.tempoPercent,
    required this.handLabel,
    required this.onOptions,
    this.playIcon,
    this.playTooltip,
    this.onRestart,
    this.showRestart = true,
    this.onMeasureTap,
    this.onListen,
    this.listening = false,
    this.stageTempo,
    this.stageTempoCaption = 'da etapa',
    this.stageHand,
    this.onStageTap,
  });

  /// Para o tutorial apontar os botões; `null` fora dele.
  final PhoneRailKeys? tourKeys;

  final bool playing;

  /// `null` desabilita o botão (nenhuma partitura pronta para tocar).
  final VoidCallback? onPlayPause;
  final Widget? playIcon;
  final String? playTooltip;

  /// Volta ao começo (da música, do trecho em repetição ou da etapa);
  /// `null` desabilita o botão.
  final VoidCallback? onRestart;

  /// Mostra o botão de voltar ao começo (⏮). Uma tela que não o quer o desliga.
  final bool showRestart;

  /// Compasso atual (base 1) e total; `null` enquanto não há partitura.
  final int? measure;
  final int? totalMeasures;
  final VoidCallback? onMeasureTap;

  /// "Ouvir o trecho" da trilha (U03): `null` fora da trilha — sem botão.
  final VoidCallback? onListen;
  final bool listening;

  /// Modo trilha (U07): o andamento **da etapa** ("50%", ou "livre" no modo
  /// espera), só para ler — não abre nada — e sem o botão de mão, que a
  /// etapa decide. `null` = barra do treino livre.
  final String? stageTempo;
  final String stageTempoCaption;

  /// Mão da etapa (modo trilha), abreviada; `null` fora da trilha.
  final String? stageHand;

  /// Toque no andamento/mão da etapa: leva à lista de etapas, onde a etapa
  /// é escolhida — esses valores não se editam aqui, mas não ficam mudos.
  final VoidCallback? onStageTap;

  final int tempoPercent;
  final String handLabel;

  /// Andamento, mão e ⋯ abrem todos a mesma gaveta, como no artboard.
  final VoidCallback onOptions;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Container(
      width: kPhoneRailWidth,
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
      decoration: BoxDecoration(
        color: t.colors.panelSide,
        border: Border(left: BorderSide(color: t.colors.borderPanel)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _playButton(context),
          if (onListen != null)
            IconButton(
              key: tourKeys?.listen,
              tooltip: listening ? 'Parar de ouvir' : 'Ouvir o trecho',
              onPressed: onListen,
              iconSize: 22,
              visualDensity: VisualDensity.compact,
              color: t.colors.accentDark,
              icon: Icon(listening ? Icons.stop : Icons.hearing),
            ),
          if (showRestart)
            IconButton(
              key: tourKeys?.restart,
              tooltip: 'Reiniciar',
              onPressed: onRestart,
              iconSize: 24,
              visualDensity: VisualDensity.compact,
              color: t.colors.ink,
              icon: const Icon(Icons.skip_previous),
            ),
          _RailButton(
            key: tourKeys?.measure,
            top: measure == null ? '—' : '$measure',
            bottom: totalMeasures == null ? 'compasso' : 'de $totalMeasures',
            tooltip: 'Ir para compasso',
            onTap: onMeasureTap,
          ),
          ..._stageOrTrainingButtons(),
          IconButton(
            key: tourKeys?.options,
            tooltip: 'Mais opções',
            onPressed: onOptions,
            iconSize: 22,
            color: t.colors.iconQuiet,
            icon: const Icon(Icons.more_horiz),
          ),
        ],
      ),
    );
  }

  /// O botão de tocar (ou de pausar), com o ícone e o aviso que a tela manda.
  Widget _playButton(BuildContext context) => IconButton.filled(
    key: tourKeys?.play,
    tooltip: playTooltip ?? (playing ? 'Pausar' : 'Tocar'),
    onPressed: onPlayPause,
    style: IconButton.styleFrom(
      backgroundColor: context.zt.colors.accent,
      foregroundColor: context.zt.colors.onAccent,
      minimumSize: const Size(52, 52),
      maximumSize: const Size(52, 52),
    ),
    icon: playIcon ?? Icon(playing ? Icons.pause : Icons.play_arrow, size: 24),
  );

  /// Na trilha, a mão e o andamento da etapa (abrem as etapas); fora dela, o
  /// andamento e a mão do treino livre (abrem as opções).
  List<Widget> _stageOrTrainingButtons() {
    if (stageTempo case final tempo?) {
      return [
        // "Mão" em cima e a mão da etapa embaixo, como o botão do treino livre
        // ("Mão: ambas"); "mão da etapa" embaixo lia-se "Ambas mão da etapa".
        // A gaveta e o toque dizem que é a da etapa.
        if (stageHand case final hand?)
          _RailButton(
            key: tourKeys?.hand,
            top: 'Mão',
            bottom: hand,
            tooltip: 'Mão da etapa — ver etapas',
            onTap: onStageTap,
          ),
        _RailButton(
          key: tourKeys?.tempo,
          top: tempo,
          bottom: stageTempoCaption,
          tooltip: 'Andamento da etapa — ver etapas',
          onTap: onStageTap,
        ),
      ];
    }
    return [
      _RailButton(
        key: tourKeys?.tempo,
        top: '$tempoPercent%',
        bottom: 'andamento',
        tooltip: 'Andamento',
        onTap: onOptions,
      ),
      // "Mão" em cima e a mão embaixo: lê-se "Mão: ambas". Com a mão embaixo do
      // "Ambas" o botão lia-se "Ambas mão" (N19).
      _RailButton(
        key: tourKeys?.hand,
        top: 'Mão',
        bottom: handLabel,
        tooltip: 'Mão',
        onTap: onOptions,
      ),
    ];
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    super.key,
    required this.top,
    required this.bottom,
    required this.tooltip,
    required this.onTap,
  });

  final String top;
  final String bottom;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(t.radius.s),
        onTap: onTap,
        child: SizedBox(
          width: 64,
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                top,
                maxLines: 1,
                style: t.text.bodyStrong.copyWith(height: 1.15),
              ),
              Text(bottom, maxLines: 1, style: t.text.captionSmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// Altura da faixa de título do celular ([PhoneTitleBar]).
const double kPhoneTitleBarHeight = 40;

/// Abaixo desta largura de tela a barra do título encolhe o que pode (o
/// aviso do teclado vira ícone): um celular em pé. Deitado, o menor celular
/// tem 640.
const double kPhoneTitleBarCompactWidth = 600;

/// Faixa do topo da partitura no celular: voltar, o número e o título do
/// hino e, à direita, o que estiver em [trailing] (os selos do treino).
///
/// O artboard `CelularEstudo` só tem o botão de voltar sobre a partitura; o
/// título vem da barra de `Main` (desktop) — Source Serif 4 semibold sobre o
/// fundo das barras — encolhido para uma linha, que a altura em paisagem é
/// pouca. É uma faixa própria, e não um texto por cima da página, para nunca
/// cobrir a primeira pauta.
class PhoneTitleBar extends StatelessWidget {
  const PhoneTitleBar({
    super.key,
    required this.number,
    required this.title,
    required this.onBack,
    this.center,
    this.trailing = const [],
    this.backKey,
  });

  /// Número do hinário; `null` sem hino aberto.
  final int? number;
  final String title;
  final VoidCallback onBack;

  /// Bloco entre o título e os selos (a etapa da trilha, U01); título e
  /// bloco dividem o espaço e cortam com reticências, nada estoura.
  final Widget? center;
  final List<Widget> trailing;

  /// Para o tutorial apontar o botão de voltar; `null` fora dele.
  final GlobalKey? backKey;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Container(
      height: kPhoneTitleBarHeight,
      padding: const EdgeInsets.only(left: 6, right: 12),
      decoration: BoxDecoration(
        color: t.colors.panelSide,
        border: Border(bottom: BorderSide(color: t.colors.borderPanel)),
      ),
      child: Row(
        children: [
          IconButton(
            key: backKey,
            tooltip: 'Voltar à biblioteca',
            onPressed: onBack,
            iconSize: 22,
            visualDensity: VisualDensity.compact,
            color: t.colors.inkCaption,
            icon: const Icon(Icons.arrow_back),
          ),
          SizedBox(width: t.space.xs),
          if (number case final number?) ...[
            Text(
              '$number',
              style: t.text.bodyStrong.copyWith(
                color: t.colors.inkCaption,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            SizedBox(width: t.space.s),
          ],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.text.section,
            ),
          ),
          if (center case final center?) ...[
            SizedBox(width: t.space.m),
            Expanded(child: center),
          ],
          for (final widget in trailing) ...[
            SizedBox(width: t.space.s),
            widget,
          ],
        ],
      ),
    );
  }
}

/// Alto-falante da barra do título (U04): o estado do som de agora e um
/// toque para trocá-lo. [onPressed] `null` desabilita (treino em curso).
class PhoneSoundButton extends StatelessWidget {
  const PhoneSoundButton({
    super.key,
    required this.on,
    required this.tooltip,
    required this.onPressed,
    this.loading = false,
  });

  final bool on;
  final bool loading;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return IconButton(
      tooltip: tooltip,
      onPressed: loading ? null : onPressed,
      iconSize: 22,
      visualDensity: VisualDensity.compact,
      color: on ? t.colors.accentDark : t.colors.inkCaption,
      icon: loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(on ? Icons.volume_up : Icons.volume_off),
    );
  }
}

/// Aviso da trilha sem teclado conectado (U03): toque abre a lista de
/// dispositivos.
class PhoneKeyboardNotice extends StatelessWidget {
  const PhoneKeyboardNotice({
    super.key,
    required this.onTap,
    this.compact = false,
  });

  final VoidCallback onTap;

  /// Só o ícone (com a frase na dica): numa barra estreita, como a de um
  /// celular em pé, a frase não cabe ao lado do título.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    if (compact) {
      return IconButton(
        tooltip: 'Conecte o teclado para praticar',
        onPressed: onTap,
        iconSize: 18,
        visualDensity: VisualDensity.compact,
        color: t.colors.inkCaption,
        icon: const Icon(Icons.piano_off),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 210),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.piano_off, size: 18, color: t.colors.inkCaption),
            SizedBox(width: t.space.xs),
            Flexible(
              child: Text(
                'Conecte o teclado para praticar',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.text.captionSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Título da partitura na barra do desktop — o bloco central da barra de
/// `Main.dc.html`: título em Source Serif 4 20/600 e uma linha de legenda.
class ScoreTitle extends StatelessWidget {
  const ScoreTitle({super.key, required this.title, this.caption});

  final String title;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.text.section.copyWith(height: 1.1),
        ),
        if (caption case final caption?) ...[
          SizedBox(height: t.space.xxs),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.text.captionSmall,
          ),
        ],
      ],
    );
  }
}

/// Selo azul "Esperando · mão dir." (`CelularTreino`).
class PhoneStatusPill extends StatelessWidget {
  const PhoneStatusPill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: t.colors.accentSoft,
        borderRadius: BorderRadius.circular(t.radius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: t.colors.accent,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: t.space.xs),
          Text(
            text,
            style: t.text.captionSmall.copyWith(
              fontWeight: FontWeight.w600,
              color: t.colors.accentDark,
            ),
          ),
        ],
      ),
    );
  }
}

/// Contadores do treino: acertos (verde) e erros (×).
///
/// O artefato tem ainda um terceiro, âmbar; ele só existe no modo tempo real
/// (notas fora do tempo, T03) — sem esse modo, o modo espera só acerta ou
/// erra, então o contador âmbar não é desenhado.
class PhoneCountersPill extends StatelessWidget {
  const PhoneCountersPill({
    super.key,
    required this.correct,
    required this.mistakes,
  });

  final int correct;
  final int mistakes;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final bold = t.text.captionSmall.copyWith(
      fontWeight: FontWeight.w700,
      color: t.colors.ink,
    );
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: t.colors.card,
        borderRadius: BorderRadius.circular(t.radius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: t.colors.good,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: t.space.xs),
          Text('$correct', style: bold),
          SizedBox(width: t.space.m),
          Text(
            '×',
            style: t.text.body.copyWith(
              color: t.colors.bad,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          SizedBox(width: t.space.xs),
          Text('$mistakes', style: bold),
        ],
      ),
    );
  }
}

/// Selo de acertos do treino com resultado (U05): a porcentagem corrente,
/// na conta do resumo da etapa, e a [goalPercent] quando há meta. Verde a
/// partir da meta, âmbar abaixo; neutro sem meta ou sem nada avaliado ("—").
class PhoneScorePill extends StatelessWidget {
  const PhoneScorePill({
    super.key,
    required this.hits,
    required this.total,
    this.goalPercent,
  });

  final int hits;
  final int total;
  final int? goalPercent;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final percent = total == 0 ? null : hits * 100 ~/ total;
    final goal = goalPercent;
    final color = percent == null || goal == null
        ? t.colors.ink
        : (hits * 100 >= goal * total ? t.colors.good : t.colors.ok);
    const tabular = [FontFeature.tabularFigures()];
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: t.colors.card,
        borderRadius: BorderRadius.circular(t.radius.pill),
      ),
      alignment: Alignment.center,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: percent == null ? '—' : '$percent%',
              style: t.text.label.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: tabular,
              ),
            ),
            if (goal != null)
              TextSpan(
                text: ' · meta $goal%',
                style: t.text.captionSmall.copyWith(fontFeatures: tabular),
              ),
          ],
        ),
        maxLines: 1,
      ),
    );
  }
}

/// Gaveta "Opções de estudo" (`CelularPainel`): 400 px à direita sobre um
/// véu, com o que o artefato pede — modo, mão e andamento — e, embaixo, [children] para o que só o app real tem (som,
/// monitor MIDI, layout…).
class PhoneOptionsDrawer extends StatelessWidget {
  const PhoneOptionsDrawer({
    super.key,
    required this.mode,
    required this.onModeChanged,
    required this.hand,
    required this.onHandChanged,
    required this.tempoPercent,
    required this.onTempoChanged,
    required this.onClose,
    this.trailMode = false,
    this.top = const [],
    this.children = const [],
  });

  /// O modo de estudo do treino livre (U11): um seletor só, com uma linha
  /// explicando o escolhido. [onModeChanged] `null` o desabilita (treino
  /// rodando).
  final StudyMode mode;
  final ValueChanged<StudyMode>? onModeChanged;
  final Hand hand;
  final ValueChanged<Hand> onHandChanged;
  final int tempoPercent;
  final ValueChanged<int> onTempoChanged;
  final VoidCallback onClose;

  /// Na trilha o modo, a mão e o andamento são da etapa: a gaveta não os
  /// mostra (e abre pelo que vale: [top] e [children]).
  final bool trailMode;

  /// O que abre a gaveta, antes de modo/mão/andamento (a seção da trilha).
  final List<Widget> top;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PhoneSidePanel(
      title: 'Opções de estudo',
      onClose: onClose,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...top,
            if (!trailMode) ..._studyControls(context),
            ...children,
          ],
        ),
      ),
    );
  }

  /// Fora da trilha: o modo, a mão e o andamento (na trilha, quem manda é a
  /// etapa).
  List<Widget> _studyControls(BuildContext context) => [
    ..._modeControls(context),
    ..._handAndTempo(context),
  ];

  /// O modo de treino e a explicação dele.
  List<Widget> _modeControls(BuildContext context) {
    final t = context.zt;
    return [
      _Section(
        label: 'MODO',
        child: IgnorePointer(
          ignoring: onModeChanged == null,
          child: Opacity(
            opacity: onModeChanged == null ? 0.5 : 1,
            child: Segmented<StudyMode>(
              value: mode,
              options: StudyMode.values,
              labelOf: (m) => m.label,
              onChanged: (m) => onModeChanged?.call(m),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(mode.explanation, style: t.text.captionSmall),
      ),
    ];
  }

  /// A mão do treino e o andamento (a barra e o número).
  List<Widget> _handAndTempo(BuildContext context) {
    final t = context.zt;
    return [
      SizedBox(height: t.space.s),
      _Section(
        label: 'MÃO',
        child: Segmented<Hand>(
          value: hand,
          options: Hand.values,
          labelOf: (h) => h.label,
          onChanged: onHandChanged,
        ),
      ),
      SizedBox(height: t.space.s),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const _Caption('ANDAMENTO'),
          Text(
            '$tempoPercent%',
            style: t.text.caption.copyWith(color: t.colors.ink),
          ),
        ],
      ),
      Slider(
        value: tempoPercent.toDouble().clamp(25, 150),
        min: 25,
        max: 150,
        onChanged: (v) => onTempoChanged(v.round()),
      ),
    ];
  }
}

/// Linha de interruptor da gaveta (mesmo desenho de "Metrônomo" no artefato).
class PhoneToggleRow extends StatelessWidget {
  const PhoneToggleRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;

  /// `null` deixa o interruptor desabilitado.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: t.text.label.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// Slider com rótulo e valor da gaveta (mesmo desenho de "ANDAMENTO"):
/// [onChanged] a cada passo, [onChangeEnd] ao soltar — para o que só vale a
/// pena aplicar uma vez (regravar a partitura).
class PhoneSliderRow extends StatelessWidget {
  const PhoneSliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.formatValue,
    required this.onChanged,
    this.onChangeEnd,
    this.divisions,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String Function(double value) formatValue;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _Caption(label),
            Text(
              formatValue(value),
              style: t.text.caption.copyWith(color: t.colors.ink),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
          onChangeEnd: onChangeEnd,
        ),
      ],
    );
  }
}

/// Linha-botão da gaveta para o que não cabe num interruptor (abrir o
/// monitor MIDI, o painel de layout…).
class PhoneActionRow extends StatelessWidget {
  const PhoneActionRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return InkWell(
      borderRadius: BorderRadius.circular(t.radius.s),
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Icon(icon, size: 20, color: t.colors.iconQuiet),
            SizedBox(width: t.space.m),
            Expanded(
              child: Text(
                label,
                style: t.text.label.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Cabeçalho de um bloco extra da gaveta ("AVANÇADO", "SOM"…).
class PhoneSectionLabel extends StatelessWidget {
  const PhoneSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 2),
    child: _Caption(text),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Caption(label),
      SizedBox(height: context.zt.space.xs),
      child,
    ],
  );
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: context.zt.text.captionSmall.copyWith(
      fontWeight: FontWeight.w600,
      letterSpacing: 0.7,
    ),
  );
}
