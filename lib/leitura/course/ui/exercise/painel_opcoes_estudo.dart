// BL30a — a gaveta "Opções de estudo" do celular (`exercise_screen.dart`): o
// andamento e o metrônomo da rodada, e o caminho para a partitura (layout). Sem
// estado: o que muda sobe pelos botões, e a tela decide o que fazer.

import 'package:flutter/material.dart';
import 'package:zywny_comum/ui/side_panel.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../exercise_widgets.dart';

/// A gaveta da rodada com tempo ([realtime]) ou a da rodada sem tempo, em que
/// o aluno toca no tempo dele. [speed] é o andamento escolhido (1,0 = o
/// escrito); com [ladder] (a escada de andamento, EX22), o andamento é o dela,
/// e o controle de andamento não aparece.
class PainelOpcoesEstudo extends StatelessWidget {
  const PainelOpcoesEstudo({
    super.key,
    required this.realtime,
    required this.speed,
    required this.metronomeOn,
    required this.ladder,
    required this.onClose,
    required this.onSpeed,
    required this.onMetronome,
    required this.onLayout,
  });

  final bool realtime;
  final double speed;
  final bool metronomeOn;
  final String? ladder;
  final VoidCallback onClose;
  final ValueChanged<double> onSpeed;

  /// `null` (o `rubato`, sem clique depois da contagem): a chave desligada.
  final VoidCallback? onMetronome;
  final VoidCallback onLayout;

  @override
  Widget build(BuildContext context) {
    final percent = (speed * 100).round();
    final t = context.zt;
    return Positioned.fill(
      child: PhoneSidePanel(
        title: 'Opções de estudo',
        onClose: onClose,
        child: SingleChildScrollView(
          padding: EdgeInsets.all(t.space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (realtime) ...[
                // Com escada (EX22), o andamento é o da escada, não o escolhido.
                if (ladder case final texto?)
                  Text(texto, style: t.text.body)
                else ...[
                  Text('Andamento $percent%', style: t.text.body),
                  ExerciseSpeedSlider(speed: speed, onChanged: onSpeed),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Metrônomo'),
                  value: metronomeOn,
                  onChanged: onMetronome == null ? null : (_) => onMetronome!(),
                ),
              ] else
                Text('Toque no seu tempo.', style: t.text.caption),
              const ZGap(ZSpace.s),
              OutlinedButton.icon(
                onPressed: onLayout,
                icon: const Icon(Icons.tune),
                label: const Text('Partitura: tamanho e aparência'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
