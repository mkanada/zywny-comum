// BL30a — o player da rodada de partitura (`exercise_screen.dart`): a partitura
// que segue o relógio do executor e vira as páginas, com as cores do que o app
// toca e do que o aluno toca. Sem estado: quem chama passa o executor, a vista
// e a cor do destaque pendente.

import 'package:flutter/material.dart' show Color;
import 'package:score_bridge/score_bridge.dart';
import 'package:zywny_audio/audio_playback_clock.dart';
import 'package:zywny_comum/practice/app_hand.dart';
import 'package:zywny_comum/practice/practice_colors.dart'
    show kPracticeAppHandColor;

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

import '../../exercise/score_round_runner.dart';

import 'package:zywny_comum/leitura/course/score/lesson_score.dart'
    show hasEncodedBreaks;
import 'package:zywny_comum/leitura/course/ui/student_part_colors.dart';

/// O player da rodada já carregada em [runner], na vista [view]: segue o relógio
/// do áudio e vira as páginas. [pendingColor] é o destaque do pendente
/// (`practicePendingColor`).
ScorePlayer novoPlayerDaRodada(
  ScoreRoundRunner runner,
  ScoreRound round,
  ScoreViewCubit view,
  Color pendingColor,
) {
  final player = ScorePlayer(
    document: runner.document,
    controller: runner.controller,
    view: view,
    highlightColor: pendingColor,
    mergeTies: true,
    // Peça com frases (a leitura da fase 2 em diante): quem lê à primeira
    // vista olha adiante, então a página nova aparece um compasso antes.
    revealLeadMeasures: hasEncodedBreaks(round.bytes) ? 1 : 0,
  );
  // Como `_paintForPractice` em `main.dart`: a mão do app em cinza; no
  // modo espera as notas do aluno são do treino e o player só vira
  // páginas.
  final track = runner.track;
  final hand = runner.practice.hand;
  // Na leitura pela música (LP11) as notas que o app toca (`appNotes`) acendem
  // em cinza, como a mão do app. Como em `studentNotes` abaixo, o conjunto leva
  // o id da cena, que é o que o player consulta.
  final handNotes = appHandNoteIds(track, hand);
  // As notas que o app toca na leitura pela música acendem na cor do
  // destaque, só mais suave: em cinza sobre o cinza delas (parado) o destaque
  // quase não se via e o aluno perdia o fio.
  final songNotes = {
    if (round.studentRuns.isNotEmpty)
      for (final id in round.appNotes) ...[
        id,
        runner.document.sceneIdOf(id) ?? id,
      ],
  };
  final appNotes = {...handNotes, ...songNotes};
  player.highlightColorOf = appNotes.isEmpty
      ? null
      : (id) => songNotes.contains(id)
            ? softenedHighlight(player.highlightColor)
            : appNotes.contains(id)
            ? kPracticeAppHandColor
            : null;
  // No modo espera, o player não acende as notas do aluno: quem as pinta é o
  // controlador (a esperada e a certa). O `hold` espera cada nota igual.
  // Seguindo o aluno (`rubato`) é o mesmo: as notas dele são do treino.
  if (round.mode.waitsForNotes || runner.followsStudent) {
    final studentNotes = {
      for (final id in studentHandNoteIds(track, hand)) ...[
        id,
        runner.document.sceneIdOf(id) ?? id,
      ],
    };
    player.skipHighlight = studentNotes.contains;
  }
  player.clock = runner.followsStudent
      ? _StudentClock(runner)
      : AudioPlaybackClock(runner.scheduler);
  return player;
}

/// JZ13b: a partitura anda com quem toca. Na contagem vale o relógio do áudio;
/// depois, o ataque que o aluno vai tocar.
class _StudentClock implements PlaybackClock {
  const _StudentClock(this.runner);

  final ScoreRoundRunner runner;

  @override
  double get positionMs => runner.scheduler.isCountingIn
      ? runner.scheduler.positionMs
      : runner.practice.followPositionMs;

  @override
  bool get isRunning => runner.scheduler.isRunning;
}

/// A volta na hora (LP24): leva o [player] a [startMs] e, se ele já parou, o liga.
/// Erro no último compasso: o player parou sozinho no fim da música e o `seek`
/// não o religa; sem o `play` a partitura e o painel do Eco ficavam parados
/// durante a volta (issue 48). Ele segue o relógio do áudio, que só anda quando
/// o degrau começa.
void rewindPlayerTo(ScorePlayer player, double startMs) {
  player.seek(Duration(microseconds: (startMs * 1000).round()));
  if (!player.isPlaying) player.play();
}
