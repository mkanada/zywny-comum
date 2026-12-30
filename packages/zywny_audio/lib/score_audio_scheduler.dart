// ignore_for_file: prefer_initializing_formals
// K04: converte a posição musical (ms, o relógio de [PerformanceTrack]) em
// eventos MIDI agendados no relógio do dispositivo (`SoundEngine.nowSeconds`)
// — ver docs/plano/K04-agendador-e-play-com-som.md.
//
// ÂNCORA: toda troca de posição (play, pause, seek, speed) recalcula
// `(deviceT0, musicalT0, speed)` do zero — a posição nunca é integrada tick a
// tick, então não acumula deriva.
//
// JANELA: [pump] agenda tudo que começa entre o que já foi coberto e
// `agora + lookahead`. Cada evento tem `onMs`/`offMs` já resolvidos pelo
// `PerformanceTrack` (ligadura fundida, ornamento expandido), então o par
// note-on/note-off é sempre agendado junto, mesmo que `offMs` caia bem além
// da janela — o motor aceita futuro distante (K02), então não há por que
// guardar um mapa de note-offs pendentes à parte.
//
// LOOP A-B (T04): com [setLoop], quando o horizonte de [pump] alcança o fim do
// trecho o agendador fecha a volta (note-offs cortados em `endMs`, nada
// depois dele) e já **reancora** em `startMs` no instante de dispositivo em
// que `endMs` soa — a volta seguinte é agendada em seguida, sem lacuna. A
// âncora antiga fica em [_segments] até esse instante chegar, para que
// [positionMs] (que o `ScorePlayer` lê) só volte a `startMs` quando o áudio
// volta. O `ScorePlayer` percebe o recuo (> 20 ms) e faz `seek` sozinho.
// Mudança de `speed` no meio do loop vale na hora (reancora da posição
// corrente, como sempre).
//
// METRÔNOMO e CONTAGEM (T04): cliques no canal 9 nas [beats] (o host as
// deriva do timemap, ver metronome.dart). A contagem inicial desloca a âncora
// para 1 compasso antes de `fromMs`: a posição fica parada em `fromMs` (piso)
// enquanto os cliques soam.
import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:score_bridge/score_bridge.dart' show PedalDir;
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_clock/zywny_clock.dart';
import 'package:zywny_diag/diag_log.dart';

import 'performance_track.dart';
import 'metronome.dart';
import 'sound_engine.dart';

/// Quanto um note-off antecipa `offMs`: a mesma tecla religada logo em
/// seguida (a próxima nota do evento seguinte) não pode ser cortada pelo
/// note-off da anterior.
const _kNoteOffLeadSeconds = 0.001;

/// O controlador MIDI do pedal de sustain (CC64): 127 aperta, 0 solta.
const _kSustainController = 64;

/// O que o agendador deixa observar (BL27): se toca, a velocidade e o
/// metrônomo. A decisão de tocar lê estes campos de forma síncrona, e o som
/// sai na hora; o estado não espera nada. A posição e a contagem ficam de
/// fora: mudam com o relógio do motor, então são leituras
/// ([ScoreAudioScheduler.positionMs], [ScoreAudioScheduler.isCountingIn]). O
/// loop, o portão e os saltos são dados que o host põe na agenda, e as voltas
/// e os saltos avisam por callback ([ScoreAudioScheduler.onLoop],
/// [ScoreAudioScheduler.onJump]).
class SchedulerState extends Equatable {
  const SchedulerState({
    this.running = false,
    this.speed = 1.0,
    this.metronomeOn = false,
    this.metronomeMuted = false,
  });

  /// Está tocando (de `play` até `pause`, `stop` ou o fim).
  final bool running;

  /// Velocidade do relógio musical (1 é o andamento escrito).
  final double speed;

  /// Metrônomo ligado: clica em cada batida enquanto toca.
  final bool metronomeOn;

  /// Silencia o metrônomo sem mexer em [metronomeOn] (a escolha do aluno): o
  /// degrau "só notas" da escada de repetição não cobra tempo, então não clica.
  /// A contagem de entrada não é afetada.
  final bool metronomeMuted;

  SchedulerState copyWith({
    bool? running,
    double? speed,
    bool? metronomeOn,
    bool? metronomeMuted,
  }) => SchedulerState(
    running: running ?? this.running,
    speed: speed ?? this.speed,
    metronomeOn: metronomeOn ?? this.metronomeOn,
    metronomeMuted: metronomeMuted ?? this.metronomeMuted,
  );

  @override
  List<Object?> get props => [running, speed, metronomeOn, metronomeMuted];
}

/// Agendador puro (sem widgets) que liga [PerformanceTrack] a [SoundEngine]:
/// mantém a agenda do motor preenchida um pouco à frente do relógio do
/// dispositivo. Testável com um `FakeSoundEngine` que só registra
/// (`autoTick: false` evita o timer do [clock] — os testes chamam [pump]
/// direto).
///
/// É um Cubit síncrono (BL27): o estado observado é [SchedulerState] e
/// `close()` para a agenda e tira os registros do relatório de bug.
class ScoreAudioScheduler extends Cubit<SchedulerState> {
  ScoreAudioScheduler({
    required this.engine,
    required this.track,
    required this.clock,
    this.lookahead = const Duration(milliseconds: 250),
    this.tickInterval = const Duration(milliseconds: 25),
    // Não dá para virar `this._autoTick`: o parâmetro é público, o campo é
    // privado.
    bool autoTick = true,
  }) : _autoTick = autoTick,
       super(const SchedulerState()) {
    // O relatório de bug para o som (e o metrônomo, que sai daqui) e guarda
    // onde a música estava.
    _diagOffFreeze = DiagLog.addFreezeHook(() {
      if (!state.running) return;
      DiagLog.log(
        'audio',
        'pausado pelo relatório de bug em ${positionMs.toStringAsFixed(1)}ms',
      );
      pause();
    });
    _diagOffState = DiagLog.retrato('audio', _diagSnapshot);
  }

  late final VoidCallback _diagOffFreeze;
  late final VoidCallback _diagOffState;

  Map<String, Object?> _diagSnapshot() => {
    'tocando': state.running,
    'posicaoMs': double.parse(positionMs.toStringAsFixed(1)),
    'velocidade': state.speed,
    'metronomo': metronomeOn,
    'contagem': isCountingIn,
    'freioMs': _brakeMs,
    'loop': loop == null ? null : [loop!.startMs, loop!.endMs],
    'eventos': track.events.length,
    'relogioMotor': double.parse(engine.nowSeconds.toStringAsFixed(3)),
    'latenciaSaida': engine.outputLatencySeconds,
  };

  final SoundEngine engine;
  final PerformanceTrack track;

  /// O relógio do app (CT05b): arma o timer que chama [pump] sozinho. O tempo
  /// do som é o do motor ([engine]), não este.
  final AppClock clock;

  /// Até quanto tempo (do dispositivo) à frente do relógio a agenda fica
  /// preenchida.
  final Duration lookahead;

  /// Intervalo do timer (do [clock]) que chama [pump] sozinho.
  final Duration tickInterval;

  final bool _autoTick;

  AppTimer? _timer;

  double _deviceT0 = 0;
  double _musicalT0 = 0;

  /// Borda superior (exclusiva) da janela já coberta por [pump] — a próxima
  /// chamada só pede a [PerformanceTrack.startingIn] o que vem depois.
  double _scheduledUpToMs = 0;

  /// Freio do modo espera (T02): quando não-nulo, [positionMs] e o
  /// horizonte de [pump] não passam daqui — a posição "estaciona" no `onMs`
  /// do passo pendente em vez de correr livre, e nada é agendado além
  /// disso (nem os eventos da mão do app).
  double? _brakeMs;

  /// Batidas do compasso (T04) — ver `metronomeBeats`. Vazias: sem
  /// metrônomo nem contagem.
  List<Beat> beats = const [];

  /// Os cliques que o metrônomo toca quando não são todos os de [beats] (o
  /// `click:` do exercício, JZ07), em ordem de tempo; a contagem inicial segue
  /// inteira, por [beats]. `null`: toca os de [beats].
  List<Beat>? clickBeats;

  /// Metrônomo ligado (o campo [SchedulerState.metronomeOn]).
  bool get metronomeOn => state.metronomeOn;
  set metronomeOn(bool on) => _emitir(state.copyWith(metronomeOn: on));

  /// Silencia o metrônomo (o campo [SchedulerState.metronomeMuted]).
  bool get metronomeMuted => state.metronomeMuted;
  set metronomeMuted(bool muted) =>
      _emitir(state.copyWith(metronomeMuted: muted));

  /// A altura que o motor recebe para a nota de altura **escrita** `w` (fase
  /// Q, `PitchFrame`): com a música transposta é a soada, e o agendador não
  /// sabe nada de transposição. Chamada a cada nota agendada, então vale o
  /// que estiver certo naquele instante.
  int Function(int written) pitchOf = _samePitch;

  static int _samePitch(int pitch) => pitch;

  /// Avisado (do [pump], até uma janela de [lookahead] antes de o som
  /// voltar) cada vez que uma volta do loop fecha; o argumento é o número
  /// de voltas completas desde [setLoop].
  void Function(int laps)? onLoop;

  double? _loopStartMs;
  double? _loopEndMs;
  int _laps = 0;

  /// Saltos de caminho (J08): trechos `[startMs, endMs)` que o [pump] pula —
  /// ao alcançar `startMs`, reancora em `endMs` (como a volta do loop, sem
  /// lacuna) e avisa por [onJump]. Nada dentro deles é agendado (nem notas,
  /// nem cliques). Mutuamente exclusivos com o loop.
  List<({double startMs, double endMs})> _jumps = const [];
  int _jumpsTaken = 0;

  /// Avisado (do [pump]) a cada salto de caminho, com o destino em ms
  /// musicais — o host leva o `ScorePlayer` para lá, como em [onLoopRestart]
  /// (só que para a frente).
  void Function(double toMs)? onJump;

  /// Saltos dados desde [setJumps].
  int get jumpCount => _jumpsTaken;

  /// Âncoras antigas ainda audíveis: até `until` (segundos do dispositivo)
  /// [positionMs] usa esta âncora em vez da atual.
  final List<_Segment> _segments = [];

  /// Piso da posição durante a contagem inicial.
  double? _floorMs;
  List<Beat> _countIn = const [];

  /// Filtro de pauta do modo espera (T02): quando não-nulo, só eventos
  /// dessas pautas entram em [pump] — é assim que "o app toca a outra mão"
  /// (a pauta do aluno nunca é agendada, ele toca fisicamente).
  Set<int>? _staves;

  /// Só a contagem inicial soa: nem nota, nem pedal, nem metrônomo (o aluno que
  /// toca no tempo dele, `rubato`, JZ13b). Desligado, nada muda.
  bool countInOnly = false;

  /// Teto de passagem única (J04): com [setStopAt], nada com `onMs >=` o teto
  /// é agendado (nem notas do app, nem cliques) e os `offMs` são cortados
  /// nele — mas a posição continua correndo (ao contrário do freio), para o
  /// último toque ainda poder casar dentro da folga. Mutuamente exclusivo
  /// com o loop.
  double? _stopAtMs;

  /// Teto de agendamento da passagem única, ou `null` sem teto.
  double? get stopAt => _stopAtMs;

  /// Portão da volta na hora (LP24.2b): com [setGate], nada com `onMs >=` o
  /// portão é agendado (nem notas do app, nem cliques), mas a posição segue
  /// correndo — ao contrário do freio, a avaliação do aluno continua no tempo
  /// musical. Ao contrário do teto de [setStopAt], nenhum `offMs` é cortado: o
  /// que já está agendado soa até o fim. O host sobe o portão quando o trecho
  /// anterior está limpo; para baixá-lo abaixo do que já foi agendado, chame
  /// [seek] logo depois (ele apaga a agenda pendente).
  double? _gateMs;

  /// Portão atual, ou `null` sem portão.
  double? get gate => _gateMs;

  void setGate(double? ms) {
    _gateMs = ms;
  }

  double get speed => state.speed;
  bool get isRunning => state.running;

  /// Posição musical atual, em ms — parada (o valor da última âncora)
  /// enquanto não [isRunning], e capada em [_brakeMs] quando o freio do
  /// modo espera está armado.
  double get positionMs {
    if (!state.running) return _musicalT0;
    var raw = _rawPositionAt(engine.nowSeconds);
    final brake = _brakeMs;
    if (brake != null && raw > brake) raw = brake;
    final loopEnd = _loopEndMs;
    if (loopEnd != null && _segments.isEmpty && raw > loopEnd) raw = loopEnd;
    final floor = _floorMs;
    if (floor != null && raw < floor) raw = floor;
    return raw;
  }

  /// A contagem inicial ainda não acabou: rodando, com cliques de contagem e
  /// o relógio musical antes do primeiro tempo. Diferente de [countInTick],
  /// vale também na espera até o 1º clique soar (U09).
  bool get isCountingIn {
    final floor = _floorMs;
    if (!state.running || floor == null || _countIn.isEmpty) return false;
    return _musicalAt(engine.nowSeconds) < floor;
  }

  /// A contagem inicial em curso (o número que a tela mostra por cima da
  /// partitura), ou `null` fora dela — parado, antes do 1º clique soar ou
  /// com a música já andando.
  CountInTick? get countInTick {
    final floor = _floorMs;
    if (!state.running || floor == null || _countIn.isEmpty) return null;
    return countInTickAt(_countIn, floor, _musicalAt(engine.nowSeconds));
  }

  /// Posição musical que o relógio do dispositivo marcava (ou marcará) em
  /// [deviceSeconds], pela âncora corrente — para converter o carimbo de uma
  /// tecla em tempo musical (T03).
  double musicalAtDevice(double deviceSeconds) => _musicalAt(deviceSeconds);

  /// Trecho em repetição (T04), ou `null`.
  ({double startMs, double endMs})? get loop {
    final s = _loopStartMs;
    final e = _loopEndMs;
    return s == null || e == null ? null : (startMs: s, endMs: e);
  }

  /// Voltas do loop completadas desde [setLoop].
  int get loopLaps => _laps;

  /// Repete `[startMs, endMs)` (T04). Não move a posição: o host faz
  /// `seek(startMs)` se quiser começar pelo trecho. [clearLoop] desliga.
  void setLoop(double startMs, double endMs) {
    assert(endMs > startMs);
    _loopStartMs = startMs;
    _loopEndMs = endMs;
    _laps = 0;
  }

  void clearLoop() {
    _loopStartMs = null;
    _loopEndMs = null;
    _laps = 0;
  }

  /// Saltos de caminho para o [pump] pular, em ordem de tempo, sem
  /// sobreposição e com `startMs < endMs` — os intervalos que a trilha pula
  /// (casas não finais, voltas descartadas). Não move a posição: o salto
  /// acontece quando o horizonte alcança `startMs`. [clearJumps] desliga.
  void setJumps(List<({double startMs, double endMs})> jumps) {
    assert(_loopStartMs == null, 'saltos e loop A-B são mutuamente exclusivos');
    var prevEnd = double.negativeInfinity;
    for (final jump in jumps) {
      assert(jump.startMs < jump.endMs, 'salto precisa de startMs < endMs');
      assert(jump.startMs >= prevEnd, 'saltos em ordem e sem sobreposição');
      prevEnd = jump.endMs;
    }
    _jumps = List.of(jumps);
    _jumpsTaken = 0;
  }

  void clearJumps() {
    _jumps = const [];
    _jumpsTaken = 0;
  }

  double _rawPositionAt(double deviceSeconds) {
    _segments.removeWhere((s) => s.until <= deviceSeconds);
    if (_segments.isNotEmpty) {
      final s = _segments.first;
      return s.musicalT0 + (deviceSeconds - s.deviceT0) * 1000 * state.speed;
    }
    return _musicalAt(deviceSeconds);
  }

  /// Arma (ou solta, com `null`) o freio do modo espera no `onMs` do passo
  /// pendente. Reancora a posição atual primeiro — ela pode estar havia um
  /// tempo estacionada no freio anterior enquanto o relógio do dispositivo
  /// seguia correndo por baixo — para que o novo trecho comece a fluir
  /// exatamente daqui. **Não** usa [_reanchor] puro: isso zeraria
  /// [_scheduledUpToMs] de volta para a posição atual, reagendando (em
  /// duplicata) eventos que o `pump` de olhar-à-frente já tinha mandado ao
  /// motor antes do freio prender — o aluno pode soltar o passo antes do
  /// próximo tick do `pump`, então esse adiantamento é real, não hipotético.
  void setBrake(double? onMs) {
    final held = positionMs;
    _musicalT0 = held;
    _deviceT0 = engine.nowSeconds;
    if (_scheduledUpToMs < held) _scheduledUpToMs = held;
    _brakeMs = onMs;
  }

  /// Restringe (ou libera, com `null`) [pump] às pautas em [staves] — a
  /// mão que o app toca no modo espera.
  void setStaves(Set<int>? staves) {
    _staves = staves;
  }

  /// Teto de agendamento da passagem única (J04): nada com `onMs >= [ms]` é
  /// agendado. [clearStopAt] desliga.
  void setStopAt(double ms) {
    _stopAtMs = ms;
  }

  void clearStopAt() {
    _stopAtMs = null;
  }

  double _musicalAt(double deviceSeconds) =>
      _musicalT0 + (deviceSeconds - _deviceT0) * 1000 * state.speed;

  double _deviceAt(double musicalMs) =>
      _deviceT0 + (musicalMs - _musicalT0) / (1000 * state.speed);

  /// Põe [novo] no estado. Depois do [close] não emite: um aviso tardio não
  /// pode lançar (o `emit` de um Cubit fechado lança).
  void _emitir(SchedulerState novo) {
    if (!isClosed) emit(novo);
  }

  /// O pedal de sustain que o motor já recebeu, por canal (`true` = apertado).
  /// O `allNotesOff` do motor solta o pedal nos 16 canais, e toda parada, `seek`
  /// e troca de velocidade passa por [_reanchor]: o registro recomeça vazio.
  final Map<int, bool> _pedalSent = {};

  void _reanchor(double musicalMs, {double? speed}) {
    _pedalSent.clear();
    _musicalT0 = musicalMs;
    _deviceT0 = engine.nowSeconds;
    if (speed != null) _emitir(state.copyWith(speed: speed));
    _scheduledUpToMs = musicalMs;
    _segments.clear();
    _floorMs = null;
    _countIn = const [];
  }

  /// Leva a âncora de [musicalMs] de "agora" para o primeiro instante que
  /// ainda dá para agendar. `nowSeconds` é o que se ouve agora, e o motor só
  /// aceita eventos a partir de `earliestScheduleSeconds` (a latência de
  /// saída à frente): ancorada em "agora", a primeira nota era empurrada
  /// para lá enquanto as seguintes saíam na hora — soava atrasada e curta.
  /// A posição fica parada em [musicalMs] até o som chegar.
  void _anchorAtEarliest(double musicalMs) {
    final earliest = engine.earliestScheduleSeconds;
    if (earliest <= _deviceT0) return;
    _deviceT0 = earliest;
    _floorMs = musicalMs;
  }

  void _armTimer() {
    if (_autoTick) _timer ??= clock.periodic(tickInterval, (_) => pump());
  }

  /// Começa (ou retoma) a tocar a partir de [fromMs]. Manda o Program
  /// Change de cada canal (uma vez, aqui) e liga a agenda.
  ///
  /// [countIn]: antes de [fromMs], os cliques de `countInBeats` (a contagem inicial,
  /// T04) — a posição fica parada em [fromMs] enquanto eles soam.
  void play(double fromMs, {double? speed, bool countIn = false}) {
    DiagLog.log(
      'audio',
      'play de ${fromMs.toStringAsFixed(1)}ms speed=${speed ?? state.speed} '
          'contagem=$countIn metronomo=$metronomeOn',
    );
    engine.allNotesOff();
    _reanchor(fromMs, speed: speed);
    _anchorAtEarliest(fromMs);
    if (countIn) {
      final clicks = countInBeats(beats, fromMs);
      if (clicks.isNotEmpty) {
        _countIn = clicks;
        _floorMs = fromMs;
        _musicalT0 = clicks.first.ms;
        _scheduledUpToMs = clicks.first.ms;
      }
    }
    _emitir(state.copyWith(running: true));
    _sendProgramChanges();
    _armTimer();
    pump();
  }

  /// Pausa na posição atual: silencia tudo e desarma a agenda.
  void pause() {
    if (!state.running) return;
    final ms = positionMs;
    DiagLog.log('audio', 'pause em ${ms.toStringAsFixed(1)}ms');
    _timer?.cancel();
    _timer = null;
    engine.allNotesOff();
    _emitir(state.copyWith(running: false));
    _reanchor(ms);
  }

  /// Vai para [toMs] sem religar notas que já estivessem soando ali
  /// (comportamento comum de sequenciador). Silencia o que estava soando;
  /// se estava tocando, a agenda recomeça da nova posição.
  void seek(double toMs) {
    DiagLog.log('audio', 'seek para ${toMs.toStringAsFixed(1)}ms');
    engine.allNotesOff();
    final wasRunning = state.running;
    _reanchor(toMs);
    if (wasRunning) {
      _anchorAtEarliest(toMs);
      _armTimer();
      pump();
    }
  }

  /// Troca a velocidade sem perder a posição corrente nem prender notas.
  void setSpeed(double newSpeed) {
    if (newSpeed == state.speed) return;
    DiagLog.log('audio', 'velocidade ${state.speed} -> $newSpeed');
    final ms = positionMs;
    final wasRunning = state.running;
    if (wasRunning) engine.allNotesOff();
    _reanchor(ms, speed: newSpeed);
    if (wasRunning) {
      _armTimer();
      pump();
    }
  }

  /// Para e volta ao início.
  void stop() {
    DiagLog.log('audio', 'stop');
    _timer?.cancel();
    _timer = null;
    engine.allNotesOff();
    _emitir(state.copyWith(running: false));
    _reanchor(0);
  }

  /// Para a agenda, tira os registros do relatório e fecha o Cubit. O `close`
  /// do Cubit é assíncrono, mas tudo o que importa acontece antes dele.
  @override
  Future<void> close() {
    DiagLog.log('audio', 'agendador descartado');
    _diagOffFreeze();
    _diagOffState();
    _timer?.cancel();
    _timer = null;
    engine.allNotesOff();
    if (state.running) _emitir(state.copyWith(running: false));
    return super.close();
  }

  void _sendProgramChanges() {
    final programs = <int, int>{};
    for (final e in track.events) {
      programs.putIfAbsent(e.channel, () => e.program);
    }
    if (programs.isEmpty) return;
    final at = engine.earliestScheduleSeconds;
    engine.schedule([
      for (final entry in programs.entries)
        ScheduledMidi(at, 0xC0 | entry.key, entry.value, 0),
    ]);
  }

  /// Preenche a agenda até `lookahead` à frente do relógio do motor. O
  /// timer interno chama isto sozinho; os testes chamam direto para
  /// simular ticks sem depender de tempo real.
  void pump() {
    if (!state.running) return;

    // `nowSeconds` é o que se ouve agora, `outputLatencySeconds` atrás do relógio em
    // que o motor recebe os eventos: sem somá-la, a folga de [lookahead] encolhia
    // pela latência (na Web, num celular, 0,25 s − 0,18 s = 66 ms: uma parada de
    // um quadro atrasava a nota).
    final horizonDevice =
        engine.nowSeconds +
        lookahead.inMicroseconds / 1e6 +
        engine.outputLatencySeconds;
    final brake = _brakeMs;
    final gate = _gateMs;
    double horizon() {
      var h = _musicalAt(horizonDevice);
      if (brake != null && h > brake) h = brake;
      if (gate != null && h > gate) h = gate;
      return h;
    }

    final earliest = engine.earliestScheduleSeconds;
    final midi = <ScheduledMidi>[];
    var horizonMs = horizon();
    horizonMs = _closeLoops(midi, earliest, horizon, horizonMs);
    horizonMs = _closeJumps(midi, earliest, horizon, horizonMs);

    final loopEnd = _loopEndMs;
    if (horizonMs > _scheduledUpToMs) {
      _emitUpTo(midi, earliest, horizonMs, loopEnd);
      _scheduledUpToMs = horizonMs;
    }
    if (midi.isNotEmpty) engine.schedule(midi);

    // Todo evento que ainda faltava já entrou na agenda: não há mais nada
    // para o Timer fazer (com loop, nunca acaba).
    if (loopEnd == null && horizonMs >= track.durationMs) {
      _timer?.cancel();
      _timer = null;
    }
  }

  /// Fecha as voltas do loop que cabem até [horizonMs]. Cada volta tem que
  /// avançar (start < end e a âncora anda para `startMs`), então o laço
  /// termina; o teto protege de um loop ínfimo com o relógio parado. Devolve o
  /// horizonte depois das voltas.
  double _closeLoops(
    List<ScheduledMidi> midi,
    double earliest,
    double Function() horizon,
    double horizonMs,
  ) {
    final loopStart = _loopStartMs;
    final loopEnd = _loopEndMs;
    if (loopStart == null || loopEnd == null) return horizonMs;
    var h = horizonMs;
    var guard = 0;
    while (_scheduledUpToMs < loopEnd && h >= loopEnd && guard++ < 64) {
      _emit(midi, (
        lo: _scheduledUpToMs,
        hi: loopEnd,
        earliest: earliest,
      ), cutMs: loopEnd);
      final wrapDevice = _deviceAt(loopEnd);
      _segments.add(_Segment(wrapDevice, _deviceT0, _musicalT0));
      _musicalT0 = loopStart;
      _deviceT0 = wrapDevice;
      _scheduledUpToMs = loopStart;
      _laps++;
      onLoop?.call(_laps);
      h = horizon();
    }
    return h;
  }

  /// Fecha os saltos de caminho que cabem até [horizonMs]: igual à volta do
  /// loop, mas para a frente — ao alcançar o início, emite até ele (com os
  /// `offMs` cortados) e reancora no destino no instante em que o início soa,
  /// sem lacuna. Cada salto avança, então o laço termina. Devolve o horizonte
  /// depois dos saltos.
  double _closeJumps(
    List<ScheduledMidi> midi,
    double earliest,
    double Function() horizon,
    double horizonMs,
  ) {
    if (_jumps.isEmpty) return horizonMs;
    var h = horizonMs;
    var guard = 0;
    while (guard++ < 64) {
      ({double startMs, double endMs})? gap;
      for (final jump in _jumps) {
        if (jump.startMs >= _scheduledUpToMs && h >= jump.startMs) {
          gap = jump;
          break;
        }
      }
      if (gap == null) break;
      final g = gap;
      _emit(
        midi,
        (lo: _scheduledUpToMs, hi: g.startMs, earliest: earliest),
        cutMs: g.startMs,
        stopAt: _stopAtMs,
      );
      final jumpDevice = _deviceAt(g.startMs);
      _segments.add(_Segment(jumpDevice, _deviceT0, _musicalT0));
      _musicalT0 = g.endMs;
      _deviceT0 = jumpDevice;
      _scheduledUpToMs = g.endMs;
      _jumpsTaken++;
      onJump?.call(g.endMs);
      h = horizon();
    }
    return h;
  }

  /// Emite o que vai de [_scheduledUpToMs] até [horizonMs]; com um [loopEnd],
  /// corta os `offMs` no fim do loop (ou no teto de parada, se ele vem antes).
  void _emitUpTo(
    List<ScheduledMidi> midi,
    double earliest,
    double horizonMs,
    double? loopEnd,
  ) {
    final stopAt = _stopAtMs;
    final double? cut;
    if (loopEnd != null && horizonMs > loopEnd) {
      cut = loopEnd;
    } else if (stopAt != null && horizonMs > stopAt) {
      cut = stopAt;
    } else {
      cut = null;
    }
    _emit(
      midi,
      (lo: _scheduledUpToMs, hi: horizonMs, earliest: earliest),
      cutMs: cut,
      stopAt: stopAt,
    );
  }

  /// Agenda em [midi] o que começa em `[lo, hi)`: notas (com `offMs`
  /// cortado em [cutMs]), cliques do metrônomo e da contagem inicial.
  /// [stopAt] (teto da passagem única, J04) capa o `onMs` de notas e cliques
  /// — a posição continua correndo além dele.
  void _emit(
    List<ScheduledMidi> midi,
    ({double lo, double hi, double earliest}) window, {
    double? cutMs,
    double? stopAt,
  }) {
    final lo = window.lo;
    final hi = window.hi;
    final earliest = window.earliest;
    final floor = _floorMs;
    final noteLo = floor != null && lo < floor ? floor : lo;
    final noteHi = stopAt != null && hi > stopAt ? stopAt : hi;
    if (!countInOnly && noteHi > noteLo) {
      final notes = (lo: noteLo, hi: noteHi, earliest: earliest);
      _noteEvents(midi, notes, cutMs);
      _pedalEvents(midi, notes, cutMs);
    }
    for (final b in _countIn) {
      if (b.ms >= lo && b.ms < hi && (stopAt == null || b.ms < stopAt)) {
        _click(midi, b, earliest);
      }
    }
    if (!countInOnly && metronomeOn && !metronomeMuted) {
      _metronomeClicks(midi, window, stopAt, floor);
    }
  }

  /// As notas que começam em [window] (com o `offMs` cortado em [cutMs]).
  void _noteEvents(
    List<ScheduledMidi> midi,
    ({double lo, double hi, double earliest}) window,
    double? cutMs,
  ) {
    final earliest = window.earliest;
    for (final e in track.startingIn(window.lo, window.hi, staves: _staves)) {
      // Atrasado (tick perdido, GC): nunca descarte o par — toque no mais
      // cedo possível.
      final onAt = _clamp(_deviceAt(e.onMs), earliest);
      final offMs = cutMs != null && e.offMs > cutMs ? cutMs : e.offMs;
      final rawOffAt = _deviceAt(offMs) - _kNoteOffLeadSeconds;
      final offAt = _clamp(rawOffAt, earliest).clamp(onAt, double.infinity);
      final pitch = pitchOf(e.pitch);
      midi.add(ScheduledMidi(onAt, 0x90 | e.channel, pitch, e.velocity));
      midi.add(ScheduledMidi(offAt, 0x80 | e.channel, pitch, 0));
    }
  }

  /// Os cliques do metrônomo em [window], até [stopAt] e a partir de [floor].
  void _metronomeClicks(
    List<ScheduledMidi> midi,
    ({double lo, double hi, double earliest}) window,
    double? stopAt,
    double? floor,
  ) {
    for (final b in clickBeats ?? beats) {
      if (b.ms >= window.hi) break;
      if (stopAt != null && b.ms >= stopAt) break;
      if (b.ms >= window.lo && (floor == null || b.ms >= floor)) {
        _click(midi, b, window.earliest);
      }
    }
  }

  void _click(List<ScheduledMidi> midi, Beat b, double earliest) {
    final at = _clamp(_deviceAt(b.ms), earliest);
    final note = b.accent ? kMetronomeAccentNote : kMetronomeNote;
    DiagLog.log(
      'metronomo',
      'clique compasso=${b.measure} ms=${b.ms.toStringAsFixed(1)} '
          '${b.accent ? 'forte' : 'fraco'}',
    );
    midi.add(ScheduledMidi(at, 0x90 | kMetronomeChannel, note, 100));
    midi.add(ScheduledMidi(at + 0.05, 0x80 | kMetronomeChannel, note, 0));
  }

  double _clamp(double at, double earliest) => at < earliest ? earliest : at;

  /// O pedal de sustain (CC64) em [window]: o estado em `lo` (para o começo,
  /// um `seek`, a volta do loop e um salto, que não são contínuos com o que já
  /// foi agendado), os eventos da janela e, se há [cutMs], o pedal solto nele
  /// (como as notas, que são cortadas ali). O motor nunca recebe um evento que
  /// não muda o que ele já tem ([_pedalSent]).
  void _pedalEvents(
    List<ScheduledMidi> midi,
    ({double lo, double hi, double earliest}) window,
    double? cutMs,
  ) {
    final pedal = track.pedal;
    if (pedal.isEmpty) return;
    final earliest = window.earliest;
    final staves = _staves;
    bool vale(PedalEvent p) => staves == null || staves.contains(p.staff);
    void mandar(int channel, bool down, double ms) {
      if ((_pedalSent[channel] ?? false) == down) return;
      _pedalSent[channel] = down;
      midi.add(
        ScheduledMidi(
          _clamp(_deviceAt(ms), earliest),
          0xB0 | channel,
          _kSustainController,
          down ? 127 : 0,
        ),
      );
    }

    // O estado em `lo`: o último evento de cada canal antes dele.
    final emLo = <int, bool>{};
    for (final p in pedal) {
      if (p.timeMs >= window.lo) break;
      if (vale(p)) emLo[p.channel] = p.dir == PedalDir.down;
    }
    for (final channel in {..._pedalSent.keys, ...emLo.keys}) {
      mandar(channel, emLo[channel] ?? false, window.lo);
    }
    for (final p in pedal) {
      if (p.timeMs < window.lo) continue;
      if (p.timeMs >= window.hi) break;
      if (cutMs != null && p.timeMs >= cutMs) break;
      if (vale(p)) mandar(p.channel, p.dir == PedalDir.down, p.timeMs);
    }
    if (cutMs != null) {
      for (final channel in _pedalSent.keys.toList()) {
        mandar(channel, false, cutMs);
      }
    }
  }
}

class _Segment {
  const _Segment(this.until, this.deviceT0, this.musicalT0);

  final double until;
  final double deviceT0;
  final double musicalT0;
}
