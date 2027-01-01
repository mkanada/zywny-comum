// Moldura das telas dos cursos (curso, lição, exercício): o tamanho do texto
// escolhido no "Aa" e o cabeçalho que, no celular deitado, sai do caminho.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_comum/ui/device_kind.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'package:zywny_comum/leitura/course/score/lesson_score.dart'
    show lessonPaperPxFor, lessonZoomFor;

/// Celular deitado: a altura é curta e cada linha do cabeçalho pesa. O
/// cabeçalho fica mais baixo e, nas telas que rolam, some ao descer e volta
/// ao subir.
bool courseCompactHeader(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width > size.height && size.height < 500;
}

/// Altura da barra do cabeçalho conforme [courseCompactHeader].
double courseToolbarHeight(BuildContext context) =>
    courseCompactHeader(context) ? 44 : kToolbarHeight;

/// Ampliação base das partituras do curso no celular, antes do "Aa": com o
/// papel 1:1 (mesmo `unit` dos hinos) as notas ainda saíam miúdas perto do
/// texto da lição.
const double kPhoneLessonScoreZoom = 1.3;

/// Largura do papel do Verovio (pixels do dispositivo, ver
/// `lessonScoreLayout`) para uma caixa de [boxWidth] pontos lógicos. O
/// `ScoreView` estica a página até a largura da caixa: papel mais estreito
/// = partitura maior. Segue o tamanho do texto da tela (o "Aa" e a fonte do
/// sistema), então aumentar a letra aumenta a partitura junto.
///
/// No celular em pé o zoom cai até o papel chegar a 700 px (UX07; ver
/// `lessonZoomFor`), com piso de 0,9. Os demais casos seguem o zoom de sempre.
double lessonScorePaperPx(BuildContext context, double boxWidth) =>
    lessonPaperPxFor(
      boxWidth * MediaQuery.devicePixelRatioOf(context),
      _lessonZoomOf(context, boxWidth),
    );

/// Altura do papel, em pixels, de uma caixa de [boxWidth] por [boxHeight]. A
/// página tem uma escala só: a da largura. Por isso a altura usa o zoom que a
/// largura da caixa pediu, e não o da própria altura (no celular em pé, a caixa
/// baixa não mudaria o zoom e a página esticaria).
double lessonScorePaperHeightPx(
  BuildContext context,
  double boxWidth,
  double boxHeight,
) => lessonPaperPxFor(
  boxHeight * MediaQuery.devicePixelRatioOf(context),
  _lessonZoomOf(context, boxWidth),
);

/// O zoom do papel para uma caixa de [boxWidth] (ver [lessonScorePaperPx]).
double _lessonZoomOf(BuildContext context, double boxWidth) {
  final phone =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  final baseZoom =
      (phone ? kPhoneLessonScoreZoom : 1.0) *
      MediaQuery.textScalerOf(context).scale(1);
  return lessonZoomFor(
    boxPx: boxWidth * MediaQuery.devicePixelRatioOf(context),
    baseZoom: baseZoom,
    kind: deviceKindOf(context),
    portrait: MediaQuery.orientationOf(context) == Orientation.portrait,
  );
}

/// Passos do "Aa" (multiplicam o tamanho de fonte do sistema).
const kCourseTextScales = [0.85, 1.0, 1.15, 1.3, 1.5, 1.75, 2.0];

/// Aplica [SettingsState.courseTextScale] ao texto de [child], por cima do
/// tamanho de fonte do sistema.
class CourseTextScale extends StatelessWidget {
  const CourseTextScale({
    super.key,
    required this.settings,
    required this.child,
  });

  final SettingsCubit settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<SettingsCubit, SettingsState, double>(
      bloc: settings,
      selector: (state) => state.courseTextScale,
      builder: (context, factor) {
        if (factor == 1.0) return child;
        final system = MediaQuery.textScalerOf(context);
        return MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(system.scale(1) * factor)),
          child: child,
        );
      },
    );
  }
}

/// Botão "Aa" do cabeçalho: abre a escolha do tamanho do texto.
class CourseTextSizeButton extends StatelessWidget {
  const CourseTextSizeButton({super.key, required this.settings});

  final SettingsCubit settings;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Tamanho do texto',
      icon: const Icon(Icons.text_fields),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => _TextSizeSheet(settings: settings),
      ),
    );
  }
}

class _TextSizeSheet extends StatelessWidget {
  const _TextSizeSheet({required this.settings});

  final SettingsCubit settings;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<SettingsCubit, SettingsState, double>(
      bloc: settings,
      selector: (state) => state.courseTextScale,
      builder: (context, current) {
        final t = context.zt;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(t.space.l, 0, t.space.l, t.space.l),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Tamanho do texto', style: t.text.bodyStrong),
                const ZGap(ZSpace.m),
                _stepper(context, current),
                TextButton(
                  onPressed: current == 1.0
                      ? null
                      : () => settings.setCourseTextScale(1.0),
                  child: const Text('Tamanho normal'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Os botões de diminuir e aumentar, e a porcentagem entre eles.
  Widget _stepper(BuildContext context, double current) {
    final smaller = _courseTextScaleStep(current, -1);
    final bigger = _courseTextScaleStep(current, 1);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.outlined(
          tooltip: 'Diminuir o texto',
          onPressed: smaller == null
              ? null
              : () => settings.setCourseTextScale(smaller),
          icon: const Icon(Icons.text_decrease),
        ),
        SizedBox(
          width: 88,
          child: Text(
            '${(current * 100).round()}%',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: context.zt.text.section.fontSize,
              color: context.zt.colors.ink,
            ),
          ),
        ),
        IconButton.outlined(
          tooltip: 'Aumentar o texto',
          onPressed: bigger == null
              ? null
              : () => settings.setCourseTextScale(bigger),
          icon: const Icon(Icons.text_increase),
        ),
      ],
    );
  }
}

/// A escala de [kCourseTextScales] vizinha de [current]: a maior menor que ela
/// (`direction` negativo) ou a menor maior (positivo); `null` nos extremos.
double? _courseTextScaleStep(double current, int direction) {
  final candidates = direction > 0
      ? kCourseTextScales.where((s) => s > current + 0.001)
      : kCourseTextScales.reversed.where((s) => s < current - 0.001);
  return candidates.isEmpty ? null : candidates.first;
}

/// Tela de curso que rola inteira: o cabeçalho é uma `SliverAppBar` — fixo
/// em pé; no celular deitado ([courseCompactHeader]) baixo, sumindo ao rolar
/// para baixo e voltando ao rolar para cima. O conteúdo fica numa coluna de
/// até [maxWidth], centrada, com o texto no tamanho do "Aa".
class CourseScrollScaffold extends StatelessWidget {
  const CourseScrollScaffold({
    super.key,
    required this.settings,
    required this.backgroundColor,
    required this.title,
    required this.children,
    this.leading,
    this.actions = const [],
    this.topPadding = 0,
    this.onScroll,
    this.maxWidth,
  });

  final SettingsCubit settings;
  final Color backgroundColor;
  final Widget title;
  final Widget? leading;
  final List<Widget> actions;
  final List<Widget> children;
  final double topPadding;
  final NotificationListenerCallback<ScrollNotification>? onScroll;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final compact = courseCompactHeader(context);
    final view = MediaQuery.viewPaddingOf(context);
    final t = context.zt;
    final maxWidth = this.maxWidth ?? t.layout.maxContentWidth;
    return Scaffold(
      backgroundColor: backgroundColor,
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Coluna centrada de até [maxWidth]; 16 de folga nos lados, mais a
          // barra do sistema quando o celular está deitado.
          final extra = (constraints.maxWidth - maxWidth) / 2;
          final left = t.space.l + (extra > 0 ? extra : 0) + view.left;
          final right = t.space.l + (extra > 0 ? extra : 0) + view.right;
          final scroll = CustomScrollView(
            slivers: [
              _appBar(context, compact),
              SliverPadding(
                // O fim fica acima da barra de botões do Android.
                padding: EdgeInsets.fromLTRB(
                  left,
                  topPadding,
                  right,
                  t.space.xl + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: CourseTextScale(
                  settings: settings,
                  child: SliverList(
                    delegate: SliverChildListDelegate(children),
                  ),
                ),
              ),
            ],
          );
          final callback = onScroll;
          return callback == null
              ? scroll
              : NotificationListener<ScrollNotification>(
                  onNotification: callback,
                  child: scroll,
                );
        },
      ),
    );
  }

  /// O cabeçalho: fixo, ou (no celular deitado) some ao descer e volta ao subir.
  Widget _appBar(BuildContext context, bool compact) => SliverAppBar(
    backgroundColor: context.zt.colors.panelSide,
    surfaceTintColor: Colors.transparent,
    pinned: !compact,
    floating: compact,
    snap: compact,
    toolbarHeight: courseToolbarHeight(context),
    leading: leading,
    automaticallyImplyLeading: leading == null,
    title: title,
    actions: actions,
  );
}

/// Atalho do autor no desktop (I12): Ctrl+R recarrega o rascunho. Fora do
/// desktop (e na Web), [child] fica sem atalho.
class DraftReloadShortcut extends StatelessWidget {
  const DraftReloadShortcut({
    super.key,
    required this.onReload,
    required this.child,
  });

  final VoidCallback onReload;
  final Widget child;

  static bool get _desktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  Widget build(BuildContext context) {
    if (!_desktop) return child;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyR, control: true): onReload,
      },
      child: child,
    );
  }
}

/// A faixa "Rascunho, não verificado" (I12) de um curso de rascunho aberto
/// sem a faixa do Recarregar: o progresso dele não é guardado. [margin] a
/// encaixa na tela (embaixo na do curso, em cima na da lição).
class DraftNotice extends StatelessWidget {
  const DraftNotice({super.key, this.margin = EdgeInsets.zero});

  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Container(
      margin: margin,
      padding: EdgeInsets.symmetric(horizontal: t.space.m, vertical: t.space.s),
      decoration: BoxDecoration(
        color: t.colors.okTint.withValues(alpha: 0.12),
        border: Border.all(color: t.colors.okTint.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(t.radius.m),
      ),
      child: Text(
        'Rascunho, não verificado — o progresso aqui não é guardado.',
        style: t.text.caption.copyWith(color: t.colors.ink),
      ),
    );
  }
}
