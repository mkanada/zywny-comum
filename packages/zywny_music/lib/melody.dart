// EX16 — a melodia de uma partitura do autor: as notas com a hora em semínimas,
// os compassos, a armadura, as cifras e as marcas de troca de acorde (`chg`).
// Só o modelo, em Dart puro: quem a lê é o Verovio, no app (`melodyFromVerovio`,
// JZ02). Serve ao validador do curso, ao `harmonize` e ao `play-lead-sheet`.
//
// A melodia é a da pauta 1, voz 1, da primeira parte. Um acorde nela fica com a
// nota mais aguda; a apojatura não entra; a ligadura de notas iguais vira uma
// nota só.

import 'package:meta/meta.dart';

/// Uma nota da melodia: a altura MIDI, a hora e a duração em semínimas (1 é a
/// semínima, qualquer que seja o compasso), e o id da nota.
@immutable
class MelodyNote {
  const MelodyNote({
    required this.pitch,
    required this.start,
    required this.beats,
    this.id,
    this.accent = false,
  });

  final int pitch;
  final double start;
  final double beats;

  /// O id da nota no Verovio (com `xmlIdSeed: 1`), ou na melodia gerada; é o
  /// que a tela usa para destacar a nota. `null` quando não há.
  final String? id;

  /// O acento escrito na nota (o medidor `accents`, JZ13).
  final bool accent;
}

/// Um compasso do arquivo: onde começa e quantas semínimas tem, e a fórmula.
@immutable
class MelodyMeasure {
  const MelodyMeasure({
    required this.start,
    required this.beats,
    required this.time,
  });

  final double start;
  final double beats;

  /// A fórmula do compasso (`4/4`, `3/4`…).
  final String time;
}

/// Uma cifra do arquivo (`<harmony>`, EX17): a hora em semínimas desde o começo
/// da peça e o nome da cifra na grafia da EX01 (`C7M`, `Dm7(b5)`, `G/B`), ou
/// `null` quando o tipo de acorde do arquivo não tem nome nessa grafia.
@immutable
class MelodyHarmony {
  const MelodyHarmony({
    required this.start,
    required this.symbol,
    required this.kind,
  });

  final double start;

  /// A cifra na grafia da EX01, ou `null` (ver [kind]).
  final String? symbol;

  /// O tipo de acorde como o arquivo o escreveu (`major-seventh`), para a
  /// mensagem de erro quando [symbol] é `null`.
  final String kind;
}

/// A melodia lida: as notas, os compassos, a armadura, as marcas `chg` e as
/// cifras (`<harmony>`, vazias nos arquivos sem cifra).
@immutable
class MelodyScore {
  const MelodyScore({
    required this.notes,
    required this.measures,
    required this.changes,
    required this.fifths,
    required this.minor,
    this.harmonies = const [],
    this.played = const [],
    this.polyphonic = const {},
  });

  /// A ordem em que o Verovio toca os compassos (índices em [measures]), com as
  /// repetições e as casas desdobradas (JZ23). Vazia: a ordem escrita.
  final List<int> played;

  /// Os compassos (índices em [measures]) com mais de uma voz na pauta da
  /// melodia: outra camada ou duas notas no mesmo instante (JZ23, a frase do
  /// `echo`). A mão esquerda, noutra pauta, não conta.
  final Set<int> polyphonic;

  /// As cifras da partitura, em ordem de hora (EX17).
  final List<MelodyHarmony> harmonies;

  /// As notas, em ordem de hora.
  final List<MelodyNote> notes;

  /// Os compassos, em ordem.
  final List<MelodyMeasure> measures;

  /// As marcas de troca de acorde (`<words>chg</words>`), em semínimas desde o
  /// começo, em ordem.
  final List<double> changes;

  /// A armadura: quantos sustenidos (negativo, bemóis); `null` na melodia sem
  /// armadura declarada (a gerada). Na lida pelo Verovio, um arquivo sem
  /// armadura sai como dó maior (0).
  final int? fifths;

  /// `<mode>minor</mode>`: a armadura é de menor (a tônica fica 3 semitons
  /// abaixo da maior).
  final bool minor;

  /// A fórmula do primeiro compasso (`4/4` se o arquivo não tem `<time>`).
  String get time => measures.isEmpty ? '4/4' : measures.first.time;

  /// O compasso (base 0) que contém a hora [at], em semínimas (EX17).
  int measureAt(double at) {
    var found = 0;
    for (var m = 0; m < measures.length; m++) {
      if (measures[m].start <= at + 1e-9) found = m;
    }
    return found;
  }

  /// A classe de altura da tônica (0 a 11), ou `null` sem armadura.
  int? get tonicPc {
    final f = fifths;
    if (f == null) return null;
    final major = _mod12(f * 7);
    return minor ? _mod12(major + 9) : major;
  }

  static int _mod12(int x) => ((x % 12) + 12) % 12;
}
