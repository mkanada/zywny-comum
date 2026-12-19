import 'dart:io';
import 'dart:math';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_midi_command_platform_interface/flutter_midi_command_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_round.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_time_sink.dart';
import 'package:zywny_comum/leitura/course/exercise/exercise_time/exercise_visit.dart';
import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';
import 'package:zywny_comum/leitura/course/ui/course_flow.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/exercise_listen_cubit.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/exercise_round_cubit.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/exercise_round_state.dart';
import 'package:zywny_comum/leitura/course/ui/exercise/study_options_cubit.dart';
import 'package:zywny_comum/leitura/course/ui/exercise_source.dart';
import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_comum/settings/settings_cubit.dart';
import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_midi/midi_device_manager.dart';
import 'package:zywny_midi/midi_input_service.dart';
import 'package:zywny_clock/zywny_clock.dart';

import '../../../music_reading/music_support.dart';
import '../../../support/practice_fakes.dart';
import '../../../support/relogio_de_teste.dart';
import '../../../support/render_helper.dart';
import '../../../support/sementes_de_teste.dart';

/// Sem aparelho MIDI: o gerenciador de teclados nasce sem nenhum dispositivo.
class _SemAparelhos extends MidiCommandPlatform
    with MockPlatformInterfaceMixin {
  @override
  Future<List<MidiDevice>?> get devices async => const <MidiDevice>[];

  @override
  Stream<MidiPacket>? get onMidiDataReceived => null;

  @override
  Stream<MidiSetupChange>? get onMidiSetupChanged => null;
}

/// Uma fonte que não sabe montar rodada: a tela tem de virar erro, sem lançar.
class _FonteSemRodada extends ExerciseSource {
  @override
  String get title => 'Teste';

  @override
  String get id => 'teste';

  @override
  String get goal => 'teste';

  @override
  bool get needsMidi => false;

  @override
  bool get isRealtime => false;

  @override
  Future<ExerciseRound> nextRound(Random rng, {int roundIndex = 0}) async =>
      throw UnimplementedError('sem rodada nesta fonte');

  @override
  PassVerdict verdict(List<RoundResult> history) =>
      throw UnimplementedError('sem veredito nesta fonte');

  @override
  Future<void> recordRound(RoundResult result) async {}
}

/// Uma fonte com treino e passo: a rodada que ela entrega conta no treino.
class _FonteDeTreino extends _FonteSemRodada {
  @override
  String get id => 'passo-teste';

  @override
  String? get trainingId => 'treino-teste';

  @override
  PassVerdict verdict(List<RoundResult> history) => const PassVerdict(
    roundPassed: true,
    streak: 1,
    exercisePassed: false,
    reason: 'teste',
  );
}

/// Uma fonte que anda para o passo seguinte ao gravar a rodada (a escada): o relatório
/// que fecha o passo tem de sair com o passo de antes (TC07).
class _FonteQueAnda extends _FonteDeTreino {
  String _passo = 'passo-teste';

  @override
  String get id => _passo;

  @override
  Future<void> recordRound(RoundResult result) async {
    _passo = 'passo-seguinte';
  }
}

/// Uma fonte que entrega uma partitura (a escala de sol do curso de tons): a rodada monta o
/// executor com o Verovio, como a tela de verdade. Sem teclado, a rodada fica parada à
/// espera do play.
class _FontePartitura extends _FonteDeTreino {
  static const _arquivo =
      'test/leitura/fixtures/cursos/tons/media/escala-sol.musicxml';

  @override
  bool get needsMidi => true;

  @override
  Future<ExerciseRound> nextRound(Random rng, {int roundIndex = 0}) async =>
      ScoreRound(
        bytes: File(_arquivo).readAsBytesSync(),
        fileName: 'escala-sol.musicxml',
        mode: PlayMode.wait,
        hand: Hand.direita,
      );
}

/// O sink que anota o que a tela lhe entrega: as entradas abertas e as rodadas.
class _SinkEspiao implements ExerciseTimeSink {
  final List<String?> visitasAbertas = [];
  final List<ExerciseRoundReport> rodadas = [];

  /// A ordem em que chegaram o detalhe (`detalhe`) e o relatório (`relatorio`) (TC13).
  final List<String> eventos = [];

  /// Quantas rodadas começaram (a tela avisa o sink ao montar cada uma).
  int inicios = 0;

  /// Os detalhes das rodadas que a tela entregou (TC13).
  final List<ExerciseRoundDetail> detalhes = [];

  /// Se o sink pede o detalhe das rodadas (TC13); o teste liga quando precisa.
  bool grava = false;

  @override
  ExerciseVisit? begin({
    required String? treino,
    required String exercicio,
    required Stream<PlayedNote> notes,
  }) {
    visitasAbertas.add(treino);
    return null;
  }

  @override
  void roundStarted() => inicios++;

  @override
  void roundFinished(ExerciseRoundReport relatorio) {
    rodadas.add(relatorio);
    eventos.add('relatorio');
  }

  @override
  bool get gravaRodadas => grava;

  @override
  void roundRecorded(ExerciseRoundDetail detalhe) {
    detalhes.add(detalhe);
    eventos.add('detalhe');
  }

  @override
  String? get metaDaBarra => null;
}

const _resultado = RoundResult(
  hits: 9,
  total: 10,
  errors: 1,
  measureErrors: {3: 1},
);

const _parcial = RoundResult(hits: 5, total: 10, partial: true);

ExerciseRoundCubit _criar(
  ExerciseSource source, {
  ExerciseTimeSink? sink,
  FakeMidiInput? midi,
}) {
  final deps = CourseScreenDeps(
    timeSink: sink ?? const NoExerciseTimeSink(),
    seeds: SementesDeTeste(7),
    clock: SystemClock(),
    settings: SettingsCubit(),
    deviceManager: MidiDeviceManager(),
    midiInput: midi ?? FakeMidiInput(),
    ensureEngine: () async => FakeSoundEngine(),
    rendererFactory: () => LibverovioRenderer(),
  );
  return ExerciseRoundCubit(
    (source: source, deps: deps, rng: Random(1), onRound: null),
    listen: ExerciseListenCubit(clock: relogioDeTeste()),
    options: StudyOptionsCubit(),
    celebrar: () async {},
  );
}

void main() {
  setUp(() {
    MidiCommandPlatform.instance = _SemAparelhos();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('ExerciseRoundCubit', () {
    blocTest<ExerciseRoundCubit, ExerciseRoundState>(
      'iniciar marca a rodada como começada quando o exercício não exige teclado',
      build: () => _criar(_FonteSemRodada()),
      act: (cubit) => cubit.iniciar(),
      expect: () => [
        isA<ExerciseRoundState>().having(
          (estado) => estado.startedRound,
          'startedRound',
          isTrue,
        ),
      ],
    );

    blocTest<ExerciseRoundCubit, ExerciseRoundState>(
      'uma fonte sem rodada leva a tela ao erro, sem parar de carregar',
      build: () => _criar(_FonteSemRodada()),
      act: (cubit) => cubit.novaRodada(800),
      // O primeiro `emit` passa mesmo igual ao inicial (o `bloc` só filtra a partir
      // do segundo): primeiro a carga, depois o erro.
      expect: () => [
        isA<ExerciseRoundState>().having(
          (estado) => estado.loading,
          'loading',
          isTrue,
        ),
        isA<ExerciseRoundState>()
            .having(
              (estado) => estado.error,
              'error',
              contains('sem rodada nesta fonte'),
            )
            .having((estado) => estado.loading, 'loading', isFalse),
      ],
    );

    test(
      'com o erro na tela, a caixa que muda não pede outra rodada',
      () async {
        final cubit = _criar(_FonteSemRodada());
        addTearDown(cubit.close);
        cubit.iniciar();
        cubit.onPaper(800, 400);
        await pumpEventQueue();
        expect(cubit.state.error, isNotNull);

        // A mensagem de erro muda o tamanho da caixa (issue 43).
        cubit.onPaper(900, 400);

        expect(cubit.state.loading, isFalse);
        expect(cubit.state.error, isNotNull);
        expect(cubit.loadWidthPx, 800);
      },
    );

    test('depois do close, uma rodada pedida desiste sem lançar', () async {
      final cubit = _criar(_FonteSemRodada());
      await cubit.close();

      await expectLater(cubit.novaRodada(800), completes);
      expect(cubit.state.error, isNull, reason: 'o close não emite');
    });

    group('o tempo de treino', () {
      late _SinkEspiao espiao;
      setUp(() => espiao = _SinkEspiao());

      blocTest<ExerciseRoundCubit, ExerciseRoundState>(
        'iniciar abre a entrada no treino da fonte',
        build: () => _criar(_FonteDeTreino(), sink: espiao),
        act: (cubit) => cubit.iniciar(),
        verify: (_) => expect(espiao.visitasAbertas, ['treino-teste']),
      );

      blocTest<ExerciseRoundCubit, ExerciseRoundState>(
        'o fim de uma rodada chega ao sink com o treino, o exercício e o resultado',
        build: () => _criar(_FonteDeTreino(), sink: espiao),
        act: (cubit) => cubit.finishRound(_resultado),
        verify: (_) {
          final relatorio = espiao.rodadas.single;
          expect(relatorio.treino, 'treino-teste');
          expect(relatorio.exercicio, 'passo-teste');
          expect(relatorio.resultado, same(_resultado));
        },
      );

      blocTest<ExerciseRoundCubit, ExerciseRoundState>(
        'o relatório sai antes de a fonte gravar a rodada: leva o passo da rodada',
        build: () => _criar(_FonteQueAnda(), sink: espiao),
        act: (cubit) => cubit.finishRound(_resultado),
        verify: (_) => expect(espiao.rodadas.single.exercicio, 'passo-teste'),
      );

      blocTest<ExerciseRoundCubit, ExerciseRoundState>(
        'a rodada parcial (um passo da cadeia) não chega ao sink',
        build: () => _criar(_FonteDeTreino(), sink: espiao),
        act: (cubit) => cubit.finishRound(_parcial),
        verify: (_) => expect(espiao.rodadas, isEmpty),
      );
    });

    group('TC13: o detalhe da rodada', () {
      late _SinkEspiao espiao;
      setUp(() => espiao = _SinkEspiao());

      test('a rodada que acaba entrega o detalhe antes do relatório', () async {
        final cubit = _criar(_FonteDeTreino(), sink: espiao);
        await cubit.finishRound(_resultado);
        await cubit.close();

        expect(espiao.eventos, ['detalhe', 'relatorio']);
        final detalhe = espiao.detalhes.single;
        expect(detalhe.interrompida, isFalse);
        expect(detalhe.parcial, isFalse);
        expect(detalhe.resultado, same(_resultado));
        expect(detalhe.treino, 'treino-teste');
        expect(detalhe.exercicio, 'passo-teste');
        expect(
          detalhe.partitura,
          isNull,
          reason: 'sem executor carregado, não há partitura',
        );
      });

      test('a rodada parcial entrega o detalhe, mas não o relatório', () async {
        final cubit = _criar(_FonteDeTreino(), sink: espiao);
        await cubit.finishRound(_parcial);
        await cubit.close();

        expect(espiao.eventos, ['detalhe']);
        expect(espiao.detalhes.single.parcial, isTrue);
      });

      test(
        'fechar depois de a rodada acabar não entrega o detalhe de novo',
        () async {
          final cubit = _criar(_FonteDeTreino(), sink: espiao);
          await cubit.finishRound(_resultado);
          await cubit.close();

          expect(espiao.detalhes, hasLength(1));
        },
      );

      test(
        'com o sink que grava, a partitura sai com ids estáveis',
        skip: musicVerovioSkip,
        () async {
          espiao.grava = true;
          final cubit = _criar(_FontePartitura(), sink: espiao);
          await cubit.novaRodada(800);
          final estaveis = cubit.runner!.round.stableIds;
          await cubit.close();

          expect(estaveis, isTrue);
        },
      );

      test(
        'sem o sink que grava, a partitura fica como a fonte mandou',
        skip: musicVerovioSkip,
        () async {
          final cubit = _criar(_FontePartitura(), sink: espiao);
          await cubit.novaRodada(800);
          final estaveis = cubit.runner!.round.stableIds;
          await cubit.close();

          expect(estaveis, isFalse);
        },
      );

      test(
        'fechar no meio de uma rodada com veredito entrega o que foi tocado, sem resultado',
        skip: musicVerovioSkip,
        () async {
          final midi = FakeMidiInput();
          final cubit = _criar(_FontePartitura(), sink: espiao, midi: midi);
          await cubit.novaRodada(800);
          cubit.tocarMontada();
          // Uma tecla que a partitura não pede: já é um veredito de errada.
          midi.press(1);
          await pumpEventQueue();
          expect(cubit.runner!.practice.hasVerdicts, isTrue);

          await cubit.close();

          final detalhe = espiao.detalhes.single;
          expect(detalhe.interrompida, isTrue);
          expect(detalhe.resultado, isNull);
          expect(detalhe.vereditos, isNotEmpty);
          expect(detalhe.partitura!.fileName, 'escala-sol.musicxml');
          expect(espiao.rodadas, isEmpty);
        },
      );
    });
  });
}
