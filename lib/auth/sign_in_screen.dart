import 'package:flutter/material.dart';
import 'package:zywny_auth/zywny_auth.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../ui/brand.dart';
import '../ui/theme.dart';
import 'sign_in_cubit.dart';

/// Largura mínima e altura máxima da tela para a entrada pôr a marca e os
/// botões lado a lado (celular deitado; UX21 E24).
const kAuthSideBySideMinWidth = 640.0;
const kAuthSideBySideMaxHeight = 520.0;

/// O cartão que segura as telas de entrada (a de entrada propriamente dita,
/// a de reconexão e a do apelido). As três são a mesma coisa com textos
/// diferentes: o fundo claro da biblioteca, um cartão mais claro no meio e o
/// monograma da marca no alto.
class AuthPanel extends StatelessWidget {
  const AuthPanel({
    super.key,
    required this.children,
    this.header = const [],
    this.scrollable = true,
  });

  /// A marca, o título e o texto. Em tela larga e baixa (celular deitado) ficam
  /// à esquerda e [children] à direita, para os botões caberem sem rolar (UX21
  /// E24).
  final List<Widget> header;

  final List<Widget> children;

  /// Em tela baixa (celular deitado) o cartão pode ser mais alto que a
  /// janela: ele rola, em vez de estourar.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: kLibraryBg,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => _centrado(_cartao(_ladoAtivo(c))),
        ),
      ),
    );
  }

  /// Marca e botões lado a lado só em tela larga e baixa, e só com [header].
  bool _ladoAtivo(BoxConstraints c) =>
      header.isNotEmpty &&
      c.maxWidth >= kAuthSideBySideMinWidth &&
      c.maxHeight < kAuthSideBySideMaxHeight;

  Widget _cartao(bool lado) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: lado ? 820 : 420),
    child: Material(
      color: kLibraryCardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: kBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: lado
            ? _ladoALado(header, children)
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...header, ...children],
              ),
      ),
    ),
  );

  Widget _centrado(Widget content) => Center(
    child: scrollable
        ? SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: content,
          )
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: content,
          ),
  );

  /// A marca à esquerda e os botões à direita, no celular deitado.
  static Widget _ladoALado(List<Widget> header, List<Widget> children) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: header,
        ),
      ),
      const SizedBox(width: 32),
      Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );
}

/// O texto padrão abaixo do título da entrada. Cada app diz o que a conta
/// faz nele (E5); este é o que vale quando o app não diz nada.
const kSignInDefaultSubtitle =
    'Entre com sua conta para guardar seu progresso.';

/// A tela de entrada do Zywny (D02): o login social (D-NEG-AUTH).
///
/// Sem conta conectada o app mostra só esta tela (D-NEG-SEM-CONTA): o
/// [AuthGate] a troca pelo app assim que o estado passa a `authenticated`.
class SignInScreen extends StatelessWidget {
  const SignInScreen({
    super.key,
    required this.store,
    this.providers = defaultProviders,
    this.subtitle = kSignInDefaultSubtitle,
  });

  /// O contrato de autenticação (D01): quem faz o login e guarda a sessão.
  final AuthStore store;

  /// O texto abaixo do título; cada app diz o que a conta faz nele (E5).
  final String subtitle;

  /// Os provedores oferecidos, na ordem em que aparecem: o primeiro é o
  /// principal (o botão cheio), os outros vêm abaixo.
  final List<SocialProvider> providers;

  /// Google primeiro. Os outros aparecem para quem os tem configurados, mas
  /// nem toda plataforma entra por eles (no computador, só o Google — D01).
  static const defaultProviders = <SocialProvider>[
    SocialProvider.google,
    SocialProvider.apple,
    SocialProvider.microsoft,
    SocialProvider.github,
  ];

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SignInCubit(store: store),
      child: BlocBuilder<SignInCubit, SignInState>(
        builder: (context, estado) => _painel(context, estado),
      ),
    );
  }

  Widget _painel(BuildContext context, SignInState estado) {
    final cubit = context.read<SignInCubit>();
    final message = estado.message;
    return AuthPanel(
      header: [
        const Center(child: BrandMonogram()),
        const SizedBox(height: 18),
        Text(
          'Entrar no Zywny',
          textAlign: TextAlign.center,
          style: serifDisplay(fontSize: 26),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: kInkCaption),
        ),
        const SizedBox(height: 22),
      ],
      children: [
        if (message != null) ...[
          AuthMessage(text: message),
          const SizedBox(height: 14),
        ],
        for (final (i, provider) in providers.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: SocialProviderButton(
              provider: provider,
              primary: i == 0,
              busy: estado.busy == provider,
              onTap: () => cubit.entrar(provider),
            ),
          ),
        const SizedBox(height: 18),
        Text(
          'Ao entrar você aceita a política de privacidade do Zywny.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: kInkMuted),
        ),
      ],
    );
  }
}

/// O aviso da tela (o login recusado, a sessão vencida): a mensagem que o
/// store deu, em português.
class AuthMessage extends StatelessWidget {
  const AuthMessage({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: context.zt.colors.badTint.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: context.zt.colors.badTint.withValues(alpha: 0.35),
      ),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline, size: 18, color: kBadColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13, color: kInk, height: 1.35),
          ),
        ),
      ],
    ),
  );
}

/// O botão de um provedor (a entrada dos apps). O principal (o primeiro) é
/// branco com borda, como o do Google; os outros são delineados. Público para
/// os apps que montam a própria entrada (UX21 E12).
class SocialProviderButton extends StatelessWidget {
  const SocialProviderButton({
    super.key,
    required this.provider,
    required this.primary,
    required this.busy,
    required this.onTap,
  });

  final SocialProvider provider;

  /// O botão principal da tela.
  final bool primary;

  /// O login deste provedor está em curso.
  final bool busy;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = Text('Entrar com ${provider.label}');
    final icon = busy
        ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : _ProviderIcon(provider: provider);
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        icon,
        const SizedBox(width: 10),
        Flexible(child: label),
      ],
    );
    if (!primary) {
      return OutlinedButton(
        onPressed: busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12),
          foregroundColor: kInk,
        ),
        child: child,
      );
    }
    return FilledButton(
      onPressed: busy ? null : onTap,
      style: FilledButton.styleFrom(
        // O botão do Google é branco, com a borda da biblioteca: é o que a
        // tela do Google usa.
        backgroundColor: kSurface,
        foregroundColor: kInk,
        padding: const EdgeInsets.symmetric(vertical: 14),
        side: const BorderSide(color: kBorder),
      ),
      child: child,
    );
  }
}

/// A marca do provedor no botão: o "G" do Google dentro de um círculo
/// branco; nos outros, o ícone do Material.
class _ProviderIcon extends StatelessWidget {
  const _ProviderIcon({required this.provider});

  final SocialProvider provider;

  @override
  Widget build(BuildContext context) {
    if (provider == SocialProvider.google) {
      return Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: const Text(
          'G',
          style: TextStyle(
            fontSize: 13,
            height: 1,
            fontWeight: FontWeight.w700,
            color: Color(0xFF4285F4),
          ),
        ),
      );
    }
    return Icon(_iconFor(provider), size: 20, color: kInkCaption);
  }

  static IconData _iconFor(SocialProvider provider) => switch (provider) {
    SocialProvider.google => Icons.g_mobiledata,
    SocialProvider.apple => Icons.apple,
    SocialProvider.microsoft => Icons.window,
    SocialProvider.github => Icons.code,
    SocialProvider.facebook => Icons.facebook,
  };
}
