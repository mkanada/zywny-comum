// Monta um componente no tema dos tokens, numa tela de tamanho fixo (DS02).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

/// Põe [child] numa tela de [size] (pixel 1), no `buildAppTheme()`, com 16 de
/// margem. A fonte de verdade vem do `flutter_test_config.dart`.
Future<void> pumpZ(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(400, 300),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
  await tester.pump();
}
