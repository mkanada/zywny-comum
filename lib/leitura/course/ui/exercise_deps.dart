// I09 — dependências da tela do exercício: o que ela recebe de quem a abre e não
// depende do curso (o som, o teclado, o relógio, as sementes, o tempo). Quem abre
// o curso recebe `CourseScreenDeps` (course_flow.dart), que estende esta base e
// acrescenta o que é do curso.

import 'package:flutter/widgets.dart' show Widget;
import 'package:zywny_audio/sound_engine.dart';
import 'package:zywny_clock/zywny_clock.dart';

import 'package:zywny_midi/midi_device_manager.dart';
import 'package:zywny_midi/midi_input_service.dart';

import 'package:zywny_comum/render/score_renderer.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';

import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_time_sink.dart';
import 'package:zywny_comum/leitura/course/seed_source.dart';

import 'package:zywny_comum/leitura/course/exercise/score_round_runner.dart';

import 'exercise_screen.dart';
import 'exercise_source.dart';

/// Tudo que a tela do exercício recebe de quem a abre, sem o que é do curso (ver
/// `CourseScreenDeps`, que estende esta classe).
class ExerciseDeps {
  const ExerciseDeps({
    required this.settings,
    required this.deviceManager,
    required this.midiInput,
    required this.ensureEngine,
    required this.clock,
    required this.seeds,
    this.rendererFactory = createScoreRenderer,
    required this.timeSink,
    this.onRoundReady,
    this.usoNoCurso = true,
  });

  /// Mostra o botão "Use este exercício" na barra do exercício. É do professor e do
  /// aprendizado; o app do aluno o tira (issue 36: o aluno não monta curso).
  final bool usoNoCurso;

  /// Quem quer o executor de cada rodada de partitura que começa (o roteiro de
  /// capturas, CT07, põe o aluno virtual para tocá-la). Chamado uma vez por rodada,
  /// logo depois de ela começar; `null` no app.
  final void Function(ScoreRoundRunner runner)? onRoundReady;

  /// O relógio do app (CT05b): a prática da rodada e o agendador da escuta o
  /// recebem daqui (o de cada tela, pelo construtor).
  final AppClock clock;

  /// As sementes das rodadas (CT09): cada tela de exercício, a prévia e o aluno
  /// virtual pedem a sua daqui. O app sorteia; o roteiro dá um gerador fixo.
  final SeedSource seeds;

  /// Configurações gerais (cores, tolerância, nomes das notas, saída de som).
  final SettingsCubit settings;

  /// O mesmo gerenciador da biblioteca (teclado conectado continua conectado).
  final MidiDeviceManager deviceManager;

  /// Entrada MIDI compartilhada do fluxo.
  final MidiInputService midiInput;

  /// O motor de som resolvido para a saída escolhida (`null` sem áudio).
  /// Memoizado por quem abre o fluxo — um motor só para todas as telas.
  final Future<SoundEngine?> Function() ensureEngine;

  final ScoreRenderer Function() rendererFactory;

  /// Para onde vai o tempo de cada entrada num exercício de treino e o fim de
  /// cada rodada (ver [ExerciseTimeSink]). `NoExerciseTimeSink` não conta nada.
  final ExerciseTimeSink timeSink;

  /// A tela do exercício desta fonte. Quem abre um curso (`CourseScreenDeps`) a
  /// sobrescreve e recebe a `CourseExerciseScreen`; aqui sai só a partitura.
  Widget exerciseScreen({
    required ExerciseSource source,
    ExerciseRoundHook? onRound,
  }) => ExerciseScreen.source(source: source, deps: this, onRound: onRound);
}
