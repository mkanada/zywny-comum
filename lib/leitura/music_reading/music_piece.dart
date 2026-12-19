// LM02: o modelo da música que o medidor (T18) lê. Dart puro, sem Flutter.
// Quem a monta é o Verovio (`readMusic`, music_verovio.dart): nada aqui sai da
// leitura direta do MusicXML ou do MEI. Os filtros leem esta estrutura.
// O tempo é em semínimas (a semínima vale 1); o milissegundo é do `MusicTimes`.

/// Semitons de cada passo (0 = dó … 6 = si), na escala maior.
const List<int> _semitonesOfStep = [0, 2, 4, 5, 7, 9, 11];

/// Semitons numa oitava.
const int _semitonesPerOctave = 12;

/// Passos (graus diatônicos) numa oitava.
const int _stepsPerOctave = 7;

/// Uma nota (ou pausa) da partitura, como o Verovio a entrega.
class MusicNote {
  const MusicNote({
    required this.id,
    required this.measure,
    required this.staff,
    required this.layer,
    required this.onset,
    required this.length,
    required this.dur,
    this.dots = 0,
    this.rest = false,
    this.step,
    this.octave,
    this.alter = 0,
    this.tieStart = false,
    this.tieEnd = false,
    this.grace = false,
    this.tuplet = false,
  });

  /// O xml:id da nota ou pausa, o mesmo do Verovio (cena, timemap e MIDI).
  final String id;

  /// Índice (base 0) do compasso em [MusicPiece.measures].
  final int measure;

  /// 1 = pauta de sol, 2 = pauta de fá.
  final int staff;

  /// O n da `<layer>` (voz) dentro da pauta.
  final int layer;

  /// Onde a nota começa, em semínimas, contado do começo do primeiro compasso
  /// da peça (sem a introdução).
  final double onset;

  /// Quanto dura, em semínimas (com o ponto e a quiáltera; 0 na apojatura).
  final double length;

  /// A figura escrita: 1, 2, 4, 8, 16, 32… (semibreve, mínima, semínima…).
  /// 0 quando a figura não tem número: breve, longa, máxima e pausa de compasso
  /// (quem conta o tempo é o [length]).
  final int dur;

  /// Pontos de aumento (0, 1, 2…).
  final int dots;

  /// Pausa (não tem altura).
  final bool rest;

  /// O passo da altura: 0 = dó … 6 = si; null na pausa.
  final int? step;

  /// A oitava, no padrão do MEI (dó4 é o dó central); null na pausa.
  final int? octave;

  /// A alteração que soa, em semitons: −2 a 2 (a que o Verovio aplica na
  /// altura: armadura, acidente da frase ou escrito).
  final int alter;

  /// A nota abre uma ligadura (soa junto com a seguinte, que é a continuação).
  final bool tieStart;

  /// A nota fecha uma ligadura: é continuação, não ataque.
  final bool tieEnd;

  /// Apojatura (o grupo `graceGrp` ou o atributo `grace` que o Verovio dá): não
  /// tem tempo próprio.
  final bool grace;

  /// A nota está dentro de uma quiáltera (grupo irregular).
  final bool tuplet;

  /// Quando a nota começa, em semínimas (o fim sai de [length]).
  double get end => onset + length;

  /// Ataque: nota com som que não é continuação de ligadura nem apojatura.
  bool get attack => !rest && !tieEnd && !grace;

  /// O grau diatônico: `oitava × 7 + passo` (dó4 = 28). Null na pausa.
  int? get diatonic {
    final o = octave;
    final s = step;
    if (o == null || s == null) return null;
    return o * _stepsPerOctave + s;
  }

  /// A altura MIDI que soa (dó4 = 60). Null na pausa.
  int? get midi {
    final o = octave;
    final s = step;
    if (o == null || s == null) return null;
    // A oitava 4 começa em 60: (4 + 1) × 12.
    return (o + 1) * _semitonesPerOctave + _semitonesOfStep[s] + alter;
  }
}

/// Um compasso da peça, na ordem em que a partitura o escreve (sem repetir as
/// voltas).
class MusicMeasure {
  const MusicMeasure({
    required this.label,
    required this.start,
    required this.length,
    required this.meter,
    this.repeatStart = false,
    this.repeatEnd = false,
    this.id = '',
  });

  /// O n do compasso ("1", "2", "0" na anacruse…), como o Verovio o dá.
  final String label;

  /// O `xml:id` do compasso na cena do Verovio (o mesmo que a partitura desenhada
  /// tem). É por ele que se liga o compasso à numeração lógica do `TrailPath`
  /// (LP04); vazio nas peças de teste que não o pedem.
  final String id;

  /// Onde o compasso começa, em semínimas, contado do começo da peça.
  final double start;

  /// Quanto mede, em semínimas. A anacruse é mais curta que a fórmula.
  final double length;

  /// A fórmula vigente: "4/4", "3/4", "6/8"…
  final String meter;

  /// Começa uma barra de repetição (o `left` do compasso é `rptstart`).
  final bool repeatStart;

  /// Termina uma barra de repetição (o `right` do compasso é `rptend`).
  final bool repeatEnd;

  /// Onde o compasso acaba, em semínimas.
  double get end => start + length;

  /// O mesmo compasso com a fórmula [newMeter] (ver `MusicPiece.withMeters`).
  MusicMeasure withMeter(String newMeter) => MusicMeasure(
    label: label,
    start: start,
    length: length,
    meter: newMeter,
    repeatStart: repeatStart,
    repeatEnd: repeatEnd,
    id: id,
  );
}

/// A peça inteira, como o Verovio a entrega.
class MusicPiece {
  const MusicPiece({
    required this.measures,
    required this.notes,
    required this.keyFifths,
    required this.meters,
    this.keyChanges = 0,
    this.ornaments = 0,
    this.ornamented = const {},
    this.tempoBpm,
    this.introMeasures = 0,
    this.unplayedMeasures = 0,
  });

  /// Os compassos escritos, na ordem do documento.
  final List<MusicMeasure> measures;

  /// Todas as notas e pausas, ordenadas por [MusicNote.onset], depois pauta,
  /// voz, pausa antes de nota e altura mais baixa antes.
  final List<MusicNote> notes;

  /// A armadura do começo: + sustenidos, − bemóis.
  final int keyFifths;

  /// As fórmulas de compasso, na ordem em que aparecem, sem repetir vizinhas.
  final List<String> meters;

  /// Quantas vezes a armadura muda depois do começo.
  final int keyChanges;

  /// Quantos trinados, mordentes e grupetos (`trill`, `mordent`, `turn`) há.
  final int ornaments;

  /// Os ids das notas que levam um trinado, mordente ou grupeto (o `startid` do
  /// ornamento que o Verovio desenha). Na rodada, essas notas não se cobram
  /// (LP23, decisão B); o que soa do ornamento não está aqui.
  final Set<String> ornamented;

  /// O primeiro andamento do timemap do Verovio, em semínimas por minuto.
  final double? tempoBpm;

  /// Quantos compassos de introdução foram pulados (`n` terminando em `i`).
  final int introMeasures;

  /// Quantos compassos escritos no fim a música não toca (o Verovio não os traz
  /// no timemap: vêm depois de uma barra final). Não entram em [measures].
  final int unplayedMeasures;

  /// A peça com a fórmula de cada compasso trocada pela de [meters] (id → "n/d", do
  /// `music.json` do Verovio). O leitor da cena pode dar a um compasso a fórmula do
  /// sistema seguinte (o `meterSig` de cortesia, no fim do sistema anterior), e a
  /// trilha de cifras (AC08) precisa da fórmula certa de cada compasso. Sem diferença,
  /// devolve esta mesma peça: o cache de `MusicTimes` é por peça.
  MusicPiece withMeters(Map<String, String> meters) {
    final changes = {
      for (final measure in measures)
        if (meters[measure.id] case final meter? when meter != measure.meter)
          measure.id: meter,
    };
    if (changes.isEmpty) return this;
    return MusicPiece(
      measures: [
        for (final measure in measures)
          if (changes[measure.id] case final meter?)
            measure.withMeter(meter)
          else
            measure,
      ],
      notes: notes,
      keyFifths: keyFifths,
      meters: this.meters,
      keyChanges: keyChanges,
      ornaments: ornaments,
      ornamented: ornamented,
      tempoBpm: tempoBpm,
      introMeasures: introMeasures,
      unplayedMeasures: unplayedMeasures,
    );
  }

  /// As notas (e pausas) de uma pauta, na ordem de [notes].
  Iterable<MusicNote> onStaff(int staff) =>
      notes.where((note) => note.staff == staff);
}
