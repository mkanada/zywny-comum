// EX24 — as marcas de expressão de `music.json` (§2.9, regra 10): o leitor as
// lê, e um pacote antigo, sem as listas, continua valendo.
import 'package:flutter_test/flutter_test.dart';
import 'package:score_bridge/src/parser.dart';

void main() {
  test('lê dinâmica, cunha, ligadura, articulação, arpejo e dedo', () {
    final music = parseMusicDocument({
      'ornaments': <Object>[],
      'measures': <Object>[],
      'dynamics': [
        {'id': 'd1', 'startid': 'n1', 'level': 'p'},
        // Sem a nota não há onde pôr.
        {'id': 'd2', 'startid': null, 'level': 'f'},
      ],
      'hairpins': [
        {'id': 'h1', 'form': 'dim', 'startid': 'n1', 'endid': 'n4'},
      ],
      'slurs': [
        {'id': 's1', 'startid': 'n1', 'endid': 'n3'},
      ],
      'staccato': ['n2'],
      'accents': ['n3'],
      'arpeggios': ['n4', 'n5'],
      'fingerings': [
        {'id': 'n1', 'text': '4'},
      ],
    }, path: 'music');

    expect(music.dynamics.single.level, 'p');
    expect(music.hairpins.single.crescendo, isFalse);
    expect(music.hairpins.single.endId, 'n4');
    expect(music.slurs, [('n1', 'n3')]);
    expect(music.staccato, {'n2'});
    expect(music.accents, {'n3'});
    expect(music.arpeggios, {'n4', 'n5'});
    expect(music.fingerings, {'n1': '4'});
  });

  test('um music.json anterior não traz marca nenhuma', () {
    final music = parseMusicDocument({
      'version': 1,
      'ornaments': <Object>[],
      'measures': <Object>[],
    }, path: 'music');

    expect(music.dynamics, isEmpty);
    expect(music.hairpins, isEmpty);
    expect(music.slurs, isEmpty);
    expect(music.staccato, isEmpty);
    expect(music.accents, isEmpty);
    expect(music.arpeggios, isEmpty);
    expect(music.fingerings, isEmpty);
  });
}
