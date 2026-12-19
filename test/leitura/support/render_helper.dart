import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_comum/leitura/course/exercise/score_measures.dart';
import 'package:zywny_comum/leitura/course/score/score_key.dart';
import 'package:zywny_comum/render/verovio_paths.dart';
import 'package:zywny_comum/render/score_renderer.dart';
import 'package:zywny_comum/render/verovio_render.dart';

/// O checkout do verovio_flutter_bridge (ver [verovioBridgeDir]).
final kVerovioBridge = verovioBridgeDir();
final kLibverovioPath = '$kVerovioBridge/verovio/bindings/dart/libverovio.so';
final kVerovioDataPath = '$kVerovioBridge/verovio/data';

/// O Hymn_Grabber (as partituras dos hinos), vizinho deste repositório;
/// `HYMN_GRABBER` sobrescreve.
final kHymnGrabber = switch (Platform.environment['HYMN_GRABBER']) {
  final env? when env.isNotEmpty => env,
  _ => '../Hymn_Grabber',
};

/// A `libverovio.so` do bridge e os dados existem? Sem eles, os testes que
/// renderizam de verdade são pulados (como o `vsb_render_test.dart`).
bool get verovioAvailable =>
    File(kLibverovioPath).existsSync() &&
    Directory(kVerovioDataPath).existsSync();

/// Renderiza [bytes] pelo mesmo caminho do app nativo (arquivo temporário
/// com [fileName], `renderScoreToVsb`) e devolve o documento.
Future<VsbDocument> renderBytes(
  Uint8List bytes,
  String fileName, {
  int pageWidth = 1250,
  int pageHeight = 456,
  Map<String, Object> options = const {},
}) async {
  final tmp = await Directory.systemTemp.createTemp('zywny_i02');
  try {
    final input = File('${tmp.path}/$fileName')..writeAsBytesSync(bytes);
    return await renderScoreToVsb(
      VsbRenderRequest(
        inputPath: input.path,
        outputPath: '${tmp.path}/score.vsb',
        libraryPath: File(kLibverovioPath).absolute.path,
        resourcePath: Directory(kVerovioDataPath).absolute.path,
        pageWidth: pageWidth,
        pageHeight: pageHeight,
        options: options,
      ),
    );
  } finally {
    await tmp.delete(recursive: true);
  }
}

/// O retrato do Verovio de [bytes] (LP01), pelo mesmo caminho do app nativo:
/// arquivo temporário com [fileName] e `readScoreMusic`, com a `libverovio.so`
/// e os dados do bridge direto. Cópia do `zywny-comum/test/support/render_helper.dart`
/// (mantenha as duas iguais).
Future<MusicSnapshotResult> readMusicBytes(
  Uint8List bytes,
  String fileName, {
  Map<String, Object> options = const {},
}) async {
  final tmp = await Directory.systemTemp.createTemp('zywny_lp13');
  try {
    final input = File('${tmp.path}/$fileName')..writeAsBytesSync(bytes);
    return await readScoreMusic(
      inputPath: input.path,
      libraryPath: File(kLibverovioPath).absolute.path,
      resourcePath: Directory(kVerovioDataPath).absolute.path,
      options: options,
    );
  } finally {
    await tmp.delete(recursive: true);
  }
}

/// O `ScoreRenderer` dos testes: o mesmo ciclo do app nativo, mas com a
/// `libverovio.so` e os dados do bridge direto (o `path_provider` do app não
/// existe em `flutter test`).
class LibverovioRenderer implements ScoreRenderer {
  /// Quantas partituras já renderizou (para testes de "uma por rodada").
  int renders = 0;

  @override
  Future<RenderedScore> render(ScoreRenderRequest request) async {
    renders++;
    // Na zona raiz, não na do teste: a fila do Verovio (`renderScoreToVsb`) é
    // global e guarda o `Future` da última renderização. Criado na zona falsa de
    // um `testWidgets`, ele prende a fila: quem o espera depois agenda a
    // continuação nessa zona, que morre com o teste e nunca mais roda as suas
    // microtarefas, e toda leitura do Verovio que vem depois no mesmo arquivo
    // trava (T18 LP14: o `realPlan` depois de "tocar num passo feito").
    final document = await Zone.root.run(
      () => renderBytes(
        request.source,
        request.fileName,
        pageWidth: request.pageWidth,
        pageHeight: request.pageHeight,
        options: request.options,
      ),
    );
    return RenderedScore(document);
  }
}

/// O contador de compassos da prática acumulativa (EX22) com o Verovio dos
/// testes: o mesmo que o app usa, sobre o `LibverovioRenderer`.
Future<int> testMeasureCounter(Uint8List bytes, String fileName) =>
    writtenMeasureCounterOf(LibverovioRenderer())(bytes, fileName);

/// O leitor de armadura e extensão (EX05) com o Verovio dos testes.
Future<WrittenKey> testKeyReader(Uint8List bytes, String fileName) =>
    writtenKeyReaderOf(LibverovioRenderer())(bytes, fileName);
