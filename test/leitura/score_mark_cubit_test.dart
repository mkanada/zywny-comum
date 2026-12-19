import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/ui/score_mark_cubit.dart';
import 'package:zywny_comum/render/score_renderer.dart';
import 'package:zywny_course_format/course_files.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'support/practice_fakes.dart';

final _mark = ScoreMark(
  line: 1,
  source: const AbcSource('X:1\nK:C\nCDEF|'),
  clef: Clef.treble,
);

const _azul = Color(0xFF00838F);

class _NoFiles implements CourseFiles {
  const _NoFiles();

  @override
  String get label => 'nenhum';

  @override
  Future<List<String>> list() async => const [];

  @override
  Future<Uint8List> read(String path) async => Uint8List(0);
}

/// Um renderizador que conta os pedidos e sempre falha (sem o Verovio).
class _FalhaRenderer implements ScoreRenderer {
  int pedidos = 0;

  @override
  Future<RenderedScore> render(ScoreRenderRequest request) async {
    pedidos++;
    throw StateError('sem o Verovio');
  }
}

void main() {
  blocTest<ScoreMarkCubit, ScoreMarkState>(
    'tocar antes de a partitura estar pronta não faz nada',
    build: () => ScoreMarkCubit(
      clock: ManualClock(DateTime(2026)),
      mark: _mark,
      files: const _NoFiles(),
    ),
    act: (cubit) => cubit.toggle(FakeSoundEngine()),
    expect: () => <ScoreMarkState>[],
  );

  test('o estado começa carregando, sem erro e sem tocar', () {
    final cubit = ScoreMarkCubit(
      clock: ManualClock(DateTime(2026)),
      mark: _mark,
      files: const _NoFiles(),
    );
    addTearDown(cubit.close);

    expect(cubit.state, const ScoreMarkState());
    expect(cubit.document, isNull);
  });

  blocTest<ScoreMarkCubit, ScoreMarkState>(
    'uma falha ao desenhar vira erro, e pedir a mesma largura e cor não refaz',
    build: () => ScoreMarkCubit(
      clock: ManualClock(DateTime(2026)),
      mark: _mark,
      files: const _NoFiles(),
      renderer: _FalhaRenderer(),
      afterFrame: (action) {},
    ),
    act: (cubit) async {
      await cubit.renderizar(800, _azul);
      await cubit.renderizar(800, _azul);
    },
    expect: () => [
      isA<ScoreMarkState>()
          .having((s) => s.loading, 'carrega', isFalse)
          .having((s) => s.error, 'erro', isNotNull),
    ],
    verify: (cubit) {
      expect(cubit.document, isNull);
      expect((cubit.renderer as _FalhaRenderer).pedidos, 1);
    },
  );

  blocTest<ScoreMarkCubit, ScoreMarkState>(
    'a cor nova sem largura nova não pede outro desenho',
    build: () => ScoreMarkCubit(
      clock: ManualClock(DateTime(2026)),
      mark: _mark,
      files: const _NoFiles(),
      renderer: _FalhaRenderer(),
      afterFrame: (action) {},
    ),
    act: (cubit) async {
      await cubit.renderizar(800, _azul);
      await cubit.renderizar(800, const Color(0xFFB00020));
    },
    expect: () => [isA<ScoreMarkState>()],
    verify: (cubit) => expect((cubit.renderer as _FalhaRenderer).pedidos, 1),
  );
}
