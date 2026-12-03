import 'package:flutter/material.dart';

import '../tokens/zywny_tokens.dart';

/// O que o diálogo de confirmar pergunta.
@immutable
class ZConfirm {
  /// A pergunta, o verbo do botão e se a ação não se desfaz.
  const ZConfirm({
    required this.title,
    this.message,
    required this.confirmLabel,
    this.cancelLabel = 'Cancelar',
    this.destructive = false,
  });

  /// A pergunta ("Apagar a música?").
  final String title;

  /// A explicação, se precisa ("O progresso dela some.").
  final String? message;

  /// O verbo do botão ("Apagar"), nunca "OK".
  final String confirmLabel;

  /// O texto de quem desiste.
  final String cancelLabel;

  /// Ação que não se desfaz: o botão de confirmar sai em `bad`.
  final bool destructive;
}

/// Pergunta e devolve `true` só se a pessoa confirmou (fechar ou cancelar dá
/// `false`). Efeito colateral: chame num `BlocListener` ou num `onPressed`.
Future<bool> showZConfirm(BuildContext context, ZConfirm confirm) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => _ZConfirmDialog(confirm: confirm),
  );
  return ok ?? false;
}

/// O diálogo em si, com o texto no token de corpo e o confirmar em `bad`
/// quando a ação não se desfaz.
class _ZConfirmDialog extends StatelessWidget {
  const _ZConfirmDialog({required this.confirm});

  /// O que perguntar.
  final ZConfirm confirm;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    final mensagem = confirm.message;
    return AlertDialog(
      title: Text(confirm.title),
      content: mensagem == null ? null : Text(mensagem, style: t.text.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(confirm.cancelLabel),
        ),
        FilledButton(
          style: confirm.destructive
              ? FilledButton.styleFrom(
                  backgroundColor: c.bad,
                  foregroundColor: c.onAccent,
                )
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirm.confirmLabel),
        ),
      ],
    );
  }
}
