// AV09 — o gesto do botão de ouvir: o toque curto continua ouvindo (o botão de
// hoje); segurar por `kVirtualHold` (2 s) abre o diálogo do aluno virtual. Um anel
// enche em volta do botão enquanto se segura, e uma vibração leve avisa o fim.
// Soltar antes cancela o anel e o diálogo; o toque curto ainda ouve.
//
// É um `Listener` com um `Timer`, e não o `onLongPress` do Flutter (que dispara em
// 500 ms). O botão ainda é quem reconhece o toque: como ele responde ao soltar,
// depois de um toque longo que abriu o diálogo o `onTap` que ele recebe não ouve
// (`_held`). Por isso quem monta o botão recebe o toque já protegido (o `builder`).
//
// No trilho do celular o botão está dentro de `PhoneRail` (zywny-comum, que não se
// mexe): [VirtualListenGesture.targetKey] aponta para ele, e só o toque nele conta
// (o anel vai em volta dele, não do trilho inteiro).

import 'dart:async';
import 'dart:math' show pi;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'virtual_listen_cubit.dart';

/// Quanto se segura o botão de ouvir para abrir o aluno virtual (AV09).
const Duration kVirtualHold = Duration(seconds: 2);

/// Monta o botão com o toque dado (`null` deixa o botão desligado).
typedef VirtualListenBuilder = Widget Function(VoidCallback? onTap);

class VirtualListenGesture extends StatefulWidget {
  const VirtualListenGesture({
    super.key,
    required this.clock,
    required this.builder,
    this.onTap,
    this.onHold,
    this.enabled = true,
    this.targetKey,
  });

  /// O relógio do app (CT05e): a espera de [kVirtualHold] é contada nele.
  final AppClock clock;

  /// O botão de verdade, com o toque que ele deve chamar.
  final VirtualListenBuilder builder;

  /// O toque curto: ouvir o trecho.
  final VoidCallback? onTap;

  /// Segurado por [kVirtualHold]: o diálogo do aluno virtual. `null` desliga o
  /// gesto (o botão continua com o toque curto).
  final VoidCallback? onHold;

  /// `false` enquanto se ouve: o toque longo não faz nada.
  final bool enabled;

  /// O botão dentro de [builder], quando ele é menor que a caixa do gesto (o
  /// trilho do celular). `null`: a caixa inteira é o botão.
  final GlobalKey? targetKey;

  @override
  State<VirtualListenGesture> createState() => _VirtualListenGestureState();
}

class _VirtualListenGestureState extends State<VirtualListenGesture>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: kVirtualHold,
  );

  /// A espera, o anel (o que se desenha) e o "segurou até o fim" ficam no Cubit.
  late final VirtualListenCubit _gesto = VirtualListenCubit(
    clock: widget.clock,
    hold: kVirtualHold,
  );

  @override
  void dispose() {
    unawaited(_gesto.close());
    _ring.dispose();
    super.dispose();
  }

  /// O toque cai no botão: começa a espera. Fora do botão, ou desligado, não.
  void _down(PointerDownEvent event) {
    if (!widget.enabled || widget.onHold == null) return;
    final at = _ringRectAt(event.position);
    if (at == null) return;
    _ring.forward(from: 0);
    _gesto.press(at);
  }

  /// Soltou (ou o gesto foi cancelado): o anel some e a espera acaba.
  void _release(PointerEvent event) {
    _ring.reset();
    _gesto.release();
  }

  /// Passaram os 2 s segurando: vibra e abre o diálogo (chamado pelo `BlocListener`).
  void _fire() {
    unawaited(HapticFeedback.lightImpact());
    widget.onHold?.call();
  }

  /// O toque curto do botão. Depois de um toque longo, não ouve.
  void _tap() {
    if (_gesto.state.held) return;
    widget.onTap?.call();
  }

  /// O anel na caixa deste gesto, se o toque [global] cai no botão; `null` se não.
  Rect? _ringRectAt(Offset global) {
    final me = context.findRenderObject();
    if (me is! RenderBox || !me.hasSize) return null;
    // Sem alvo, a caixa inteira é o botão. Com alvo que não está montado, não há
    // botão para segurar: nada.
    if (widget.targetKey == null) return Offset.zero & me.size;
    final target = widget.targetKey?.currentContext?.findRenderObject();
    if (target is! RenderBox || !target.hasSize) return null;
    final button = target.localToGlobal(Offset.zero) & target.size;
    if (!button.contains(global)) return null;
    return me.globalToLocal(button.topLeft) & target.size;
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.builder(widget.onTap == null ? null : _tap);
    if (widget.onHold == null) return child;
    return BlocProvider.value(
      value: _gesto,
      child: BlocListener<VirtualListenCubit, VirtualListenState>(
        listenWhen: (antes, depois) => !antes.held && depois.held,
        listener: (context, gesto) => _fire(),
        child: BlocBuilder<VirtualListenCubit, VirtualListenState>(
          builder: (context, gesto) => Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: _down,
            onPointerUp: _release,
            onPointerCancel: _release,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                child,
                if (gesto.ringAt case final ringAt?)
                  Positioned.fromRect(
                    rect: ringAt.inflate(3),
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _ring,
                        builder: (context, _) => CustomPaint(
                          painter: VirtualRingPainter(
                            _ring.value,
                            context.zt.colors.accent,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// O anel que enche de 0 a uma volta, por dentro da caixa (de [progress] 0 a 1).
class VirtualRingPainter extends CustomPainter {
  const VirtualRingPainter(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final rect = (Offset.zero & size).deflate(1.5);
    canvas.drawArc(rect, -pi / 2, 2 * pi * progress, false, paint);
  }

  @override
  bool shouldRepaint(VirtualRingPainter old) =>
      old.progress != progress || old.color != color;
}
