// Padrão de referência do BLoC (BL01): o estado é imutável (Equatable e
// copyWith) e o Cubit mora ao lado da tela, que o cria com
// BlocProvider(create:) e o fecha. Trabalho assíncrono confere `isClosed`
// antes do `emit`, porque um emit depois do close lança erro.

import 'dart:ui' show Offset;

import 'package:zywny_bloc/zywny_bloc.dart';

/// Toques seguidos no cabeçalho do "Sobre" que abrem o catálogo do design
/// system (DS04), como as opções de desenvolvedor do Android.
const int kAboutCatalogTaps = 7;

/// Quanto o dedo pode andar entre apertar e soltar para ainda ser um toque
/// (o `kTouchSlop` do Flutter). Mais que isso é arrasto, que rola a tela.
const double kAboutTapSlop = 18;

/// O que a tela "Sobre o Zywny" mostra além do texto fixo: a versão do app.
class AboutState extends Equatable {
  const AboutState({
    this.version = '',
    this.catalogTaps = 0,
    this.catalogOpens = 0,
  });

  /// "Versão 1.0.3 (4)", ou vazio enquanto carrega (ou se o aparelho não sabe).
  final String version;

  /// Os toques seguidos no cabeçalho, até [kAboutCatalogTaps].
  final int catalogTaps;

  /// Quantas vezes o catálogo foi pedido; o `BlocListener` abre quando sobe.
  final int catalogOpens;

  AboutState copyWith({String? version, int? catalogTaps, int? catalogOpens}) =>
      AboutState(
        version: version ?? this.version,
        catalogTaps: catalogTaps ?? this.catalogTaps,
        catalogOpens: catalogOpens ?? this.catalogOpens,
      );

  @override
  List<Object?> get props => [version, catalogTaps, catalogOpens];
}

/// Lê a versão do app uma vez, para o cabeçalho da tela "Sobre".
class AboutCubit extends Cubit<AboutState> {
  AboutCubit({required this.loadVersion}) : super(const AboutState());

  /// De onde vem a versão; os testes trocam por um texto fixo.
  final Future<String> Function() loadVersion;

  Future<void> load() async {
    final version = await loadVersion();
    if (isClosed) return;
    emit(state.copyWith(version: version));
  }

  /// Onde o dedo apertou o cabeçalho; não é estado da tela, só a conta do
  /// toque (o cabeçalho usa um `Listener`, que não entra na arena de gestos,
  /// para não atrasar a rolagem que começa nele).
  Offset? _pressedAt;

  /// O dedo apertou o cabeçalho em [at].
  void pressHeader(Offset at) => _pressedAt = at;

  /// O dedo soltou em [at]: conta um toque se ele não andou mais que
  /// [kAboutTapSlop] (arrasto não conta).
  void releaseHeader(Offset at) {
    final pressed = _pressedAt;
    _pressedAt = null;
    if (pressed == null || (at - pressed).distance > kAboutTapSlop) return;
    tapHeader();
  }

  /// O toque foi cancelado (o sistema tomou o ponteiro): não conta.
  void cancelHeader() => _pressedAt = null;

  /// Um toque no cabeçalho. O sétimo seguido pede o catálogo e zera a conta.
  void tapHeader() {
    final taps = state.catalogTaps + 1;
    if (taps < kAboutCatalogTaps) {
      emit(state.copyWith(catalogTaps: taps));
      return;
    }
    emit(state.copyWith(catalogTaps: 0, catalogOpens: state.catalogOpens + 1));
  }
}
