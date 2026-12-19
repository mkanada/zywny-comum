// BL30a — a moldura do exercício no celular (`exercise_screen.dart`): a barra
// lateral da rodada vai de alto a baixo, como no hino; o cabeçalho ocupa só a
// largura da partitura. Tudo dentro da área segura, longe do recorte da câmera.
// Sem estado: a tela diz se o trilho aparece e passa os filhos.

import 'package:flutter/material.dart';
import 'package:zywny_comum/ui/phone_chrome.dart';
import 'package:zywny_ui/zywny_ui.dart';

class MolduraDoCelular extends StatelessWidget {
  const MolduraDoCelular({
    super.key,
    required this.appBar,
    required this.flow,
    required this.railShown,
    this.rail,
    this.options,
  });

  /// A barra do exercício (ver `barraDoExercicio`).
  final AppBar appBar;

  /// O corpo da rodada, abaixo da barra.
  final Widget flow;

  /// Se o trilho cabe agora: o corpo deixa a faixa dele livre à direita.
  final bool railShown;

  /// O trilho (`TrilhoDaRodada`), ou `null` quando não aparece.
  final Widget? rail;

  /// A gaveta "Opções de estudo", ou `null` quando está fechada.
  final Widget? options;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.zt.colors.surface,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.only(
                  right: railShown ? kPhoneRailWidth : 0,
                ),
                child: Column(
                  children: [
                    // A altura da barra inclui a segunda linha em pé (UX05).
                    SizedBox(
                      height: appBar.preferredSize.height,
                      child: appBar,
                    ),
                    Expanded(child: flow),
                  ],
                ),
              ),
            ),
            if (rail case final trilho?)
              Positioned(
                top: 0,
                right: 0,
                bottom: 0,
                width: kPhoneRailWidth,
                child: trilho,
              ),
            ?options,
          ],
        ),
      ),
    );
  }
}
