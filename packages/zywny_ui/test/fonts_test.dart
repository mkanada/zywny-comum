import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('as fontes de verdade carregaram (não é a FlutterTest)', (
    tester,
  ) async {
    double largura(String familia) {
      final p = TextPainter(
        text: TextSpan(
          text: 'Zywny',
          style: TextStyle(fontFamily: familia, fontSize: 20),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      return p.width;
    }

    // Na FlutterTest todo glifo tem a largura do tamanho: 5 letras × 20 = 100.
    expect(largura('NaoExiste'), 100);
    for (final f in [
      'IBMPlexSans_regular',
      'IBMPlexSans_600',
      'SourceSerif4_600',
      'Roboto',
    ]) {
      expect(largura(f), isNot(100), reason: f);
    }
  });
}
