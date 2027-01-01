// BL30a — a barra do exercício (`exercise_screen.dart`): sair, o título, a
// rodada e o objetivo, e o "Use este exercício" quando a origem tem um texto
// para o curso. Sem estado: a tela monta o que mostrar e passa os callbacks.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../../exercise/course_use.dart';

import 'package:zywny_comum/leitura/course/ui/course_chrome.dart';

import '../course_use_dialog.dart';

/// O que a barra mostra e o que os botões fazem. [legenda] é a da rodada
/// ("rodada 2", ou "Em Sol maior · rodada 2 de 4"; `null` na tela que só toca, UX16
/// N6, que não tem rodada); [uso] é o texto do "Use este exercício" (`null` quando a
/// origem não tem um).
typedef BarraDoExercicio = ({
  String titulo,
  String objetivo,
  String? legenda,
  CourseUse? uso,
  VoidCallback aoSair,
});

/// O cabeçalho do exercício. É um `AppBar` de verdade (não um widget): o
/// `Scaffold` lê a altura dele, e a altura vem de [courseToolbarHeight] (e, em pé
/// e estreito, da segunda linha, [MetaDaBarra]; a moldura do celular lê a altura
/// do próprio `AppBar`).
AppBar barraDoExercicio(BuildContext context, BarraDoExercicio bar) {
  final emPe = barraEmPeEstreita(context);
  return AppBar(
    backgroundColor: context.zt.colors.panelSide,
    surfaceTintColor: Colors.transparent,
    // Deitado, o cabeçalho fica baixo: a partitura precisa da altura.
    toolbarHeight: courseToolbarHeight(context),
    automaticallyImplyLeading: false,
    leading: IconButton(
      tooltip: 'Sair do exercício',
      onPressed: bar.aoSair,
      icon: const Icon(Icons.close),
    ),
    // Em pé e estreito, o título ocupa a linha inteira: a legenda e a meta
    // descem para a segunda linha (UX05), e o espaço do meio some para o título
    // caber junto do botão de usar (360 pt, na fonte de teste, que é mais larga).
    titleSpacing: emPe ? 0 : null,
    title: Text(
      bar.titulo,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.zt.text.section,
    ),
    actions: [
      if (bar.uso case final uso?)
        IconButton(
          tooltip: 'Use este exercício',
          onPressed: () => unawaited(showCourseUseDialog(context, uso)),
          icon: const Icon(Icons.school_outlined),
        ),
      if (!emPe) LegendasDaBarra(legenda: bar.legenda, objetivo: bar.objetivo),
    ],
    bottom: emPe
        ? PreferredSize(
            preferredSize: Size.fromHeight(alturaDaMetaDaBarra(context)),
            child: MetaDaBarra(legenda: bar.legenda, objetivo: bar.objetivo),
          )
        : null,
  );
}

/// Em pé e estreito (celular na vertical, ou janela estreita e alta): a barra
/// põe a meta numa segunda linha, sob o título (UX05). Deitado, não muda.
bool barraEmPeEstreita(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width < 600 && size.height > size.width;
}

/// Altura da segunda linha da barra em pé: a legenda (uma linha) e a meta (até
/// duas), com o tamanho de letra do sistema.
double alturaDaMetaDaBarra(BuildContext context) {
  final escala = MediaQuery.textScalerOf(context)
      .scale(context.zt.text.caption.fontSize!);
  return 3 * escala * 1.4 + context.zt.space.s;
}

/// Recuo da segunda linha: o título começa logo depois do botão de sair (a
/// largura padrão do `AppBar`, sem o espaço do meio em pé).
const double _recuoDaMetaDaBarra = kToolbarHeight;

/// A segunda linha da barra em pé e estreita: a legenda ("rodada 2") e a meta
/// ("2 limpas para subir ao 34d"), inteiras, sob o título. A meta quebra em até
/// duas linhas; a altura vem de [alturaDaMetaDaBarra].
class MetaDaBarra extends StatelessWidget {
  const MetaDaBarra({super.key, required this.legenda, required this.objetivo});

  /// A legenda da rodada; `null` não mostra a linha (UX16, N6).
  final String? legenda;
  final String objetivo;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _recuoDaMetaDaBarra,
        0,
        t.space.l,
        t.space.s,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (legenda case final texto?)
            Text(
              texto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.text.caption,
            ),
          Text(
            objetivo,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.text.caption,
          ),
        ],
      ),
    );
  }
}

/// A rodada e o objetivo, à direita da barra. Dividem no máximo 60% da largura:
/// sem esse limite, as ações tomam a barra toda e o título ("Leitura 1a") some.
/// Cada texto usa só o que precisa, sem `Center` (que ocupava todo o espaço que
/// recebia e deixava as legendas com 60% sempre, UX21 E28): a rodada até 25%; a
/// meta, o que sobra dos 60%. Com o tom ("Em Sol maior · rodada 2 de 4"), as
/// legendas cortam com reticências no espaço que têm.
class LegendasDaBarra extends StatelessWidget {
  const LegendasDaBarra({
    super.key,
    required this.legenda,
    required this.objetivo,
  });

  /// A legenda da rodada; `null` não mostra o pedaço (UX16, N6).
  final String? legenda;
  final String objetivo;

  @override
  Widget build(BuildContext context) {
    final largura = MediaQuery.sizeOf(context).width;
    final t = context.zt;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: largura * 0.6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (legenda case final texto?)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: largura * 0.25),
              child: Padding(
                padding: EdgeInsets.only(right: t.space.xs),
                child: Text(
                  texto,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.text.caption,
                ),
              ),
            ),
          Flexible(
            child: Padding(
              padding: EdgeInsets.only(right: t.space.m),
              child: Text(
                objetivo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.text.captionSmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
