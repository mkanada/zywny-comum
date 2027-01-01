// BL30a — o painel de layout da partitura na tela do exercício
// (`exercise_screen.dart`): os valores de partida, a gravação do que muda e a
// cópia dos argumentos. É o mesmo painel dos hinos (`LayoutPanel`) e vale para
// todo exercício (`SettingsState.scoreLayout`).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zywny_comum/app/layout_panel.dart';
import 'package:zywny_comum/render/layout_options.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'package:zywny_comum/leitura/course/score/lesson_score.dart'
    show lessonScoreLayout;

/// Os valores de partida do painel: os padrões do app e os da lição, que valem
/// para a partitura inteira (o da lição já na largura [widthPx]).
Map<String, Object> valoresDePartidaDoLayout(double widthPx) {
  final base = <String, Object>{
    for (final group in kLayoutGroups)
      for (final option in group.options) option.key: option.defaultValue,
    ...kAppDefaults,
  };
  final lesson = lessonScoreLayout(widthPx).options;
  for (final key in base.keys.toList()) {
    final value = lesson[key];
    if (value != null) base[key] = value;
  }
  return base;
}

/// Grava em `SettingsState.scoreLayout` só o que [values] tem de diferente de
/// [base] (o padrão).
void gravarLayout(
  SettingsCubit settings,
  Map<String, Object> values,
  Map<String, Object> base,
) {
  settings.setScoreLayout({
    for (final e in values.entries)
      if (e.value != base[e.key]) e.key: e.value,
  });
}

/// Copia as opções de [values] para a área de transferência, como argumentos da
/// linha de comando (para colar num hino ou no terminal).
void copiarLayout(Map<String, Object> values) {
  unawaited(
    Clipboard.setData(
      ClipboardData(
        text: layoutOptionsToSend(values).entries
            .map((e) => '--${e.key} ${e.value}')
            .join(' '),
      ),
    ),
  );
}

/// Abre o painel de layout sobre [context]. Cada mudança é gravada em
/// [settings]; a rodada se redesenha quando quem chama vê o `true` devolvido
/// (algo mudou). [widthPx] é a largura da caixa da partitura.
Future<bool> abrirPainelDeLayout(
  BuildContext context, {
  required SettingsCubit settings,
  required double widthPx,
}) async {
  final base = valoresDePartidaDoLayout(widthPx);
  final values = <String, Object>{
    ...base,
    ...layoutOverridesFrom(settings.state.scoreLayout),
  };
  var changed = false;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(context.zt.space.l),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 640),
        child: StatefulBuilder(
          builder: (context, setLocal) => LayoutPanel(
            values: values,
            pageFitsBox: true,
            fittedPage: null,
            onChanged: (key, value) {
              setLocal(() => values[key] = value);
              changed = true;
            },
            onCommit: () => gravarLayout(settings, values, base),
            onFitChanged: (_) {},
            onReset: () {
              setLocal(() {
                values
                  ..clear()
                  ..addAll(base);
              });
              settings.setScoreLayout(const {});
              changed = true;
            },
            onCopy: () => copiarLayout(values),
            onClose: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      ),
    ),
  );
  return changed;
}
