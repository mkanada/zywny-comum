import 'package:flutter/material.dart';

/// Uma mensagem curta, que some sozinha ("Música acrescentada."). Tira a que
/// está à vista antes. O desenho é o `snackBarTheme` do tema (tinta, flutuante).
/// Efeito colateral: chame num `BlocListener` ou num `onPressed`, nunca no
/// `builder`.
void showZSnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      action: actionLabel == null || onAction == null
          ? null
          : SnackBarAction(label: actionLabel, onPressed: onAction),
    ),
  );
}
