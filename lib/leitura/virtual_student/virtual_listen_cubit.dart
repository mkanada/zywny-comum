// BL22 (AV09): o estado do gesto do botão de ouvir. O anel que enche em volta do
// botão (`ringAt`), a espera de `hold` (2 s) e o "segurou até o fim" (`held`, que faz o
// toque ao soltar não ouvir). O widget guarda o `AnimationController` e a geometria; o
// disparo (vibrar e abrir o diálogo) sai no `BlocListener` dele, não daqui.

import 'dart:async';
import 'dart:ui' show Rect;

import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';

/// O gesto: onde o anel se desenha (`null`: sem anel), e se a espera já passou.
class VirtualListenState extends Equatable {
  const VirtualListenState({this.ringAt, this.held = false});

  /// A caixa do anel, na caixa do gesto; `null` quando não se segura.
  final Rect? ringAt;

  /// Segurou até o fim: o toque que o botão faz ao soltar não ouve.
  final bool held;

  @override
  List<Object?> get props => [ringAt, held];
}

/// A espera do gesto. [hold] é quanto se segura para o aluno virtual abrir.
class VirtualListenCubit extends Cubit<VirtualListenState> {
  VirtualListenCubit({required this.clock, required this.hold})
    : super(const VirtualListenState());

  /// O relógio do app (CT05e): a espera do `hold` é contada nele.
  final AppClock clock;

  final Duration hold;

  AppTimer? _timer;

  /// O toque caiu no botão: o anel aparece na caixa [at] e a espera começa. Um novo
  /// toque zera o "segurou até o fim".
  void press(Rect at) {
    _timer?.cancel();
    _timer = clock.timer(hold, _fire);
    emit(VirtualListenState(ringAt: at));
  }

  /// Soltou (ou o gesto foi cancelado): o anel some e a espera acaba. Não zera `held`:
  /// o toque que o botão ainda faz ao soltar precisa vê-lo.
  void release() {
    _timer?.cancel();
    _timer = null;
    emit(VirtualListenState(held: state.held));
  }

  /// Passaram os [hold] segurando.
  void _fire() {
    _timer = null;
    emit(VirtualListenState(ringAt: state.ringAt, held: true));
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
