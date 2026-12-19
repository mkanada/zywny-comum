import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_time/training_session.dart';

void main() {
  test('a entrada sai do JSON como entrou', () {
    final sessao = TrainingSession(
      id: 'a1',
      uid: 'aluno-1',
      treino: 'acordes',
      exercicio: '4',
      plataforma: 'android',
      inicio: DateTime(2026, 10, 26, 9, 30),
      fim: DateTime(2026, 10, 26, 9, 45),
      naTela: 880,
      tocando: 300,
      revisao: 3,
      pendente: false,
    );

    final lida = TrainingSession.fromJson(sessao.toJson());

    expect(lida.id, 'a1');
    expect(lida.uid, 'aluno-1');
    expect(lida.treino, 'acordes');
    expect(lida.exercicio, '4');
    expect(lida.plataforma, 'android');
    expect(lida.inicio, sessao.inicio);
    expect(lida.fim, sessao.fim);
    expect(lida.naTela, 880);
    expect(lida.tocando, 300);
    expect(lida.revisao, 3);
    expect(lida.pendente, isFalse);
  });

  test('sem uid nem fim, a entrada aberta e sem dono sai assim', () {
    final lida = TrainingSession.fromJson(
      TrainingSession(
        id: 'a2',
        uid: null,
        treino: 'leitura',
        exercicio: '1a',
        plataforma: 'linux',
        inicio: DateTime(2026, 10, 26),
      ).toJson(),
    );

    expect(lida.uid, isNull);
    expect(lida.fim, isNull);
    expect(lida.pendente, isTrue);
  });

  test('falta o essencial: lança FormatException', () {
    expect(
      () => TrainingSession.fromJson({'id': 'a3', 'treino': 'leitura'}),
      throwsFormatException,
    );
  });
}
