// LP10: os nomes da rodada da música (T18, "Leitura pela música"): o tom e o
// nome do arquivo que a rodada leva ao Verovio e ao formato do curso. A rodada em
// si (`musicRound`, com o Verovio) é testada em `music_pianist_test.dart` e em
// `music_item_test.dart`.
import 'package:flutter_test/flutter_test.dart';
import 'package:zywny_comum/leitura/music_track/music_round.dart';

void main() {
  test('musicKeyLabel: dó maior e lá menor', () {
    expect(musicKeyLabel(false), 'Dó maior');
    expect(musicKeyLabel(true), 'Lá menor');
  });

  test('musicRoundFileName: .xml vira .musicxml; o resto fica como está', () {
    expect(musicRoundFileName('hino.xml'), 'hino.musicxml');
    expect(musicRoundFileName('Hino.XML'), 'Hino.musicxml');
    expect(musicRoundFileName('hino.musicxml'), 'hino.musicxml');
    expect(musicRoundFileName('hino.mxl'), 'hino.mxl');
  });
}
