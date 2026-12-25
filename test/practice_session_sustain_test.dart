// EX23: segurar as notas de um arpejo (`WaitModeSession.sustainGroupOf`). Dentro
// do grupo, a nota tocada segue presa; soltar cedo não é erro, e o passo espera a
// tecla voltar.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_audio/performance_track.dart';
import 'package:zywny_comum/practice/practice_session.dart';

/// Uma sessão com uma nota de [pitches] a cada 100 ms, em grupos de [group].
WaitModeSession _session(List<int> pitches, {int group = 4}) =>
    WaitModeSession([
      for (final (i, pitch) in pitches.indexed)
        PracticeStep(
          index: i,
          onMs: i * 100,
          notes: [
            SoundEvent(
              id: 'n$i',
              pitch: pitch,
              onMs: i * 100,
              offMs: i * 100 + 100,
              staff: 1,
              channel: 0,
              program: 0,
              velocity: 80,
              ornament: false,
            ),
          ],
          remaining: {pitch},
        ),
    ], sustainGroupOf: (ms) => ms ~/ (100 * group));

List<String> _dropped(WaitModeSession session) => [
  for (final note in session.state!.dropped) note.id,
];

void main() {
  test('tudo preso até o grupo acabar; no grupo seguinte pode soltar', () {
    final session = _session([60, 64, 67, 72, 62]);
    for (final pitch in [60, 64, 67, 72]) {
      session.noteOn(pitch, atMs: 0);
    }
    expect(session.state!.index, 4);
    [60, 64, 67, 72].forEach(session.noteOff);
    expect(_dropped(session), isEmpty);
    session.noteOn(62, atMs: 0);
    expect(session.done, isTrue);
  });

  test('solta cedo: o passo espera a tecla voltar, sem erro', () {
    final session = _session([60, 64, 67]);
    final verdicts = <NoteVerdict>[];
    session.verdicts.listen(verdicts.add);
    session
      ..noteOn(60, atMs: 0)
      ..noteOff(60);
    expect(_dropped(session), ['n0']);
    session.noteOn(64, atMs: 0);
    expect(session.state!.index, 1, reason: 'falta o dó');
    session.noteOn(60, atMs: 5000);
    expect(session.state!.index, 2);
    expect(_dropped(session), isEmpty);
    expect(verdicts.map((v) => v.kind).toSet(), {PracticeVerdictKind.correct});
  });

  test('a tecla que volta no mesmo grupo se solta e se toca de novo', () {
    final session = _session([60, 64, 60, 67]);
    session
      ..noteOn(60, atMs: 0)
      ..noteOn(64, atMs: 0);
    expect(session.state!.index, 2);
    session
      ..noteOff(60)
      ..noteOn(60, atMs: 0);
    expect(session.state!.index, 3);
    session.noteOn(67, atMs: 0);
    expect(session.done, isTrue);
  });

  test('depois da volta no meio do grupo, o que veio antes não se cobra', () {
    final session = _session([60, 64, 67, 72]);
    session.resetTo(200);
    session.noteOn(67, atMs: 0);
    expect(session.state!.index, 3);
    expect(_dropped(session), isEmpty);
  });

  test('a tecla errada continua errada', () {
    final session = _session([60, 64]);
    final verdicts = <NoteVerdict>[];
    session.verdicts.listen(verdicts.add);
    session
      ..noteOn(60, atMs: 0)
      ..noteOn(61, atMs: 0);
    expect(verdicts.last.kind, PracticeVerdictKind.wrong);
  });
}
