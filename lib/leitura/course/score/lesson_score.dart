import 'dart:convert' show latin1;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show FlutterError, WidgetsBinding;

import 'package:zywny_comum/render/layout_options.dart'
    show
        kLayoutGroups,
        kPageSizeKeys,
        kPhoneUnit,
        layoutOverridesFrom,
        screenUnit,
        tabletUnit;
import 'package:zywny_comum/ui/device_kind.dart';
import 'package:zywny_comum/render/page_size.dart' show kVerovioMinPageHeight;

import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';

import 'abc_source.dart';

/// Uma partitura pronta para o `ScoreRenderRequest`: os bytes e o nome do
/// arquivo (a **extensão** informa o formato nos logs; o Verovio detecta
/// pelo conteúdo, nativo e Web).
class LessonScoreSource {
  const LessonScoreSource(this.bytes, this.fileName);

  final Uint8List bytes;
  final String fileName;
}

/// De onde sai toda partitura de uma lição: marca `zywny-score`, exercício
/// com `abc:`/`file:` ou rodada sorteada ([fromMusicXml]).
///
/// - `abc:` sem `X:` ganha o cabeçalho de [abcSource] (`clef`, `key`,
///   `time`); com `X:` passa intacto.
/// - `file:` lê o `.musicxml` da pasta e passa direto.
Future<LessonScoreSource> scoreSourceFor(
  ScoreMark mark,
  CourseFiles files,
) async {
  final source = mark.source;
  switch (source) {
    case AbcSource():
      final abc = abcSource(
        source.abc,
        header: AbcHeader(clef: mark.clef, key: mark.key, time: mark.time),
      );
      return LessonScoreSource(utf8Bytes(abc), 'lesson.abc');
    case FileSource():
      final bytes = await files.read(source.path);
      final name = source.path.split('/').last;
      return LessonScoreSource(bytes, name);
  }
}

/// O MusicXML de uma rodada sorteada (`round_score.dart`).
LessonScoreSource fromMusicXml(String xml) =>
    LessonScoreSource(utf8Bytes(xml), 'round.musicxml');

/// Tamanho de página e opções do Verovio para uma partitura pequena de
/// lição ou de exercício: sem cabeçalho nem rodapé, altura ajustada ao
/// conteúdo e margens enxutas.
///
/// [widthPx] é a largura em pixels do dispositivo da caixa da partitura: o
/// papel do Verovio é medido em décimos de milímetro e o app desenha 1:1
/// (ver `kFallbackPageWidth` em `render/page_size.dart`). [pageHeight] é um
/// teto — `adjustPageHeight` encolhe a página ao que a música ocupa; se o
/// conteúdo não couber, o Verovio abre mais sistemas/páginas.
///
/// [heightPx], quando dado, é a altura da caixa na mesma medida: a página
/// passa a ter no máximo essa altura e o que não couber vai para a página
/// seguinte, que o player vira (como nos hinos). Sem ele, a música inteira
/// cabia numa página alta que a tela encolhia até caber — numa peça de
/// duas pautas, as notas ficavam miúdas.
///
/// No celular ([phone], padrão: Android/iOS) a notação usa o mesmo `unit`
/// dos hinos ([kPhoneUnit]): com o `unit` do desktop as notas saíam miúdas
/// na tela pequena.
class LessonScoreLayout {
  const LessonScoreLayout({
    required this.pageWidth,
    required this.pageHeight,
    required this.options,
  });

  final int pageWidth;
  final int pageHeight;
  final Map<String, Object> options;

  /// A mesma página com as quebras que a partitura escreve ([source], se ela as
  /// tem) e o que a pessoa mudou no painel de layout ([overrides]).
  LessonScoreLayout edited({
    Map<String, Object?>? overrides,
    Uint8List? source,
  }) => LessonScoreLayout(
    pageWidth: pageWidth,
    pageHeight: pageHeight,
    options: {
      ...options,
      // Partitura com quebra de sistema escrita (o começo de cada frase, T08).
      if (source != null && hasEncodedBreaks(source)) ...encodedBreakOptions,
      // O que a pessoa mudou no painel de layout (`SettingsState.scoreLayout`);
      // a página vem da caixa da partitura, então o tamanho dela não entra.
      ..._verovioOverrides(overrides),
    },
  );
}

/// Margem lateral da partitura da lição (unidades do Verovio) fora do celular.
const kLessonMargin = 160;

/// Celular, em pé (UX07) e deitado (UX19, N22): a margem lateral é 40. Em pé,
/// com ela caem ao menos 2 compassos de 4/4 em semínimas por sistema depois do
/// primeiro (medido com o Verovio: papel de 700 a 830 px dá 2; de 680 px, 1).
/// Tablet e desktop seguem com [kLessonMargin].
const kPhoneMargin = 40;

/// Papel mínimo do celular em pé, em pixels do aparelho: a medida em que a
/// margem de 40 deixa 2 compassos por sistema. A caixa da partitura tem o papel
/// de `caixa × densidade / zoom` (ver `lessonScorePaperPx`).
const kPhonePortraitMinPaperPx = 700;

/// Piso do zoom do celular em pé: a nota sai `unit × zoom / densidade`, e com o
/// `unit` fixo em 12 ela fica em ~5,4 pt no 720p com zoom 0,9 (contra ~5,9 pt no
/// 1080p de hoje, em pé e deitado; 7,8 pt no 720p com o zoom de 1,3 de antes).
/// Abaixo disso a nota fica miúda demais. Para caixas de menos de 630 px
/// (`0,9 × 700`) o zoom para no piso e o papel fica **abaixo** de 700 px: nessa
/// caixa, 2 compassos por sistema não são garantidos.
const kPhonePortraitZoomFloor = 0.9;

/// Se a janela do app está em pé. Como [currentDeviceKind], lê o aparelho sem
/// contexto (um `initState`, o Cubit de um desenho); sem janela (código de Dart
/// puro, sem binding), não está em pé: vale o que sempre valeu.
bool get currentPortrait {
  final view = _windowView;
  if (view == null) return false;
  final size = view.physicalSize;
  return size.height > size.width;
}

/// A janela do app: a do binding (que os testes de widget redimensionam) ou,
/// sem binding, a do `dart:ui`.
ui.FlutterView? get _windowView {
  try {
    return WidgetsBinding.instance.platformDispatcher.implicitView;
  } on FlutterError {
    return ui.PlatformDispatcher.instance.implicitView;
  }
}

/// O celular em pé: o caso em que o UX07 muda o zoom e o papel. Tablet e
/// desktop, e o celular deitado, seguem como antes nesses dois. (A margem do
/// celular é outra coisa: vale em pé e deitado, ver [lessonMarginFor].)
bool isPhonePortrait(DeviceKind kind, bool portrait) =>
    kind == DeviceKind.phone && portrait;

/// Margem lateral da partitura (unidades do Verovio): [kPhoneMargin] no celular,
/// em pé ou deitado (UX19), e [kLessonMargin] nos demais.
int lessonMarginFor({required DeviceKind kind}) =>
    kind == DeviceKind.phone ? kPhoneMargin : kLessonMargin;

/// Zoom da partitura, em que o papel é `caixa × densidade / zoom`. Fora do
/// celular em pé, [baseZoom] (como antes). No celular em pé o zoom cai até o
/// papel chegar a [kPhonePortraitMinPaperPx] (zoom máximo = caixa / 700), mas
/// não abaixo de [kPhonePortraitZoomFloor].
double lessonZoomFor({
  required double boxPx,
  required double baseZoom,
  required DeviceKind kind,
  required bool portrait,
}) {
  if (!isPhonePortrait(kind, portrait)) return baseZoom;
  final ceiling = boxPx / kPhonePortraitMinPaperPx;
  return math.max(kPhonePortraitZoomFloor, math.min(baseZoom, ceiling));
}

/// Largura do papel em pixels do aparelho para a caixa de [boxPx] com o [zoom].
double lessonPaperPxFor(double boxPx, double zoom) =>
    (boxPx / zoom).roundToDouble();

/// Largura do papel da prévia (`TrainingPreviewCubit`), que recebe a largura da
/// tela em pontos (300 a 900, como antes). No celular em pé não vai abaixo de
/// [kPhonePortraitMinPaperPx]; fora dele, é a largura de sempre.
double lessonPreviewPaperPx(double largura) {
  final width = largura.clamp(300, 900).round();
  return lessonPageWidthFor(
    width,
    kind: currentDeviceKind,
    portrait: currentPortrait,
  ).toDouble();
}

/// Largura da página do Verovio ([widthPx] em pixels) para o aparelho e a
/// posição dados: no celular em pé não vai abaixo de [kPhonePortraitMinPaperPx].
int lessonPageWidthFor(
  int widthPx, {
  required DeviceKind kind,
  required bool portrait,
}) {
  final clamped = widthPx.clamp(kLessonMinWidth, kLessonMaxWidth);
  return isPhonePortrait(kind, portrait)
      ? math.max(clamped, kPhonePortraitMinPaperPx)
      : clamped;
}

LessonScoreLayout lessonScoreLayout(
  double widthPx, {
  double? heightPx,
  DeviceKind? kind,
  double? pixelRatio,
}) {
  final device = kind ?? currentDeviceKind;
  final margin = lessonMarginFor(kind: device);
  return LessonScoreLayout(
    pageWidth: widthPx.round().clamp(kLessonMinWidth, kLessonMaxWidth),
    pageHeight:
        heightPx?.round().clamp(kVerovioMinPageHeight, kLessonPageHeight) ??
        kLessonPageHeight,
    options: {
      ...lessonScoreOptions,
      'pageMarginLeft': margin,
      'pageMarginRight': margin,
      'unit': switch (device) {
        DeviceKind.phone => kPhoneUnit,
        DeviceKind.tablet => tabletUnit(pixelRatio ?? currentPixelRatio),
        // A largura chega em pixels do aparelho: o `unit` segue a densidade.
        DeviceKind.desktop => screenUnit(
          (lessonScoreOptions['unit']! as num).toDouble(),
          pixelRatio ?? currentPixelRatio,
        ),
      },
    },
  );
}

/// Se o MusicXML de [source] traz quebra de sistema escrita
/// (`<print new-system="yes"/>`).
bool hasEncodedBreaks(Uint8List source) =>
    latin1.decode(source, allowInvalid: true).contains('new-system="yes"');

/// As quebras escritas valem e o Verovio ainda quebra sozinho o sistema que
/// não cabe. No `smart`, a quebra escrita só vale se o sistema já usa a
/// fração `breaksSmartSb` da largura (0,66 por padrão): com 0, a frase curta
/// não se junta à seguinte. O `auto` ignora as quebras escritas.
const encodedBreakOptions = <String, Object>{
  'breaks': 'smart',
  'breaksSmartSb': 0.0,
};

/// As opções que a pessoa mudou, já com as chaves do Verovio. Diferente de
/// `layoutOptionsToSend`, não descarta o valor igual ao padrão do Verovio: o
/// padrão da lição pode ser outro (margens, `unit`), e voltar a ele é uma
/// escolha.
Map<String, Object> _verovioOverrides(Map<String, Object?>? stored) {
  final values = layoutOverridesFrom(stored);
  final out = <String, Object>{};
  for (final group in kLayoutGroups) {
    for (final option in group.options) {
      final value = values[option.key];
      if (value == null || kPageSizeKeys.contains(option.key)) continue;
      for (final key in option.verovioKeys) {
        out[key] = value;
      }
    }
  }
  return out;
}

const kLessonMinWidth = 500;
const kLessonMaxWidth = 10000;
const kLessonPageHeight = 2000;

/// A largura do papel (em pixels, a medida de `lessonScorePaperPx`) quando a
/// caixa da partitura ainda não foi medida ou não tem largura: as perguntas
/// sorteiam antes de haver partitura na tela.
const kDefaultPaperWidthPx = 1800.0;

/// As opções do Verovio de [lessonScoreLayout] no desktop (a página vai à
/// parte; no celular o `unit` vira [kPhoneUnit], e a margem lateral, a de
/// [lessonMarginFor]).
const lessonScoreOptions = <String, Object>{
  'adjustPageHeight': true,
  'header': 'none',
  'footer': 'none',
  'breaks': 'auto',
  'pageMarginTop': 40,
  'pageMarginBottom': 40,
  'pageMarginLeft': kLessonMargin,
  'pageMarginRight': kLessonMargin,
  'unit': 6,
};
