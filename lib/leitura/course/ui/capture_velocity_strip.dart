// EX08: a curva de velocity da gravação, desenhada embaixo da partitura
// enquanto "Ouvir o que toquei" toca. Uma barra por tecla no tempo dela (altura
// pela força) e a cabeça de leitura, que anda com o som.

import 'package:flutter/material.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/practice/performance_capture.dart';

class CaptureVelocityStrip extends StatelessWidget {
  const CaptureVelocityStrip({
    super.key,
    required this.notes,
    required this.durationMs,
    required this.playheadMs,
  });

  /// As teclas da gravação, em ms musicais.
  final List<CapturedNote> notes;

  /// O fim da gravação, em ms musicais: a escala do eixo do tempo.
  final double durationMs;

  /// Onde o som está agora, em ms musicais (a cabeça de leitura; o estado do
  /// `PlayheadCubit`).
  final StateStreamable<double> playheadMs;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 56,
      child: BlocBuilder<StateStreamable<double>, double>(
        bloc: playheadMs,
        builder: (context, ms) => CustomPaint(
          size: Size.infinite,
          painter: _VelocityPainter(
            notes: notes,
            durationMs: durationMs,
            playheadMs: ms,
            barColor: scheme.primary,
            headColor: scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _VelocityPainter extends CustomPainter {
  _VelocityPainter({
    required this.notes,
    required this.durationMs,
    required this.playheadMs,
    required this.barColor,
    required this.headColor,
  });

  final List<CapturedNote> notes;
  final double durationMs;
  final double playheadMs;
  final Color barColor;
  final Color headColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (durationMs <= 0 || size.isEmpty) return;
    final bar = Paint()
      ..color = barColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.butt;
    for (final note in notes) {
      final x = note.onMs / durationMs * size.width;
      final height = note.velocity / 127 * size.height;
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x, size.height - height),
        bar,
      );
    }
    final x = (playheadMs / durationMs).clamp(0.0, 1.0) * size.width;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = headColor
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_VelocityPainter old) =>
      old.notes != notes ||
      old.durationMs != durationMs ||
      old.playheadMs != playheadMs ||
      old.barColor != barColor ||
      old.headColor != headColor;
}
