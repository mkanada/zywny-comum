// O diálogo "Use este exercício" (issue 4): o bloco do curso, selecionável, com
// Copiar (o texto) e Compartilhar (o texto e os arquivos que ele cita). A lista de ids
// da parte do aluno vem recolhida na tela (UX16, N12, "Mostrar tudo" a abre); Copiar e
// Compartilhar levam o bloco inteiro.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../exercise/course_use.dart';

import 'package:zywny_comum/leitura/course/ui/course_chrome.dart'
    show courseCompactHeader;
import 'package:zywny_comum/leitura/course/ui/course_use_cubit.dart';

/// Mostra [use] num diálogo. Sai com "Fechar" ou tocando fora.
Future<void> showCourseUseDialog(BuildContext context, CourseUse use) {
  return showDialog<void>(
    context: context,
    builder: (_) => BlocProvider(
      create: (_) => CourseUseCubit(),
      child: _CourseUseDialog(use: use),
    ),
  );
}

class _CourseUseDialog extends StatelessWidget {
  const _CourseUseDialog({required this.use});

  final CourseUse use;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: use.text));
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(const SnackBar(content: Text('Texto copiado')));
  }

  Future<void> _share(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: use.text,
          subject: 'Exercício para o curso',
          files: [
            for (final file in use.files)
              XFile.fromData(
                file.bytes,
                name: file.name,
                mimeType: file.mimeType,
              ),
          ],
        ),
      );
    } on Object {
      // Sem folha de compartilhar neste aparelho: o texto continua copiável.
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Não deu para compartilhar aqui. Copie o texto.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Deitado (UX18, N23): o diálogo usa a altura da tela e rola uma vez só. O
    // `AlertDialog` tinha rolagem própria por dentro e, com o inset de 40 px, uns
    // 200 dp para o bloco: só 6 linhas à vista.
    if (courseCompactHeader(context)) return _deitado(context);
    return AlertDialog(
      title: const Text('Use este exercício'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(child: _body(context)),
      ),
      actions: _acoes(context),
    );
  }

  /// O diálogo deitado: título, o corpo numa rolagem só, e as ações embaixo.
  /// Ocupa a altura da tela menos uma margem de 12 dp de cada lado.
  Widget _deitado(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final theme = Theme.of(context);
    final t = context.zt;
    return Dialog(
      insetPadding: EdgeInsets.all(t.space.m),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: size.height - 2 * t.space.m,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                t.space.xl,
                t.space.l,
                t.space.xl,
                0,
              ),
              child: Text(
                'Use este exercício',
                style: theme.textTheme.titleLarge,
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  t.space.xl,
                  t.space.m,
                  t.space.xl,
                  t.space.s,
                ),
                child: _body(context),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(t.space.s, 0, t.space.s, t.space.s),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                children: _acoes(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Copiar, Compartilhar e Fechar (o mesmo nos dois tamanhos de tela).
  List<Widget> _acoes(BuildContext context) => [
    TextButton(onPressed: () => _copy(context), child: const Text('Copiar')),
    TextButton(
      onPressed: () => _share(context),
      child: const Text('Compartilhar'),
    ),
    TextButton(
      onPressed: () => Navigator.of(context).pop(),
      child: const Text('Fechar'),
    ),
  ];

  /// O texto para colar, em destaque (com a lista de ids recolhida, se o bloco a
  /// tem), e os avisos do que não coube no formato.
  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<CourseUseCubit, CourseUseState>(
      builder: (context, state) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Para professores: cole este bloco na lição do seu curso.',
            style: theme.textTheme.bodyMedium,
          ),
          const ZGap(ZSpace.xs),
          Text(
            'A lição é um arquivo .md na pasta lessons do curso.',
            style: theme.textTheme.bodySmall,
          ),
          const ZGap(ZSpace.m),
          _blockView(context, theme, state),
          if (use.shortText != null) _toggle(context, state),
          for (final note in [
            if (use.shortText != null)
              'A lista de notas da parte do aluno pode ficar recolhida aqui. '
                  'Copiar e Compartilhar levam o bloco inteiro.',
            ...use.notes,
          ]) ...[
            const ZGap(ZSpace.s),
            Text(note, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }

  /// O bloco na tela: recolhido (`shortText`) enquanto o aluno não abre a lista.
  Widget _blockView(
    BuildContext context,
    ThemeData theme,
    CourseUseState state,
  ) {
    final short = use.shortText;
    final mostrado = short != null && !state.mostrarTudo ? short : use.text;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(context.zt.radius.s),
      ),
      child: Padding(
        padding: EdgeInsets.all(context.zt.space.m),
        child: SelectableText(
          mostrado,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: context.zt.text.caption.fontSize,
          ),
        ),
      ),
    );
  }

  /// "Mostrar tudo" e "Recolher": abre ou fecha a lista de ids.
  Widget _toggle(BuildContext context, CourseUseState state) => Align(
    alignment: Alignment.centerRight,
    child: TextButton(
      onPressed: () => context.read<CourseUseCubit>().alternar(),
      child: Text(state.mostrarTudo ? 'Recolher' : 'Mostrar tudo'),
    ),
  );
}
