import 'package:flutter/material.dart';

import '../layout/z_gap.dart';
import '../tokens/zywny_space.dart';
import '../tokens/zywny_tokens.dart';

/// O jeito de uma linha de configuração (DS00): até três.
enum ZSettingKind {
  /// Liga e desliga.
  toggle,

  /// Um número num intervalo.
  slider,

  /// Uma escolha entre poucas opções.
  choice,
}

/// Uma linha de configuração: a chave, o deslizador ou a escolha. O valor vem
/// pelo construtor e a mudança sai por callback; o estado mora no Cubit da tela.
class ZSettingRow extends StatelessWidget {
  /// Liga e desliga: [value] é o estado de agora e [onToggle] recebe o novo.
  const ZSettingRow.toggle({
    super.key,
    required this.title,
    this.subtitle,
    required bool this.value,
    required ValueChanged<bool> this.onToggle,
  }) : kind = ZSettingKind.toggle,
       sliderValue = 0,
       min = 0,
       max = 0,
       divisions = null,
       valueLabel = null,
       onSlide = null,
       options = const [],
       selected = 0,
       onChoose = null;

  /// Um número num intervalo: [sliderValue] entre [min] e [max], [divisions]
  /// opcional e [valueLabel] (o texto do valor, à direita do título: "2,5 s").
  const ZSettingRow.slider({
    super.key,
    required this.title,
    this.subtitle,
    required double this.sliderValue,
    required this.min,
    required this.max,
    this.divisions,
    this.valueLabel,
    required ValueChanged<double> this.onSlide,
  }) : kind = ZSettingKind.slider,
       value = null,
       onToggle = null,
       options = const [],
       selected = 0,
       onChoose = null;

  /// Uma escolha entre poucas opções (até 4), em `SegmentedButton<int>`:
  /// [options] são os rótulos, [selected] o índice escolhido.
  const ZSettingRow.choice({
    super.key,
    required this.title,
    this.subtitle,
    required this.options,
    required this.selected,
    required ValueChanged<int> this.onChoose,
  }) : kind = ZSettingKind.choice,
       value = null,
       onToggle = null,
       sliderValue = null,
       min = 0,
       max = 0,
       divisions = null,
       valueLabel = null,
       onSlide = null;

  /// O jeito da linha.
  final ZSettingKind kind;

  /// A chave da linha.
  final String title;

  /// A explicação embaixo da chave; `null` não mostra.
  final String? subtitle;

  /// O estado do interruptor (só no `toggle`).
  final bool? value;

  /// O toque no interruptor e na linha (só no `toggle`).
  final ValueChanged<bool>? onToggle;

  /// O valor do deslizador (só no `slider`).
  final double? sliderValue;

  /// O mínimo do deslizador.
  final double min;

  /// O máximo do deslizador.
  final double max;

  /// Os degraus do deslizador; `null` é contínuo.
  final int? divisions;

  /// O texto do valor, à direita do título; `null` não mostra.
  final String? valueLabel;

  /// A mudança do deslizador.
  final ValueChanged<double>? onSlide;

  /// Os rótulos da escolha (só no `choice`).
  final List<String> options;

  /// O índice escolhido.
  final int selected;

  /// O toque numa opção da escolha.
  final ValueChanged<int>? onChoose;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.space.s),
      child: switch (kind) {
        ZSettingKind.toggle => _toggle(),
        ZSettingKind.slider => _slider(t),
        ZSettingKind.choice => _choice(),
      },
    );
  }

  /// O interruptor, com a linha inteira tocável.
  Widget _toggle() {
    final ligado = value ?? false;
    return InkWell(
      onTap: () => onToggle?.call(!ligado),
      child: Row(
        children: [
          Expanded(
            child: _Labels(title: title, subtitle: subtitle),
          ),
          Switch(value: ligado, onChanged: onToggle),
        ],
      ),
    );
  }

  /// O deslizador, com o valor escrito à direita do título.
  Widget _slider(ZywnyTokens t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: _Labels(title: title, subtitle: subtitle),
          ),
          if (valueLabel != null) Text(valueLabel!, style: t.text.bodyStrong),
        ],
      ),
      Slider(
        value: sliderValue ?? min,
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onSlide,
      ),
    ],
  );

  /// A escolha segmentada, com os rótulos de [options].
  Widget _choice() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Labels(title: title, subtitle: subtitle),
      const ZGap(ZSpace.s),
      SegmentedButton<int>(
        segments: [
          for (var i = 0; i < options.length; i++)
            ButtonSegment(value: i, label: Text(options[i])),
        ],
        selected: {selected},
        showSelectedIcon: false,
        onSelectionChanged: (escolha) => onChoose?.call(escolha.single),
      ),
    ],
  );
}

/// A chave e a legenda de uma linha de configuração.
class _Labels extends StatelessWidget {
  const _Labels({required this.title, this.subtitle});

  /// A chave.
  final String title;

  /// A legenda embaixo da chave; `null` não mostra.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: t.text.body),
        if (subtitle != null) Text(subtitle!, style: t.text.caption),
      ],
    );
  }
}
