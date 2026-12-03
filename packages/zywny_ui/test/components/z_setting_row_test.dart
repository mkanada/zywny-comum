import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../support/pump_z.dart';

void main() {
  _parte1();
  _parte2();
  _parte3();
  _parte4();
}

void _parte1() {
  testWidgets('tocar na linha do toggle chama onToggle(!value)', (
    tester,
  ) async {
    bool? recebido;
    await pumpZ(
      tester,
      ZSettingRow.toggle(
        title: 'Metrônomo',
        value: false,
        onToggle: (ligado) => recebido = ligado,
      ),
    );
    await tester.tap(find.text('Metrônomo'));
    await tester.pump();
    expect(recebido, isTrue);
  });

  testWidgets('tocar no Switch também chama onToggle', (tester) async {
    bool? recebido;
    await pumpZ(
      tester,
      ZSettingRow.toggle(
        title: 'Metrônomo',
        value: true,
        onToggle: (ligado) => recebido = ligado,
      ),
    );
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(recebido, isFalse);
  });
}

void _parte2() {
  testWidgets('o toggle não guarda estado: o Switch fica no value antigo', (
    tester,
  ) async {
    await pumpZ(
      tester,
      ZSettingRow.toggle(title: 'Metrônomo', value: false, onToggle: (_) {}),
    );
    await tester.tap(find.text('Metrônomo'));
    await tester.pump();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('arrastar o Slider chama onSlide com valor no intervalo', (
    tester,
  ) async {
    double? recebido;
    await pumpZ(
      tester,
      ZSettingRow.slider(
        title: 'Andamento',
        sliderValue: 1.5,
        min: 0.5,
        max: 4,
        valueLabel: '1,5 s',
        onSlide: (valor) => recebido = valor,
      ),
    );
    expect(find.text('1,5 s'), findsOneWidget);
    await tester.drag(find.byType(Slider), const Offset(80, 0));
    await tester.pump();
    expect(recebido, isNotNull);
    expect(recebido, greaterThanOrEqualTo(0.5));
    expect(recebido, lessThanOrEqualTo(4));
  });
}

void _parte3() {
  testWidgets('tocar numa opção da escolha chama onChoose com o índice', (
    tester,
  ) async {
    int? recebido;
    await pumpZ(
      tester,
      ZSettingRow.choice(
        title: 'Teclado',
        options: const ['Celular', 'Teclado', 'Os dois'],
        selected: 1,
        onChoose: (indice) => recebido = indice,
      ),
    );
    final botao = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(botao.selected, {1});
    await tester.tap(find.text('Os dois'));
    await tester.pump();
    expect(recebido, 2);
  });
}

void _parte4() {
  testWidgets('golden: as três variantes', (tester) async {
    await pumpZ(
      tester,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZSettingRow.toggle(title: 'Metrônomo', value: true, onToggle: (_) {}),
          ZSettingRow.toggle(
            title: 'Contar em voz alta',
            subtitle: 'A voz segue o andamento',
            value: false,
            onToggle: (_) {},
          ),
          ZSettingRow.slider(
            title: 'Espera entre as notas',
            sliderValue: 2.5,
            min: 0.5,
            max: 4,
            divisions: 7,
            valueLabel: '2,5 s',
            onSlide: (_) {},
          ),
          ZSettingRow.choice(
            title: 'O teclado do aparelho',
            options: const ['Celular', 'Teclado', 'Os dois'],
            selected: 1,
            onChoose: (_) {},
          ),
        ],
      ),
      size: const Size(400, 420),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/z_setting_row.png'),
    );
  });
}
