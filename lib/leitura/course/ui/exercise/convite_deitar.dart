// UX06: a faixa "Deite o celular para ler melhor", no topo do corpo do exercício
// (`exercise_screen.dart`), sob a barra. Aparece só no celular em pé (menor lado
// abaixo de 600 pt, `deviceKindOf`) e só com partitura; "Agora não" dispensa de
// vez (`ConviteDeitarCubit`). Sem estado próprio: quem sabe se a faixa cabe é a
// tela (`temPartitura`), o aparelho e a orientação são lidos aqui.

import 'package:flutter/material.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/ui/device_kind.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'convite_deitar_cubit.dart';

/// O texto da faixa e o botão que a dispensa.
const kConviteDeitarTexto = 'Deite o celular para ler melhor';
const kConviteDeitarNao = 'Agora não';

class ConviteDeitar extends StatelessWidget {
  const ConviteDeitar({
    super.key,
    required this.cubit,
    required this.temPartitura,
  });

  /// O estado do convite (quem o cria e o fecha é a tela).
  final ConviteDeitarCubit cubit;

  /// A rodada mostra partitura. Sem ela (tecla, ouvido, acordes, grade), a faixa
  /// não aparece: deitar o celular não ajuda a ler o que não é partitura.
  final bool temPartitura;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConviteDeitarCubit, ConviteDeitarState>(
      bloc: cubit,
      builder: (context, state) {
        if (!temPartitura || !state.mostrar || !_celularEmPe(context)) {
          return const SizedBox.shrink();
        }
        final t = context.zt;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: t.colors.panelSide,
            border: Border(bottom: BorderSide(color: t.colors.borderSoft)),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              t.space.l,
              t.space.xxs,
              t.space.xs,
              t.space.xxs,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.screen_rotation_outlined,
                  size: 20,
                  color: t.colors.inkCaption,
                ),
                const ZGap.horizontal(ZSpace.s),
                Expanded(
                  child: Text(
                    kConviteDeitarTexto,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.text.caption,
                  ),
                ),
                TextButton(
                  onPressed: cubit.dispensar,
                  child: const Text(kConviteDeitarNao),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Celular (não tablet nem computador) e em pé.
  static bool _celularEmPe(BuildContext context) =>
      deviceKindOf(context) == DeviceKind.phone &&
      MediaQuery.orientationOf(context) == Orientation.portrait;
}
