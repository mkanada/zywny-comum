import 'package:flutter/material.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../ui/brand.dart';
import 'splash_cubit.dart';

/// Splash "C — Varsóvia, 1816" do artefato "Zywny — Ícone e Splash": vinho,
/// o Z itálico do ícone, o lema e a homenagem a Wojciech Żywny. O artefato
/// desenha em retrato; como o app roda em paisagem no celular, aqui o Z fica
/// ao lado do texto quando a tela é mais larga que alta. As cores e os tipos
/// são os da marca (`ui/brand.dart`).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: kBrandWine,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final landscape = box.maxWidth > box.maxHeight;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                36,
                landscape ? 20 : 88,
                36,
                landscape ? 20 : 56,
              ),
              child: Column(
                children: [
                  const _Label(),
                  Expanded(
                    child: Center(
                      child: landscape
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const MonogramZ(size: 170),
                                const ZGap.horizontal(ZSpace.xxl),
                                Flexible(child: _Words(landscape: true)),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const MonogramZ(size: 200),
                                const ZGap(ZSpace.l),
                                _Words(landscape: false),
                              ],
                            ),
                    ),
                  ),
                  const _Credit(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label();

  @override
  Widget build(BuildContext context) => Text(
    'VARSÓVIA · 1816',
    style: context.zt.text.caption.copyWith(
      fontFamily: kBrandSans,
      package: kBrandPackage,
      fontWeight: FontWeight.w500,
      letterSpacing: 4,
      color: kBrandGold,
      decoration: TextDecoration.none,
    ),
  );
}

class _Words extends StatelessWidget {
  const _Words({required this.landscape});

  final bool landscape;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final align = landscape
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.center;
    final textAlign = landscape ? TextAlign.start : TextAlign.center;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: align,
      children: [
        Text(
          'Zywny',
          style: t.text.displayLarge.copyWith(
            fontFamily: kBrandSerif,
            package: kBrandPackage,
            fontWeight: FontWeight.w600,
            letterSpacing: 1,
            height: 1,
            color: kBrandCream,
            decoration: TextDecoration.none,
          ),
        ),
        const ZGap(ZSpace.l),
        Container(
          width: 48,
          height: 3,
          decoration: BoxDecoration(
            color: kBrandGold,
            borderRadius: BorderRadius.circular(t.radius.s),
          ),
        ),
        const ZGap(ZSpace.l),
        Text(
          'Todo grande pianista começou na primeira tecla.',
          textAlign: textAlign,
          style: t.text.title.copyWith(
            fontFamily: kBrandSerif,
            package: kBrandPackage,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w500,
            height: 1.35,
            color: kBrandSoft,
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit();

  @override
  Widget build(BuildContext context) => Text(
    'Inspirado em Wojciech Żywny, o primeiro professor de Chopin',
    textAlign: TextAlign.center,
    style: context.zt.text.caption.copyWith(
      fontFamily: kBrandSans,
      package: kBrandPackage,
      fontWeight: FontWeight.w500,
      height: 1.5,
      color: kBrandMuted,
      decoration: TextDecoration.none,
    ),
  );
}

/// Mostra [SplashScreen] por cima de [child] por [duration] e some com um
/// fade. O app já monta por baixo (MIDI, medição da caixa da partitura), só
/// não recebe toques até a splash sair. Com [enabled] `false` (testes), não
/// há splash nem timer.
class SplashOverlay extends StatelessWidget {
  const SplashOverlay({
    super.key,
    required this.child,
    required this.clock,
    this.enabled = true,
    this.duration = const Duration(milliseconds: 1800),
  });

  final Widget child;

  /// O relógio do app (CT05c): a splash some no tempo dele, e o roteiro de
  /// capturas pode mandar nele.
  final AppClock clock;
  final bool enabled;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return BlocProvider(
      create: (_) => SplashCubit(duration: duration, clock: clock),
      child: Stack(
        fit: StackFit.expand,
        children: [
          child,
          BlocSelector<SplashCubit, SplashState, bool>(
            selector: (state) => state.showing,
            builder: (context, showing) => IgnorePointer(
              ignoring: !showing,
              child: AnimatedOpacity(
                opacity: showing ? 1 : 0,
                duration: const Duration(milliseconds: 400),
                child: const SplashScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
