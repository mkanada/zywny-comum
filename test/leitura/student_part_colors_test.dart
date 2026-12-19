// A cor da parte do aluno (LP11) e a faixa atrás dela. A regra que este teste
// guarda: a cor do aluno tem de se distinguir das outras da paleta do treino
// (o azul da nota esperada foi o problema que a fez mudar para teal).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/ui/student_part_colors.dart';
import 'package:zywny_comum/practice/practice_colors.dart';
import 'package:zywny_ui/zywny_ui.dart';

/// Distância entre duas cores em RGB (0 a ~441). Grosseira, mas basta para ver
/// que duas cores são quase iguais (o azul antigo do aluno dava ~28 contra o
/// da nota esperada).
double _rgbDistance(Color a, Color b) {
  int ch(Color c, int shift) => (c.toARGB32() >> shift) & 0xFF;
  final dr = ch(a, 16) - ch(b, 16);
  final dg = ch(a, 8) - ch(b, 8);
  final db = ch(a, 0) - ch(b, 0);
  return math.sqrt(dr * dr + dg * dg + db * db);
}

void main() {
  test('a cor padrão do aluno é a da paleta (kPracticeStudentColor)', () {
    expect(kStudentPartColor, kPracticeStudentColor);
  });

  test('a cor do aluno não se confunde com as outras da paleta', () {
    final others = <String, Color>{
      'nota certa': kPracticeCorrectColor,
      'nota esperada': kPracticePendingColor,
      'nota errada': kPracticeWrongColor,
      'acento': ZClassicPalette.accent,
      'tempo': kPracticeOffBeatColor,
      'compasso reprovado': kPracticeMeterMarkColor,
    };
    for (final e in others.entries) {
      expect(
        _rgbDistance(kStudentPartColor, e.value),
        greaterThan(60),
        reason: 'a parte do aluno está perto demais de "${e.key}"',
      );
    }
  });

  test('a faixa é a cor do aluno com 14% de opacidade', () {
    const part = Color(0xFF00838F);
    final band = studentBandOf(part);
    expect(band.r, part.r);
    expect(band.g, part.g);
    expect(band.b, part.b);
    expect(band.a, closeTo(0x24 / 255, 0.001));
  });

  test('a faixa segue a cor escolhida, não a padrão', () {
    const other = Color(0xFF6A1B9A);
    expect(studentBandOf(other).toARGB32() & 0x00FFFFFF, 0x6A1B9A);
    expect(studentBandOf(other), isNot(studentBandOf(kStudentPartColor)));
  });
}
