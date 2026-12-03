// O recuo das barras do sistema nos lados e no fim da tela (UX20): a barra de
// botões do Android fica por cima do app, embaixo (celular em pé) ou à direita
// ou à esquerda (deitado). O conteúdo de cada tela fica dentro desse recuo; o
// fundo do `Scaffold` continua até a borda. O topo é da AppBar.
//
// Quem soma o recuo do fim à mão (a folga de uma lista) usa
// `MediaQuery.paddingOf(context).bottom`, que aqui dentro já é zero; o
// `viewPaddingOf` não muda dentro do `SafeArea` e recuaria duas vezes.

import 'package:flutter/material.dart';

/// O recuo das barras do sistema nos lados e no fim; o topo é da AppBar.
class ZSafeSides extends StatelessWidget {
  /// Põe [child] dentro do recuo dos lados e do fim.
  const ZSafeSides({super.key, required this.child});

  /// O conteúdo que fica dentro do recuo.
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(top: false, child: child);
}
