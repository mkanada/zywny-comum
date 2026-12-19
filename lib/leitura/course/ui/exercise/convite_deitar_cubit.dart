// UX06: o convite para deitar o celular (`convite_deitar.dart`). O estado é só se o
// aluno já dispensou a faixa ("Agora não"), guardado no aparelho para não voltar a
// aparecer. Até a leitura terminar, a faixa não aparece (`lido`): sem isso, quem
// já dispensou veria a faixa piscar a cada exercício.

import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_diag/diag_log.dart';

/// O que o convite sabe. Imutável: cada mudança é um estado novo.
class ConviteDeitarState extends Equatable {
  const ConviteDeitarState({this.lido = false, this.dispensado = false});

  /// A gravação já foi lida (ou a leitura falhou: então o convite fica escondido).
  final bool lido;

  /// O aluno disse "Agora não": a faixa não volta mais.
  final bool dispensado;

  /// A faixa pode aparecer (quando a tela também disser que é o caso).
  bool get mostrar => lido && !dispensado;

  ConviteDeitarState copyWith({bool? lido, bool? dispensado}) =>
      ConviteDeitarState(
        lido: lido ?? this.lido,
        dispensado: dispensado ?? this.dispensado,
      );

  @override
  List<Object?> get props => [lido, dispensado];
}

/// O convite para deitar o celular. Lê a dispensa ao nascer e a grava quando o
/// aluno a dá; a falha de gravação só fica no registro (a dispensa vale nesta
/// execução mesmo assim).
class ConviteDeitarCubit extends Cubit<ConviteDeitarState> {
  ConviteDeitarCubit({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync(),
      super(const ConviteDeitarState()) {
    _pronto = _ler();
  }

  /// A chave da dispensa no aparelho.
  static const chave = 'exercise_rotate_hint:dispensado';

  final SharedPreferencesAsync _prefs;
  late final Future<void> _pronto;

  /// Completa quando a dispensa guardada foi lida (com sucesso ou não).
  Future<void> get pronto => _pronto;

  /// O aluno disse "Agora não": a faixa some e não volta.
  void dispensar() {
    if (isClosed) return;
    emit(state.copyWith(dispensado: true));
    unawaited(_gravar());
  }

  Future<void> _ler() async {
    try {
      final guardado = await _prefs.getBool(chave) ?? false;
      if (isClosed) return;
      // Se o aluno já deu "Agora não" nesta execução, a leitura não desfaz isso.
      emit(
        state.copyWith(lido: true, dispensado: state.dispensado || guardado),
      );
    } on Object catch (e) {
      DiagLog.log('exercicio', 'convite de deitar o celular: leitura: $e');
    }
  }

  Future<void> _gravar() async {
    try {
      await _prefs.setBool(chave, true);
    } on Object catch (e) {
      DiagLog.log('exercicio', 'convite de deitar o celular: gravação: $e');
    }
  }
}
