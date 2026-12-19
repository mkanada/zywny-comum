/// Uma entrada num exercício de treino, como fica no aparelho. O aparelho é a
/// fonte: o envio à conta é uma cópia, que pode atrasar sem perder nada (ver
/// [ExerciseTimeCubit] e [ExerciseTimeRecorder]).
class TrainingSession {
  TrainingSession({
    required this.id,
    required this.uid,
    required this.treino,
    required this.exercicio,
    required this.plataforma,
    required this.inicio,
    this.fim,
    this.naTela = 0,
    this.tocando = 0,
    this.revisao = 0,
    this.pendente = true,
  });

  /// O id da entrada; também o id do documento na conta, então reenviar a
  /// mesma entrada não duplica nada.
  final String id;

  /// Quem treinou. `null` quando ninguém estava conectado: a entrada passa a
  /// ser do primeiro uid que enviar (ver `ExerciseTimeRecorder.sync`).
  String? uid;

  final String treino;
  final String exercicio;

  /// `android`, `web`, `linux`…
  final String plataforma;

  /// A hora do relógio do aparelho quando a entrada abriu.
  final DateTime inicio;

  /// A hora da saída do exercício; `null` enquanto a entrada está aberta.
  DateTime? fim;

  /// Segundos na tela (sem o tempo em segundo plano) e tocando.
  int naTela;
  int tocando;

  /// Sobe a cada mudança nos totais. O envio só dá a entrada por enviada se a
  /// revisão for a mesma que ele levou.
  int revisao;

  /// `true` até o servidor confirmar a revisão atual.
  bool pendente;

  Map<String, Object?> toJson() => {
    'id': id,
    if (uid != null) 'uid': uid,
    'treino': treino,
    'exercicio': exercicio,
    'plataforma': plataforma,
    'inicio': inicio.toIso8601String(),
    if (fim != null) 'fim': fim!.toIso8601String(),
    'naTela': naTela,
    'tocando': tocando,
    'revisao': revisao,
    'pendente': pendente,
  };

  /// Lê uma entrada guardada; lança [FormatException] se faltar o essencial
  /// (o registro ilegível é deixado de fora, não derruba os outros).
  factory TrainingSession.fromJson(Map<String, dynamic> json) {
    final inicio = DateTime.tryParse('${json['inicio']}');
    final id = json['id'];
    final treino = json['treino'];
    final exercicio = json['exercicio'];
    if (id is! String ||
        treino is! String ||
        exercicio is! String ||
        inicio == null) {
      throw const FormatException('entrada de treino sem o essencial');
    }
    final uid = json['uid'];
    final fim = json['fim'];
    return TrainingSession(
      id: id,
      uid: uid is String ? uid : null,
      treino: treino,
      exercicio: exercicio,
      plataforma: json['plataforma'] is String
          ? json['plataforma'] as String
          : '',
      inicio: inicio,
      fim: fim is String ? DateTime.tryParse(fim) : null,
      naTela: _inteiro(json['naTela']),
      tocando: _inteiro(json['tocando']),
      revisao: _inteiro(json['revisao']),
      pendente: json['pendente'] != false,
    );
  }

  static int _inteiro(Object? valor) => valor is num ? valor.round() : 0;
}
