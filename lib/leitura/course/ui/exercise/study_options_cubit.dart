// BL30b: as opções de estudo da tela do exercício (`exercise_screen.dart`): o
// andamento escolhido (I08, EX22), o metrônomo da rodada com tempo e a gaveta
// "Opções de estudo" do celular. Não é motor: quem usa o andamento e o metrônomo
// (a rodada e o "ouvir antes") lê o estado na hora de montar ou de mudar.

import 'package:zywny_bloc/zywny_bloc.dart';

/// O que as opções de estudo guardam. Imutável: cada mudança é um estado novo.
class StudyOptionsState extends Equatable {
  const StudyOptionsState({
    this.chosenSpeed,
    this.metronomeOn = true,
    this.optionsOpen = false,
  });

  /// O andamento escolhido (1,0 = o escrito). `null` até a primeira rodada com
  /// tempo, que o põe no `startSpeed` do exercício.
  final double? chosenSpeed;

  /// O metrônomo da rodada com tempo: ligado por padrão, na rodada inteira.
  final bool metronomeOn;

  /// A gaveta "Opções de estudo" está aberta (celular).
  final bool optionsOpen;

  StudyOptionsState copyWith({
    double? chosenSpeed,
    bool? metronomeOn,
    bool? optionsOpen,
  }) => StudyOptionsState(
    chosenSpeed: chosenSpeed ?? this.chosenSpeed,
    metronomeOn: metronomeOn ?? this.metronomeOn,
    optionsOpen: optionsOpen ?? this.optionsOpen,
  );

  @override
  List<Object?> get props => [chosenSpeed, metronomeOn, optionsOpen];
}

/// As opções de estudo de uma tela de exercício. Quem move o metrônomo na
/// rodada e no "ouvir antes" é a tela (`ExerciseRoundCubit`), que lê este estado.
class StudyOptionsCubit extends Cubit<StudyOptionsState> {
  StudyOptionsCubit() : super(const StudyOptionsState());

  /// O aluno escolheu o andamento [value] (1,0 = o escrito).
  void definirAndamento(double value) =>
      _emitir(state.copyWith(chosenSpeed: value));

  /// Põe o andamento de partida [startSpeed] se o aluno ainda não escolheu um: a
  /// rodada com tempo faz isso antes de montar.
  void garantirAndamento(double startSpeed) {
    if (state.chosenSpeed != null) return;
    _emitir(state.copyWith(chosenSpeed: startSpeed));
  }

  /// Liga ou desliga o metrônomo da rodada.
  void alternarMetronomo() =>
      _emitir(state.copyWith(metronomeOn: !state.metronomeOn));

  /// Abre a gaveta "Opções de estudo" (celular).
  void abrirOpcoes() => _emitir(state.copyWith(optionsOpen: true));

  /// Fecha a gaveta "Opções de estudo".
  void fecharOpcoes() => _emitir(state.copyWith(optionsOpen: false));

  void _emitir(StudyOptionsState novo) {
    if (isClosed) return;
    emit(novo);
  }
}
