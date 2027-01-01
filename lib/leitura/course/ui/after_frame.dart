import 'package:flutter/widgets.dart' show WidgetsBinding;

/// Quem agenda uma ação para depois do quadro atual (o registro de quem abriu a
/// lição). Fora do `build`, porque o registro avisa quem escuta.
typedef AfterFrame = void Function(void Function() action);

/// Agenda [action] para depois do quadro atual (o padrão dos Cubits da lição).
void afterNextFrame(void Function() action) {
  WidgetsBinding.instance.addPostFrameCallback((_) => action());
}
