// BL29: a cabeça de leitura da curva de velocity (`CaptureVelocityStrip`, EX08),
// em ms musicais: onde o som da gravação está agora. A tela do exercício a move
// enquanto "Ouvir o que toquei" toca. Não é motor: é só o estado que a faixa pinta.

import 'package:zywny_bloc/zywny_bloc.dart';

class PlayheadCubit extends Cubit<double> {
  PlayheadCubit(super.inicial);

  /// Move a cabeça para [ms]. Depois do `close`, não há o que mover; o mesmo tempo
  /// não emite de novo (ver `ChartCursorCubit.mover`).
  void mover(double ms) {
    if (isClosed || ms == state) return;
    emit(ms);
  }
}
