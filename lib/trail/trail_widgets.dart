// J05 — Faixa da trilha e resumo da etapa (só apresentação; o estado mora
// em `TrailCubit`, e quem tem player/MIDI/motor é `lib/main.dart`).
//
// A faixa é fina e de altura fixa: sobre a partitura ela não muda a caixa
// (que dispararia re-render) — ver o comentário sobre `_onBoxSize` em
// `lib/main.dart`.
library;

import 'package:flutter/material.dart';

import 'package:zywny_library/library_term_scope.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../ui/phone_chrome.dart' show kPhoneTitleBarHeight;
import '../practice/measure_text.dart';
import '../practice/review_button.dart';
import '../ui/side_panel.dart';
import 'stage_result.dart' show StagePass, StageResult, kTrailPassAccuracy;
import 'trail_cubit.dart' show ReinforcementView;
import 'trail_plan.dart';
import 'trail_progress.dart' show StageState, TrailProgress, TrailResume;
import 'trail_stage.dart' show kTrailMinMeasures;

/// "Trecho 2/6 · Notas juntas" (fase final: "Fase final · …").
String trailStripText(TrailPlan plan, TrailStageOfStrip stage) =>
    trailStripTextFor(plan.segmentCount, stage.segment, stage.label);

/// Núcleo testável do texto da faixa (sem depender de `TrailStage`).
String trailStripTextFor(int segmentCount, int? segment, String label) =>
    segment == null
    ? 'Fase final · $label'
    : 'Trecho ${segment + 1}/$segmentCount · $label';

/// Estado da etapa na faixa: melhor % da aprovada, "pulada", nada se
/// pendente.
String trailStateText(TrailProgress progress, String stageId) {
  final record = progress.records[stageId];
  return switch (record?.state) {
    StageState.aprovada => '${record!.best}%',
    StageState.pulada => 'pulada',
    _ => '',
  };
}

/// Só o que a faixa precisa de uma etapa (para testes sem plano real).
class TrailStageOfStrip {
  const TrailStageOfStrip({required this.segment, required this.label});

  final int? segment;
  final String label;
}

/// A informação da trilha na barra do título do celular (U01): etapa, estado
/// e um "▾" que avisa que toca para abrir a gaveta. Sem [onTap] (trilha
/// indisponível) é só texto. Não ocupa área da partitura.
class TrailTitleChip extends StatelessWidget {
  const TrailTitleChip({
    super.key,
    required this.text,
    this.stateText = '',
    this.onTap,
  });

  final String text;
  final String stateText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: kPhoneTitleBarHeight,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: text, style: t.text.label),
              if (stateText.isNotEmpty)
                TextSpan(text: ' · $stateText', style: t.text.captionSmall),
              if (onTap != null)
                TextSpan(text: ' ▾', style: t.text.captionSmall),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

/// O que o resumo devolve: o botão que o aluno tocou. [review] fica na
/// etapa e abre a revisão das notas erradas na partitura.
enum StageSummaryAction { next, retry, skip, train, review }

/// O que o resumo de uma etapa mostra: a etapa, o resultado, os compassos com
/// erro e o que a revisão e o treino de blocos oferecem.
class StageSummaryInfo {
  const StageSummaryInfo({
    required this.stageRef,
    required this.result,
    required this.badLogical,
    required this.isLast,
    this.blockCount,
    this.reviewCount = 0,
    this.reviewHasSides = false,
  });

  /// O nome da etapa (ex.: "Trecho 1/3").
  final String stageRef;

  /// O resultado da passada.
  final StageResult result;

  /// Os compassos lógicos com erro, para a legenda.
  final List<int> badLogical;

  /// A última etapa da trilha: o botão diz "Concluir".
  final bool isLast;

  /// Fase final reprovada com reforço (J07): o botão principal treina os
  /// blocos em vez de tentar de novo.
  final int? blockCount;

  /// Notas erradas guardadas para a revisão na partitura (0 esconde o botão).
  final int reviewCount;

  /// Se alguma nota de revisão foi fora do tempo (a legenda dos lados).
  final bool reviewHasSides;
}

/// O resumo da etapa, numa folha inferior ou (com [sidePanel]) na lateral.
/// No celular o resumo entra pela lateral e deixa a pauta (com os compassos de
/// erro marcados) à vista; fora dele, a folha inferior de sempre (U18).
Future<StageSummaryAction?> showStageSummary(
  BuildContext context,
  StageSummaryInfo info, {
  bool sidePanel = false,
}) {
  return showSheetOrSidePanel<StageSummaryAction>(
    context,
    sidePanel: sidePanel,
    title: 'Resumo da etapa',
    builder: (context) => sheetBody(
      sidePanel: sidePanel,
      child: _stageSummaryBody(context, info),
    ),
  );
}

/// O conteúdo do resumo: o resultado, os compassos com erro, a revisão e as
/// ações.
Widget _stageSummaryBody(BuildContext context, StageSummaryInfo info) {
  final t = context.zt;
  final result = info.result;
  final passed = result.passed;
  final goal = (kTrailPassAccuracy * 100).round();
  final badLogical = info.badLogical;
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(info.stageRef, style: TextStyle(color: t.colors.inkCaption)),
      const ZGap(ZSpace.xs),
      Text(
        '${result.percent}%',
        style: t.text.title.copyWith(fontSize: kZTypeScale.last),
      ),
      Text(
        passed ? 'Aprovado · meta $goal%' : 'Precisa de $goal% para passar',
        style: t.text.bodyStrong.copyWith(
          color: passed ? t.colors.good : t.colors.bad,
        ),
      ),
      const ZGap(ZSpace.s),
      Text(
        result.nothingToPlay
            ? 'Esta mão não tem notas neste trecho.'
            : badLogical.isEmpty
            ? 'Nenhum compasso com erro.'
            : 'Erros ${badLogical.length == 1 ? 'no compasso' : 'nos compassos'} '
                  '${joinMeasureNumbers(badLogical)} — marcados na partitura.',
      ),
      const ZGap(ZSpace.m),
      if (info.reviewCount > 0)
        ...reviewButton(
          hasSides: info.reviewHasSides,
          onPressed: () => Navigator.pop(context, StageSummaryAction.review),
        ),
      ..._summaryActions(context, info),
    ],
  );
}

/// As ações do resumo. Passou: a próxima (ou concluir) e repetir. Não passou:
/// treinar os blocos (ou tentar de novo) e pular a etapa.
List<Widget> _summaryActions(BuildContext context, StageSummaryInfo info) {
  if (info.result.passed) {
    return [
      FilledButton(
        onPressed: () => Navigator.pop(context, StageSummaryAction.next),
        child: Text(info.isLast ? 'Concluir' : 'Próxima etapa'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, StageSummaryAction.retry),
        child: const Text('Repetir'),
      ),
    ];
  }
  final blockCount = info.blockCount;
  return [
    if (blockCount != null)
      FilledButton(
        onPressed: () => Navigator.pop(context, StageSummaryAction.train),
        child: Text('Treinar os trechos com erro ($blockCount)'),
      )
    else
      FilledButton(
        onPressed: () => Navigator.pop(context, StageSummaryAction.retry),
        child: const Text('Tentar de novo'),
      ),
    TextButton(
      onPressed: () => _askSkipStage(context),
      child: const Text('Pular etapa'),
    ),
  ];
}

/// Pede a confirmação de pular a etapa; se o aluno confirma, o resumo devolve
/// `skip`.
Future<void> _askSkipStage(BuildContext context) async {
  final skip = await showZConfirm(
    context,
    const ZConfirm(
      title: 'Pular etapa?',
      message: 'A etapa fica marcada como pulada.',
      confirmLabel: 'Pular',
      cancelLabel: 'Continuar aqui',
    ),
  );
  if (skip && context.mounted) {
    Navigator.pop(context, StageSummaryAction.skip);
  }
}

/// O que a conclusão devolve: para onde o aluno vai.
enum TrailConclusionAction { library, free }

/// Tela de conclusão (J07): a `final.100` aprovada conclui a trilha.
Future<TrailConclusionAction?> showTrailConclusion(
  BuildContext context, {
  bool sidePanel = false,
}) {
  return showSheetOrSidePanel<TrailConclusionAction>(
    context,
    sidePanel: sidePanel,
    title: 'Trilha concluída',
    builder: (context) => sheetBody(
      sidePanel: sidePanel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Trilha concluída!', style: context.zt.text.display),
          const ZGap(ZSpace.xs),
          const Text('A música inteira a 100% foi aprovada.'),
          const ZGap(ZSpace.m),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, TrailConclusionAction.library),
            child: const Text('Voltar à biblioteca'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, TrailConclusionAction.free),
            child: const Text('Continuar em treino livre'),
          ),
        ],
      ),
    ),
  );
}

/// Confirmação curta antes de zerar a trilha (troca de N, reinício).
Future<bool> confirmTrailReset(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) => showZConfirm(
  context,
  ZConfirm(title: title, message: message, confirmLabel: confirmLabel),
);

/// Gaveta da trilha (J06): todos os trechos e etapas agrupados, com estado
/// de cada uma. Abre com um toque na faixa; em paisagem é uma coluna lateral
/// rolável como a gaveta de opções.
class TrailDrawer extends StatelessWidget {
  const TrailDrawer({
    super.key,
    required this.plan,
    required this.progress,
    required this.selectedId,
    required this.currentId,
    required this.onClose,
    required this.onSelectStage,
    required this.onSkipCurrent,
    required this.onRestartTrail,
    this.onRepeatStage,
    this.blocks = const [],
    this.footer,
    this.alsoStudied,
  });

  final TrailPlan plan;
  final TrailProgress progress;

  /// Etapa que a faixa mostra (`null` com a trilha concluída).
  final String? selectedId;

  /// Primeira pendente (`null` com a trilha concluída).
  final String? currentId;
  final VoidCallback onClose;
  final ValueChanged<String> onSelectStage;
  final VoidCallback onSkipCurrent;
  final VoidCallback onRestartTrail;

  /// Repetir uma etapa já feita (aprovada ou pulada): seleciona e já começa.
  /// `null` (etapa rodando): sem o botão.
  final ValueChanged<String>? onRepeatStage;

  /// Blocos de reforço à vista (J07): o grupo "Fase final" os lista
  /// enquanto existirem (só leitura — roda-se pela faixa).
  final List<ReinforcementView> blocks;

  /// Acima de "Reiniciar trilha": a legenda das cores do treino (U08).
  final Widget? footer;

  /// Embaixo do progresso: "Também estudada: original, 3 de 8 etapas" quando
  /// a música tem trilha em outro tom (fase Q).
  final String? alsoStudied;

  @override
  Widget build(BuildContext context) {
    return PhoneSidePanel(
      title: 'Trilha de estudo',
      onClose: onClose,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _progressHeader(context),
          if (currentId != null)
            OutlinedButton.icon(
              onPressed: onSkipCurrent,
              icon: const Icon(Icons.skip_next, size: 18),
              label: const Text('Pular etapa atual'),
            ),
          Expanded(
            child: ListView(
              children: [
                for (var seg = 0; seg < plan.segmentCount; seg++)
                  _segmentGroup(context, seg),
                _finalGroup(context),
              ],
            ),
          ),
          if (footer case final footer?)
            Padding(padding: const EdgeInsets.only(top: 6), child: footer),
          _restartButton(context),
        ],
      ),
    );
  }

  /// O todo, à vista: quantas etapas da trilha já foram feitas (e o texto do
  /// outro tom, se há).
  Widget _progressHeader(BuildContext context) {
    final t = context.zt;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TrailProgressBar(
            done: progress.doneCount(plan),
            skipped: progress.skipped,
            total: plan.stages.length,
            height: 6,
          ),
          const ZGap(ZSpace.xs),
          Text(
            trailProgressText(
              done: progress.doneCount(plan),
              total: plan.stages.length,
              skipped: progress.skipped,
            ),
            style: t.text.captionSmall,
          ),
          if (alsoStudied case final text?)
            Text(text, style: t.text.captionSmall),
        ],
      ),
    );
  }

  /// Reiniciar a trilha, depois de confirmar (o progresso volta a zero).
  Widget _restartButton(BuildContext context) {
    final term = LibraryTermScope.of(context);
    return TextButton.icon(
      onPressed: () async {
        final ok = await confirmTrailReset(
          context,
          title: 'Reiniciar trilha?',
          message:
              'O progresso ${term.deste} ${term.singular} volta a zero. '
              'Só ${term.este} ${term.singular}.',
          confirmLabel: 'Reiniciar',
        );
        if (ok) onRestartTrail();
      },
      icon: const Icon(Icons.restart_alt, size: 18),
      label: const Text('Reiniciar trilha'),
    );
  }

  Widget _segmentGroup(BuildContext context, int seg) {
    final t = context.zt;
    final stages = [
      for (final s in plan.stages)
        if (s.segment == seg) s,
    ];
    if (stages.isEmpty) return const SizedBox.shrink();
    final first = stages.first;
    final done = stages
        .where((s) => progress.stateOf(s.id) != StageState.pendente)
        .length;
    return ExpansionTile(
      initiallyExpanded: stages.any((s) => s.id == currentId),
      title: Text(
        'Trecho ${seg + 1} · compassos ${first.first + 1}–${first.last + 1} '
        '· $done/${stages.length}',
        style: t.text.label,
      ),
      children: [for (final s in stages) _stageRow(context, s.id, s.label)],
    );
  }

  Widget _stageRow(BuildContext context, String id, String label) {
    final t = context.zt;
    final open = progress.isOpen(plan, id);
    final record = progress.records[id];
    final state = record?.state ?? StageState.pendente;
    final look = _stageLook(id, open, state, record?.best);
    final repeat = onRepeatStage;
    final canRepeat = open && state != StageState.pendente && repeat != null;
    final trailingText = look.trailing.isEmpty
        ? null
        : Text(look.trailing, style: t.text.captionSmall);
    final iconColor = switch (look.icon) {
      Icons.check_circle => t.colors.good,
      Icons.play_arrow => t.colors.accentDark,
      _ => t.colors.inkCaption,
    };
    return ListTile(
      dense: true,
      enabled: open,
      leading: Icon(look.icon, size: 20, color: iconColor),
      title: Text(label, style: t.text.caption.copyWith(color: t.colors.ink)),
      trailing: canRepeat
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?trailingText,
                IconButton(
                  tooltip: 'Repetir etapa',
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  color: t.colors.accentDark,
                  onPressed: () => repeat(id),
                  icon: const Icon(Icons.replay),
                ),
              ],
            )
          : trailingText,
      onTap: open ? () => onSelectStage(id) : null,
    );
  }

  /// O ícone e o texto de uma etapa: cadeado se está fechada; a nota se
  /// foi aprovada; "pulada"; "atual" se é a da vez; senão, um círculo vazio.
  /// A cor do ícone sai do ícone, em [_stageRow].
  ({IconData icon, String trailing}) _stageLook(
    String id,
    bool open,
    StageState state,
    int? best,
  ) {
    if (!open) return (icon: Icons.lock, trailing: '');
    if (state == StageState.aprovada) {
      return (icon: Icons.check_circle, trailing: '$best%');
    }
    if (state == StageState.pulada) {
      return (icon: Icons.skip_next, trailing: 'pulada');
    }
    if (id == currentId) {
      return (icon: Icons.play_arrow, trailing: 'atual');
    }
    return (icon: Icons.circle_outlined, trailing: '');
  }

  Widget _finalGroup(BuildContext context) {
    final t = context.zt;
    final finals = [
      for (final s in plan.stages)
        if (s.segment == null) s,
    ];
    if (finals.isEmpty && blocks.isEmpty) {
      // J07 faz a fase final funcionar; até lá, só o grupo à vista.
      return ListTile(
        dense: true,
        enabled: false,
        title: Text(
          'Fase final',
          style: t.text.caption.copyWith(color: t.colors.ink),
        ),
        trailing: Text(
          'em breve',
          style: t.text.captionSmall.copyWith(color: t.colors.ink),
        ),
      );
    }
    final done = finals
        .where((s) => progress.stateOf(s.id) != StageState.pendente)
        .length;
    return ExpansionTile(
      initiallyExpanded:
          finals.any((s) => s.id == currentId) || blocks.isNotEmpty,
      title: Text(
        finals.isEmpty ? 'Fase final' : 'Fase final · $done/${finals.length}',
        style: t.text.label,
      ),
      children: [
        for (final s in finals) _stageRow(context, s.id, s.label),
        for (var i = 0; i < blocks.length; i++) _blockRow(context, i),
      ],
    );
  }

  Widget _blockRow(BuildContext context, int index) {
    final t = context.zt;
    final block = blocks[index];
    final String trailing;
    final IconData icon;
    if (block.state == StageState.aprovada) {
      trailing = 'aprovada';
      icon = Icons.check_circle;
    } else if (block.state == StageState.pulada) {
      trailing = 'pulada';
      icon = Icons.skip_next;
    } else if (block.isCurrent) {
      trailing = 'atual';
      icon = Icons.play_arrow;
    } else {
      trailing = '';
      icon = Icons.circle_outlined;
    }
    return ListTile(
      dense: true,
      enabled: false,
      leading: Icon(icon, size: 20, color: t.colors.inkCaption),
      title: Text(
        'Reforço ${index + 1} · compassos ${block.first + 1}–${block.last + 1}',
        style: t.text.caption.copyWith(color: t.colors.ink),
      ),
      trailing: trailing.isEmpty
          ? null
          : Text(
              trailing,
              style: t.text.captionSmall.copyWith(color: t.colors.ink),
            ),
    );
  }
}

/// Barra fina do progresso da trilha (U13): as feitas em [kAccent] e, dentro
/// delas, as puladas num tom mais claro, sobre o fundo. Só desenho: o
/// número vem escrito ao lado, a cor não carrega a informação sozinha.
class TrailProgressBar extends StatelessWidget {
  const TrailProgressBar({
    super.key,
    required this.done,
    required this.skipped,
    required this.total,
    this.width,
    this.height = 4,
  });

  /// Feitas (aprovadas + puladas) e, delas, quantas foram puladas.
  final int done;
  final int skipped;
  final int total;
  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    final total = this.total <= 0 ? 1 : this.total;
    final skip = skipped.clamp(0, done);
    final approved = (done - skip).clamp(0, total);
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: ColoredBox(
          color: c.borderSoft,
          child: Row(
            // Sem isto as fatias (ColoredBox sem filho) encolhem a altura 0 e
            // a barra aparece vazia.
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (approved > 0)
                Expanded(
                  flex: approved,
                  child: ColoredBox(color: c.accent),
                ),
              if (skip > 0)
                Expanded(
                  flex: skip,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      border: Border.symmetric(
                        horizontal: BorderSide(color: c.accent),
                      ),
                    ),
                  ),
                ),
              if (total - approved - skip > 0)
                Spacer(flex: (total - approved - skip).clamp(0, total)),
            ],
          ),
        ),
      ),
    );
  }
}

/// "13 de 75 etapas · 1 pulada" (U13).
String trailProgressText({
  required int done,
  required int total,
  required int skipped,
}) =>
    '$done de $total etapas'
    '${skipped > 0 ? ' · $skipped ${skipped == 1 ? 'pulada' : 'puladas'}' : ''}';

/// Seletor de compassos por trecho (J06): `- N +`, de 3 ao máximo.
class TrailNSelector extends StatelessWidget {
  const TrailNSelector({
    super.key,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Compassos por trecho da trilha',
            style: t.text.label.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
        IconButton(
          tooltip: 'Menos compassos por trecho',
          onPressed: value > kTrailMinMeasures
              ? () => onChanged(value - 1)
              : null,
          iconSize: 20,
          color: t.colors.iconQuiet,
          icon: const Icon(Icons.remove),
        ),
        Text('$value', style: t.text.bodyStrong),
        IconButton(
          tooltip: 'Mais compassos por trecho',
          onPressed: value < max ? () => onChanged(value + 1) : null,
          iconSize: 20,
          color: t.colors.iconQuiet,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// Onde o hino parou, para o cartão "Continuar" (J09).
String trailResumeText(TrailResume resume) => resume.segment == null
    ? 'Fase final · ${resume.label}'
    : 'Trecho ${resume.segment! + 1}/${resume.segments} · ${resume.label}';
