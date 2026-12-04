import 'package:flutter/material.dart';
import 'package:zywny_ui/zywny_ui.dart';

/// Aplica o tamanho da interface (as configurações, "Tela") à [child]: os
/// tokens escalados no tema (espaços, raios, textos e alvos de toque) e o
/// texto do Material multiplicado — tudo que é relativo segue junto.
///
/// Com `factor` 1.0 (o padrão), a [child] sai como entrou, sem embrulho: o
/// app sem a escolha se comporta exatamente como hoje. Os apps põem este
/// widget no `builder:` do `MaterialApp`, acima de todas as rotas, lendo o
/// fator do `SettingsCubit`.
@immutable
class InterfaceScale extends StatelessWidget {
  const InterfaceScale({
    super.key,
    required this.factor,
    required this.child,
  });

  /// O multiplicador (`SettingsState.interfaceScale`, entre
  /// `kMinInterfaceScale` e `kMaxInterfaceScale`); 1.0 é o tamanho de hoje.
  final double factor;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (factor == 1.0) return child;
    final tema = Theme.of(context);
    final tokens =
        tema.extension<ZywnyTokens>() ?? ZywnyTokens.classic;
    final icones = IconTheme.of(context);
    final sistema = MediaQuery.textScalerOf(context);
    return Theme(
      // O tema segue o mesmo desenho do `buildAppTheme`: a única extensão é
      // a dos tokens — aqui, escalada.
      data: tema.copyWith(
        extensions: <ThemeExtension<dynamic>>[tokens.scaled(factor)],
        iconTheme: icones.copyWith(
          // Sem tamanho próprio, o ícone tem 24 (o padrão do Material).
          size: (icones.size ?? 24) * factor,
        ),
      ),
      child: MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(sistema.scale(1) * factor)),
        child: child,
      ),
    );
  }
}
