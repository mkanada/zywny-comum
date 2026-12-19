// UX16, N12: o "Use este exercício" mostra o bloco com a lista de ids da parte do aluno
// (`student:`) recolhida numa linha, e "Mostrar tudo" a abre (`course_use_dialog.dart`).
// O Cubit guarda só se a lista está aberta. Copiar e Compartilhar levam o bloco inteiro,
// de qualquer jeito: quem recolhe é a tela, não o bloco.
import 'package:zywny_bloc/zywny_bloc.dart';

/// O que o diálogo sabe: se a lista de ids está aberta (`true`) ou recolhida.
class CourseUseState extends Equatable {
  const CourseUseState({this.mostrarTudo = false});

  /// A lista de ids da parte do aluno aparece inteira (senão, a linha recolhida).
  final bool mostrarTudo;

  CourseUseState copyWith({bool? mostrarTudo}) =>
      CourseUseState(mostrarTudo: mostrarTudo ?? this.mostrarTudo);

  @override
  List<Object?> get props => [mostrarTudo];
}

class CourseUseCubit extends Cubit<CourseUseState> {
  CourseUseCubit() : super(const CourseUseState());

  /// "Mostrar tudo" e "Recolher": troca se a lista de ids aparece inteira.
  void alternar() => emit(state.copyWith(mostrarTudo: !state.mostrarTudo));
}
