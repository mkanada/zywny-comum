import 'dart:async';

import 'package:flutter/material.dart';

import '../feedback/z_banner.dart';
import '../feedback/z_confirm.dart';
import '../feedback/z_empty_state.dart';
import '../feedback/z_snack.dart';
import '../structure/z_card.dart';
import '../tokens/zywny_tokens.dart';
import 'z_catalog_specimen.dart';

/// A página Retorno do catálogo: o aviso fixo nos três tons, o estado vazio
/// dentro de um cartão, a mensagem curta e o diálogo de confirmar.
class CatalogFeedbackPage extends StatelessWidget {
  /// A página Retorno.
  const CatalogFeedbackPage({super.key});

  @override
  Widget build(BuildContext context) => ZCatalogPage(
    children: [
      ..._banners(),
      ..._emptyState(),
      ..._snack(context),
      ..._confirm(context),
    ],
  );

  /// Um aviso por tom; o de erro traz uma ação.
  List<Widget> _banners() => [
    const ZCatalogSpecimen(
      name: 'ZBanner (info)',
      child: ZBanner(message: 'O teclado está conectado.'),
    ),
    const ZCatalogSpecimen(
      name: 'ZBanner (warning)',
      child: ZBanner(
        message: 'O rascunho tem 2 problemas.',
        tone: ZBannerTone.warning,
      ),
    ),
    ZCatalogSpecimen(
      name: 'ZBanner (error)',
      child: ZBanner(
        message: 'O teclado desconectou.',
        tone: ZBannerTone.error,
        actionLabel: 'Reconectar',
        onAction: () {},
      ),
    ),
  ];

  /// O estado vazio com ação, dentro de um cartão.
  List<Widget> _emptyState() => [
    ZCatalogSpecimen(
      name: 'ZEmptyState (dentro de um ZCard)',
      child: ZCard(
        child: ZEmptyState(
          icon: Icons.library_music_outlined,
          message: 'Ainda não há músicas.',
          actionLabel: 'Acrescentar uma pasta',
          onAction: () {},
        ),
      ),
    ),
  ];

  /// O botão que mostra a mensagem curta.
  List<Widget> _snack(BuildContext context) => [
    ZCatalogSpecimen(
      name: 'showZSnack',
      child: OutlinedButton(
        onPressed: () => showZSnack(
          context,
          'Música acrescentada.',
          actionLabel: 'Desfazer',
          onAction: () {},
        ),
        child: const Text('Mostrar mensagem curta'),
      ),
    ),
  ];

  /// Os botões que abrem o diálogo, um deles destrutivo.
  List<Widget> _confirm(BuildContext context) => [
    ZCatalogSpecimen(
      name: 'showZConfirm',
      child: Wrap(
        spacing: context.zt.space.s,
        runSpacing: context.zt.space.s,
        children: [
          OutlinedButton(
            onPressed: () => unawaited(
              showZConfirm(
                context,
                const ZConfirm(title: 'Sair da aula?', confirmLabel: 'Sair'),
              ),
            ),
            child: const Text('Perguntar'),
          ),
          OutlinedButton(
            onPressed: () => unawaited(
              showZConfirm(
                context,
                const ZConfirm(
                  title: 'Apagar a música?',
                  message: 'O progresso dela some.',
                  confirmLabel: 'Apagar',
                  destructive: true,
                ),
              ),
            ),
            child: const Text('Perguntar (destrutivo)'),
          ),
        ],
      ),
    ),
  ];
}
