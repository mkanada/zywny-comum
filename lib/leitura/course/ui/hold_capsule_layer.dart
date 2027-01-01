// ND07: a cápsula do modo "notas com duração" (ND00) sobre a partitura. Enquanto
// o passo do aluno está segurado (`PracticeStep.holdEndMs`), cada nota do passo
// mostra a cápsula saindo da cabeça dela, enchendo com a posição do agendador.
// Fora do passo de segurar, a partitura é a de sempre.
//
// ND08: quando o passo fecha, as notas soltam umas partículas (`HoldBurst`); e
// quando o aluno solta cedo, a cápsula esvazia até zero antes de sumir. Com as
// animações desligadas, nada disso: a cápsula só some.
//
// O desenho da cápsula é de `hold_capsule.dart` (ND06); aqui fica onde ela sai
// (a cabeça, pela geometria da partitura, ND05), quanto dura e quanto está cheia.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/score_audio_scheduler.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/practice/practice_colors.dart';
import 'package:zywny_comum/practice/practice_controller.dart';
import 'package:zywny_comum/practice/practice_session.dart';

import '../exercise/score_round_runner.dart' show fileTempoOf;

import 'package:zywny_comum/leitura/course/ui/curtain_layer.dart'
    show CurtainBuilder;
import 'package:zywny_comum/leitura/course/ui/hold_burst.dart';
import 'package:zywny_comum/leitura/course/ui/hold_capsule.dart';
import 'package:zywny_comum/leitura/course/ui/hold_capsule_cubit.dart';
import 'package:zywny_comum/leitura/course/ui/student_part_colors.dart';

/// Quanto dura o esvaziamento quando o aluno solta cedo (ND08).
const Duration kHoldEmptyDuration = Duration(milliseconds: 250);

/// A partitura de [builder] com as cápsulas do passo que o aluno segura, as
/// explosões de quando o passo fecha e o esvaziar das soltas cedo. [practice]
/// diz o passo; [scheduler], quanto da cápsula já está cheio; [timeline] e
/// [document], onde fica a cabeça de cada nota e o andamento do arquivo.
///
/// O estado (a forma e os enchimentos) é do [HoldCapsuleCubit], criado aqui; o
/// `_HoldCapsuleFrame` liga o passo, as solturas e o relógio a ele.
class HoldCapsuleLayer extends StatelessWidget {
  const HoldCapsuleLayer({
    super.key,
    required this.practice,
    required this.scheduler,
    required this.timeline,
    required this.document,
    required this.builder,
    this.studentColor = kStudentPartColor,
  });

  final PracticeCubit practice;
  final ScoreAudioScheduler scheduler;
  final ScoreTimeline timeline;
  final VsbDocument document;
  final CurtainBuilder builder;

  /// A cor da parte do aluno, que o contorno da cápsula segue.
  final Color studentColor;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => HoldCapsuleCubit(),
      child: _HoldCapsuleFrame(
        practice: practice,
        scheduler: scheduler,
        timeline: timeline,
        document: document,
        builder: builder,
        studentColor: studentColor,
      ),
    );
  }
}

/// Liga o Cubit ao mundo: o passo (o `currentStep` do controlador, pelo `stream`), as
/// solturas (um `Stream`) e o relógio (o `Ticker`), e guarda os controladores de
/// animação das explosões e do esvaziar, que pedem `vsync`. Não guarda estado de
/// cápsula: o que aparece está no [HoldCapsuleCubit] acima.
class _HoldCapsuleFrame extends StatefulWidget {
  const _HoldCapsuleFrame({
    required this.practice,
    required this.scheduler,
    required this.timeline,
    required this.document,
    required this.builder,
    required this.studentColor,
  });

  final PracticeCubit practice;
  final ScoreAudioScheduler scheduler;
  final ScoreTimeline timeline;
  final VsbDocument document;
  final CurtainBuilder builder;
  final Color studentColor;

  @override
  State<_HoldCapsuleFrame> createState() => _HoldCapsuleFrameState();
}

class _HoldCapsuleFrameState extends State<_HoldCapsuleFrame>
    with TickerProviderStateMixin {
  late final HoldCapsuleCubit _cubit;

  /// Repinta cada cápsula quando o enchimento muda, sem refazer a árvore.
  late final BlocRepaint<HoldCapsuleState> _repaint;

  /// Só corre enquanto há cápsula na tela: sem ela, não gasta quadro à toa.
  late final Ticker _ticker = createTicker(_onTick);

  /// O controlador de cada explosão em curso, pelo serial dela no Cubit.
  final Map<int, AnimationController> _bursts = {};

  /// O controlador do esvaziar (ou `null`), e o serial dele no Cubit.
  AnimationController? _emptying;
  int? _emptyingSerial;

  /// O passo que a cápsula acompanha (o `currentStep` da sessão de espera, que
  /// é a mesma durante a rodada inteira).
  StateStreamable<PracticeStep?>? _listened;

  /// A assinatura do passo (o `stream` do `currentStep`): cancelada ao trocar de
  /// prática e ao sair.
  StreamSubscription<PracticeStep?>? _steps;

  /// As solturas cedo da sessão.
  StreamSubscription<HoldRelease>? _releases;

  /// Se as animações estão ligadas (`MediaQuery.disableAnimationsOf`), lido a
  /// cada construção: com elas desligadas, nada de partículas nem de esvaziar.
  bool _animate = true;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<HoldCapsuleCubit>();
    _repaint = BlocRepaint(_cubit);
    _listen();
    _releases = widget.practice.holdReleases.listen(_onRelease);
    _onStep(_listened?.state);
  }

  @override
  void didUpdateWidget(_HoldCapsuleFrame old) {
    super.didUpdateWidget(old);
    if (old.practice != widget.practice) {
      unawaited(_steps?.cancel());
      _listen();
      unawaited(_releases?.cancel());
      _releases = widget.practice.holdReleases.listen(_onRelease);
      _onStep(_listened?.state);
    }
  }

  @override
  void dispose() {
    unawaited(_steps?.cancel());
    unawaited(_releases?.cancel());
    _ticker.dispose();
    for (final controller in _bursts.values) {
      controller.dispose();
    }
    _bursts.clear();
    _dropEmptying();
    _repaint.dispose();
    super.dispose();
  }

  /// Acompanha o passo pendente do controlador pelo `stream` (é a tela): cada
  /// mudança vem com o passo novo.
  void _listen() {
    final current = widget.practice.currentStep;
    _listened = current;
    _steps = current.stream.listen(_onStep);
  }

  /// O passo mudou: aperto, fim do passo ou nota seguinte. O Cubit decide na hora;
  /// aqui só se criam ou se soltam os controladores do que ele pôs.
  void _onStep(PracticeStep? step) {
    _cubit.onStep(step, nowMs: widget.scheduler.positionMs, animate: _animate);
    _sync();
  }

  /// A soltura cedo da nota certa do passo que a cápsula mostra. A sessão já
  /// voltou a música ao começo da nota (o controlador, antes deste ouvinte), e
  /// o passo volta a faltar; a cápsula, porém, fica na tela e esvazia a partir
  /// do enchimento que tinha (`release.fraction`), não do relógio, que já voltou.
  void _onRelease(HoldRelease release) {
    _cubit.onRelease(release, animate: _animate);
    _sync();
  }

  /// Um tique do relógio: a cápsula em curso enche até a posição do agendador.
  void _onTick(Duration _) => _cubit.tick(widget.scheduler.positionMs);

  /// Põe os controladores de acordo com o estado do Cubit: o relógio só corre
  /// com cápsula em curso, cada explosão nova ganha a sua animação e o esvaziar
  /// segue a soltura. Chamado logo depois de cada decisão do Cubit.
  void _sync() {
    final shape = _cubit.state.shape;
    if (shape.hold == null) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
    _syncEmptying(shape.emptying);
    _syncBursts(shape.bursts);
  }

  void _syncEmptying(HoldEmptyingMark? emptying) {
    if (emptying?.serial == _emptyingSerial) return;
    _dropEmptying();
    if (emptying != null) _startEmptying(emptying.serial);
  }

  void _syncBursts(List<HoldBurstMark> bursts) {
    for (final burst in bursts) {
      if (!_bursts.containsKey(burst.serial)) _startBurst(burst.serial);
    }
    final live = {for (final burst in bursts) burst.serial};
    _bursts.removeWhere((serial, controller) {
      if (live.contains(serial)) return false;
      controller.dispose();
      return true;
    });
  }

  /// Dispara a explosão [serial], que o Cubit acabou de pôr.
  void _startBurst(int serial) {
    final controller = AnimationController(
      duration: kHoldBurstDuration,
      vsync: this,
    );
    controller.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      _cubit.endBurst(serial);
      _sync();
    });
    _bursts[serial] = controller;
    controller.forward();
  }

  /// Põe a cápsula que esvazia (o serial [serial]) a descer do enchimento que o
  /// Cubit guardou até zero, em [kHoldEmptyDuration].
  void _startEmptying(int serial) {
    final from = _cubit.state.emptyingFill;
    final controller = AnimationController(
      duration: kHoldEmptyDuration,
      vsync: this,
    );
    controller.addListener(
      () => _cubit.setEmptyingFill(from * (1 - controller.value)),
    );
    controller.addStatusListener((status) {
      if (status != AnimationStatus.completed || _emptyingSerial != serial) {
        return;
      }
      _cubit.endEmptying(serial);
      _sync();
    });
    _emptying = controller;
    _emptyingSerial = serial;
    controller.forward();
  }

  void _dropEmptying() {
    _emptying?.dispose();
    _emptying = null;
    _emptyingSerial = null;
  }

  /// A duração da nota em semínimas. A cápsula cheia dura `kHoldFraction` da
  /// nota, e a semínima tem `60000 / andamento` ms (o andamento do arquivo, o
  /// mesmo que a rodada usa).
  double _quartersOf(HoldMark hold) {
    final quarterMs = 60000 / fileTempoOf(widget.timeline);
    return (hold.endMs - hold.startMs) / kHoldFraction / quarterMs;
  }

  @override
  Widget build(BuildContext context) {
    _animate = !MediaQuery.disableAnimationsOf(context);
    // Só a forma (o que está na partitura) refaz esta parte; o enchimento e as
    // partículas repintam sozinhos, pelos seus `repaint`.
    return BlocSelector<HoldCapsuleCubit, HoldCapsuleState, HoldShape>(
      selector: (state) => state.shape,
      builder: (context, shape) {
        final ids = shape.ids;
        if (ids.isEmpty) return widget.builder(const [], null);
        return widget.builder(ids, _overlayOf);
      },
    );
  }

  /// O que sai na nota [id], posto no retângulo [rect] que a partitura dá a ela:
  /// a cápsula ativa, a que esvazia e as partículas, o que houver.
  Widget? _overlayOf(BuildContext context, String id, Rect rect) {
    final head = _headOf(id, rect);
    if (head == null) return null;
    final shape = _cubit.state.shape;
    final pieces = <Widget>[];
    final hold = shape.hold;
    if (hold != null && hold.ids.contains(id)) {
      pieces.add(_capsule(head, hold, () => _cubit.state.fill));
    }
    final emptying = shape.emptying;
    if (emptying != null && emptying.hold.ids.contains(id)) {
      pieces.add(
        _capsule(head, emptying.hold, () => _cubit.state.emptyingFill),
      );
    }
    for (final burst in shape.bursts) {
      final controller = _bursts[burst.serial];
      if (controller == null || !burst.ids.contains(id)) continue;
      pieces.add(
        HoldBurst(
          head: head,
          color: kPracticeCorrectColor,
          animation: controller,
        ),
      );
    }
    if (pieces.isEmpty) return null;
    // O `Stack` não recorta: as cápsulas e as partículas saem da cabeça.
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: pieces,
    );
  }

  /// A cápsula de [hold] na cabeça [head], com o enchimento que [fill] lê.
  HoldCapsule _capsule(Rect head, HoldMark hold, double Function() fill) {
    return HoldCapsule(
      head: head,
      length: holdCapsuleLength(
        headWidth: head.width,
        quarters: _quartersOf(hold),
      ),
      fill: fill,
      repaint: _repaint,
      fillColor: kPracticeCorrectColor,
      outlineColor: widget.studentColor.withValues(alpha: 0.5),
    );
  }

  /// A cabeça da nota [id] no sistema do [rect] (o `Positioned` do overlay). A
  /// cabeça sai da geometria da partitura, em pixels da página; a escala entre a
  /// página e o [rect] é a da largura da nota. `null` se a nota não está na
  /// partitura.
  Rect? _headOf(String id, Rect rect) {
    final geometry = widget.document.geometryOf(null);
    final note = geometry.rectForId(id);
    if (note == null || note.width <= 0) return null;
    final scale = rect.width / note.width;
    final headPage = geometry.noteheadRectOf(id);
    // Sem a caixa da cabeça (a nota não tem glifo de cabeça), um quadrado da
    // largura da nota no pé do retângulo: a cápsula ainda sai da nota certa.
    if (headPage == null) {
      return Rect.fromLTWH(0, rect.height - rect.width, rect.width, rect.width);
    }
    return Rect.fromLTRB(
      (headPage.left - note.left) * scale,
      (headPage.top - note.top) * scale,
      (headPage.right - note.left) * scale,
      (headPage.bottom - note.top) * scale,
    );
  }
}
