import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'z_catalog_screen.dart';

/// Ctrl+Shift+D abre o catálogo (DS04). Vai no `builder:` do `MaterialApp`,
/// acima do `Navigator`: o atalho procura o primeiro `Navigator` abaixo dele e
/// empurra o catálogo. Sem `navigatorKey` no app.
class ZCatalogShortcut extends StatelessWidget {
  /// O atalho em volta de [child].
  const ZCatalogShortcut({super.key, required this.child});

  /// A árvore do app (o `Navigator` e as telas).
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(
        LogicalKeyboardKey.keyD,
        control: true,
        shift: true,
      ): () =>
          openZCatalogBelow(context),
    },
    child: child,
  );
}

/// Empurra o catálogo no primeiro `Navigator` abaixo de [context].
void openZCatalogBelow(BuildContext context) {
  NavigatorState? found;
  void visit(Element e) {
    if (found != null) return;
    if (e is StatefulElement && e.state is NavigatorState) {
      found = e.state as NavigatorState;
      return;
    }
    e.visitChildren(visit);
  }

  context.visitChildElements(visit);
  final navigator = found;
  if (navigator != null) unawaited(navigator.push(zCatalogRoute()));
}
