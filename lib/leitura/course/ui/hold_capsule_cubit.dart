// BL23 (ND00, modo "notas com duração"): o estado da cápsula sobre a partitura. A
// cápsula em curso (o passo que o aluno segura), a que esvazia depois de uma
// soltura cedo e as explosões quando o passo fecha. As decisões saem daqui, na
// hora (síncronas, como no motor); os controladores de animação (vsync) e a
// assinatura das solturas ficam no widget ao lado (`hold_capsule_layer.dart`),
// que chama estes métodos e cria ou solta os controladores depois de cada um.
//
// O enchimento muda a cada tique: ele é um campo do estado, e a cápsula o lê ao
// pintar (pelo `BlocRepaint`), sem refazer a camada. A forma (`shape`) só muda
// quando aparece ou some uma cápsula, e é o que a camada escuta.
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/practice/practice_session.dart';

/// Um passo que o aluno segura: a cápsula sai das notas [ids], de [startMs] a
/// [endMs] (ms musicais). [index] é o passo, para saber se a soltura é dele.
class HoldMark extends Equatable {
  const HoldMark({
    required this.index,
    required this.ids,
    required this.startMs,
    required this.endMs,
  });

  final int index;
  final List<String> ids;
  final double startMs;
  final double endMs;

  @override
  List<Object?> get props => [index, ids, startMs, endMs];
}

/// A cápsula que esvazia depois de uma soltura cedo. [serial] identifica o
/// esvaziar (o widget guarda o controlador por ele).
class HoldEmptyingMark extends Equatable {
  const HoldEmptyingMark({required this.serial, required this.hold});

  final int serial;
  final HoldMark hold;

  @override
  List<Object?> get props => [serial, hold];
}

/// Uma explosão em curso, quando o passo fecha: [serial] é a chave do controlador
/// da animação no widget, e [ids] são as notas que soltam as partículas.
class HoldBurstMark extends Equatable {
  const HoldBurstMark({required this.serial, required this.ids});

  final int serial;
  final List<String> ids;

  @override
  List<Object?> get props => [serial, ids];
}

/// O que aparece na partitura: a cápsula em curso, a que esvazia e as explosões.
/// Muda só quando uma cápsula entra ou sai (não a cada tique).
class HoldShape extends Equatable {
  const HoldShape({this.hold, this.emptying, this.bursts = const []});

  /// A cápsula do passo que o aluno segura agora, se há.
  final HoldMark? hold;

  /// A cápsula que esvazia depois da soltura cedo, se há.
  final HoldEmptyingMark? emptying;

  /// As explosões em curso.
  final List<HoldBurstMark> bursts;

  /// As notas que têm alguma coisa na partitura agora.
  List<String> get ids => {
    ...?hold?.ids,
    ...?emptying?.hold.ids,
    for (final burst in bursts) ...burst.ids,
  }.toList();

  @override
  List<Object?> get props => [hold, emptying, bursts];
}

/// O estado da camada: a forma (`shape`) e os enchimentos (de 0 a 1), que mudam
/// a cada tique sem mudar a forma.
class HoldCapsuleState extends Equatable {
  const HoldCapsuleState({
    this.shape = const HoldShape(),
    this.fill = 0,
    this.emptyingFill = 0,
  });

  final HoldShape shape;

  /// Quanto da cápsula em curso está cheio.
  final double fill;

  /// Quanto da cápsula que esvazia ainda está cheia.
  final double emptyingFill;

  HoldCapsuleState copyWith({
    HoldShape? shape,
    double? fill,
    double? emptyingFill,
  }) => HoldCapsuleState(
    shape: shape ?? this.shape,
    fill: fill ?? this.fill,
    emptyingFill: emptyingFill ?? this.emptyingFill,
  );

  @override
  List<Object?> get props => [shape, fill, emptyingFill];
}

/// O passo que o aluno segura, como cápsula: uma por passo, nas notas dele. Uma
/// continuação de ligadura não entra (ela soa com a nota da frente), então a
/// cápsula sai só das notas que o passo traz. `null` se o passo não segura.
HoldMark? holdMarkOf(PracticeStep? step) {
  final start = step?.holdStartMs;
  final end = step?.holdEndMs;
  if (step == null || start == null || end == null || end <= start) {
    return null;
  }
  final ids = {for (final note in step.notes) note.id}.toList();
  return HoldMark(index: step.index, ids: ids, startMs: start, endMs: end);
}

/// Quanto da cápsula [hold] está cheia no instante [nowMs] (de 0 a 1): a posição
/// do agendador, na escala do passo. Cheia, fica em 1 até o relógio fechar o passo.
double holdFractionAt(HoldMark hold, double nowMs) {
  final fraction = (nowMs - hold.startMs) / (hold.endMs - hold.startMs);
  return fraction.clamp(0.0, 1.0);
}

/// A cápsula sobre a partitura do modo "notas com duração" (ND07, ND08).
class HoldCapsuleCubit extends Cubit<HoldCapsuleState> {
  HoldCapsuleCubit() : super(const HoldCapsuleState());

  /// O último número dado a uma cápsula ou explosão; cada uma leva um novo.
  int _serial = 0;

  /// O passo [step] mudou (aperto, fim do passo ou nota seguinte). [nowMs] é a
  /// posição do agendador agora, e [animate] diz se as partículas e o esvaziar
  /// valem (sem animações, a cápsula só some).
  void onStep(
    PracticeStep? step, {
    required double nowMs,
    required bool animate,
  }) {
    final next = holdMarkOf(step);
    final prev = state.shape.hold;
    if (next == prev) return;

    // O passo fechou (o aluno segurou até o fim): as notas dele soltam as
    // partículas. Um passo que volta (o trecho que recomeça) só some.
    var bursts = state.shape.bursts;
    if (prev != null && animate && (step == null || step.index > prev.index)) {
      bursts = [...bursts, HoldBurstMark(serial: _nextSerial(), ids: prev.ids)];
    }
    // Um aperto novo substitui a cápsula que ainda esvazia.
    final emptying = next != null ? null : state.shape.emptying;
    emit(
      HoldCapsuleState(
        shape: HoldShape(hold: next, emptying: emptying, bursts: bursts),
        fill: next == null ? 0 : holdFractionAt(next, nowMs),
        emptyingFill: state.emptyingFill,
      ),
    );
  }

  /// Um tique do relógio: a cápsula em curso enche até a posição [nowMs].
  void tick(double nowMs) {
    final hold = state.shape.hold;
    if (hold == null) return;
    emit(state.copyWith(fill: holdFractionAt(hold, nowMs)));
  }

  /// O aluno soltou uma nota certa do passo cedo ([release]). Não é erro: a
  /// cápsula esvazia a partir do enchimento que tinha (`release.fraction`), se
  /// [animate]; senão só some. Só o passo que a cápsula mostra conta.
  void onRelease(HoldRelease release, {required bool animate}) {
    final hold = state.shape.hold;
    if (hold == null || release.stepIndex != hold.index) return;
    final emptying = animate
        ? HoldEmptyingMark(serial: _nextSerial(), hold: hold)
        : state.shape.emptying;
    emit(
      HoldCapsuleState(
        shape: HoldShape(bursts: state.shape.bursts, emptying: emptying),
        fill: state.fill,
        emptyingFill: animate ? release.fraction : state.emptyingFill,
      ),
    );
  }

  /// O esvaziar de [serial] acabou (o controlador chegou a zero).
  void endEmptying(int serial) {
    if (state.shape.emptying?.serial != serial) return;
    emit(
      state.copyWith(
        shape: HoldShape(hold: state.shape.hold, bursts: state.shape.bursts),
      ),
    );
  }

  /// O esvaziar de uma soltura cedo está em [value] (de 0 a 1).
  void setEmptyingFill(double value) {
    if (state.shape.emptying == null) return;
    emit(state.copyWith(emptyingFill: value));
  }

  /// A explosão [serial] acabou: a animação dela já terminou.
  void endBurst(int serial) {
    final bursts = state.shape.bursts;
    if (!bursts.any((burst) => burst.serial == serial)) return;
    emit(
      state.copyWith(
        shape: HoldShape(
          hold: state.shape.hold,
          emptying: state.shape.emptying,
          bursts: [
            for (final burst in bursts)
              if (burst.serial != serial) burst,
          ],
        ),
      ),
    );
  }

  int _nextSerial() => ++_serial;
}
