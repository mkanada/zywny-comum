import 'dart:typed_data';

import 'package:meta/meta.dart';

import 'package:zywny_comum/leitura/course/exercise/echo_plan.dart';
import 'package:zywny_comum/practice/chord_demand.dart';
import 'package:zywny_comum/practice/expression_marks.dart';
import 'package:zywny_comum/practice/hand.dart';
import 'package:zywny_comum/practice/meter_result.dart';

import 'package:zywny_course_format/course_model.dart';
import 'package:zywny_music/click_plan.dart';

/// Uma nota de um ornamento por extenso (T10): a altura MIDI e o trecho da
/// nota principal em que ela soa, em frações da duração dela (0 é o começo, 1
/// o fim). O executor a passa ao `PerformanceTrack.withOrnaments` como
/// `OrnamentNote` (este arquivo fica sem Flutter: a linha de comando o usa).
typedef OrnamentPart = ({int pitch, double start, double end});

/// O que os enfeites da partitura do autor põem na rodada (EX23): as notas de
/// cada um ([ScoreRound.ornaments]), as que não se cobram, os grupos e quantas
/// notas de cada enfeite se cobram. Com ele, a rodada liga também a janela
/// adaptativa e o perdão da nota que soa.
typedef OrnamentFill = ({
  Map<String, List<OrnamentPart>> ornaments,
  Set<String> free,
  Map<String, int> groups,
  Map<String, int> charged,
});

/// Uma nota da realização de referência de um ataque de cifra (AC11, tocar pela
/// cifra): a que o acorde pede no instante do ataque. A partitura da rodada não a
/// tem (a pauta de fá é de pausas), então quem a toca é o aluno virtual, no lugar
/// do aluno. Não entra no MEI nem na avaliação pelos ids: o juiz de acordes a cobra
/// pelas exigências (`ScoreRound.chordDemands`). Dart puro, como [OrnamentPart].
typedef ChordTargetNote = ({String id, int pitch, double onMs, double offMs});

/// Uma rodada de exercício, já sorteada e pronta para rodar. Duas famílias:
/// as de **partitura** (o aluno toca no teclado MIDI) e as de **pergunta**
/// (botões).
abstract class ExerciseRound {
  const ExerciseRound();
}

/// Rodada de partitura: os bytes que o `ScoreRenderer` desenha e o modo em
/// que o treino conduz o tempo.
class ScoreRound extends ExerciseRound {
  const ScoreRound({
    required this.bytes,
    required this.fileName,
    required this.mode,
    required this.hand,
    this.speed = 1.0,
    this.pitches = const [],
    this.noteIds = const [],
    this.measures,
    this.bpm,
    this.ornaments = const {},
    this.freeNotes = const {},
    this.marks = ExpressionMarks.empty,
    this.groups = const {},
    this.adaptiveWindow = false,
    this.forgiveSounding = false,
    this.tremoloHeads = false,
    this.transpose,
    this.keyLabel,
    this.curtain = false,
    this.untilNextDownbeat = false,
    this.chainLength = 1,
    this.step = 0,
    this.speedFactor = 1.0,
    this.hiddenMeasures = const {},
    this.listenFirst = false,
    this.appNotes = const {},
    this.hiddenNotes = const {},
    this.stableIds = false,
    this.studentRuns = const [],
    this.silentNotes = const {},
    this.rewindOnError = false,
    this.repeatMeasures = 1,
    this.replayOnMiss = false,
    this.repeatSpeeds = const [],
    this.repeatWithoutWait = false,
    this.measureLabels = const {},
    this.chordDemands = const [],
    this.chordReference = const [],
    this.echo,
    this.authorOrnaments,
    this.trillStart = TrillStart.upper,
    this.sustain,
    this.chargedOrnaments = const {},
    this.swing,
    this.click,
    this.traps = const [],
  });

  /// MusicXML ou ABC (a **extensão** de [fileName] informa o formato).
  final Uint8List bytes;
  final String fileName;

  /// `wait` (modo espera) ou `realtime` (tempo real, I08).
  final PlayMode mode;

  /// Que pautas o aluno toca. `Hand` só escolhe pautas (pauta 1 = direita):
  /// não importa qual mão a pessoa usa de fato.
  final Hand hand;

  /// Andamento da rodada (1,0 = o escrito). No modo espera não vale.
  final double speed;

  /// Alturas MIDI que soam, na ordem em que o aluno as toca, quando o app
  /// sorteou a rodada (vazio numa partitura do autor). É o que o aluno
  /// simulado e os testes comparam com o `midi.json`.
  final List<int> pitches;

  /// `xml:id` da i-ésima nota (`roundNoteId`), quando a rodada é sorteada.
  final List<String> noteIds;

  /// Só estes compassos **escritos** (`play-score` com `measures`): `5` ou
  /// `5-12`, base 1, inclusivos. `null` é a partitura toda.
  final MeasureRange? measures;

  /// Andamento escrito que vale como 1,0 (`play-score` com `bpm`): o som
  /// sai neste `bpm`, convertido para a velocidade relativa ao andamento
  /// do arquivo. `null` é o andamento da partitura.
  final int? bpm;

  /// O ornamento escrito (trilo, mordente, grupeto) por extenso, pelo
  /// `xml:id` da nota: o Verovio só toca a nota escrita. A nota principal é
  /// cobrada, as outras não (`PerformanceTrack.withOrnaments`, T10). Vazio
  /// numa partitura do autor.
  final Map<String, List<OrnamentPart>> ornaments;

  /// As notas que não se cobram (a apojatura breve), pelo `xml:id`.
  final Set<String> freeNotes;

  /// As marcas de expressão que o `midi.json` não traz (EX07): staccato,
  /// acento e ligadura, pelo `xml:id`. Quem gera a rodada as preenche; a
  /// partitura do autor deixa vazio.
  final ExpressionMarks marks;

  /// As notas de cada *fioritura* (grupo irregular de 9 notas ou mais, T11),
  /// pelo `xml:id` → o número do grupo: o teclado cobra as de dentro só na
  /// ordem (`SoundEvent.groupId`, `PerformanceTrack.withOrnaments`).
  final Map<String, int> groups;

  /// Tempo real: a janela adaptativa e o perdão da nota a mais que soa
  /// (`RealtimeSession.adaptiveWindow` e `forgiveSounding`, T10).
  final bool adaptiveWindow;
  final bool forgiveSounding;

  /// O trêmolo (que o Verovio expande e marca todo como ornamento) cobra a
  /// primeira nota (`PerformanceTrack.withOrnaments`, `tremoloHeads`).
  final bool tremoloHeads;

  /// O intervalo da opção `transpose` do Verovio (`-m3`, `P4`) que leva a
  /// partitura ao tom da rodada (EX05, `keys:` e `cycle:`); `null` toca no
  /// tom escrito. O MIDI sai transposto, como no Q01.
  final String? transpose;

  /// O tom da rodada para a tela e o resultado: "Sol maior", "Lá menor".
  /// `null` quando a partitura toca no tom escrito.
  final String? keyLabel;

  /// `curtain: true` (EX22): os compassos já tocados somem da partitura, e o
  /// seguinte só aparece no último tempo do atual.
  final bool curtain;

  /// A parte acaba no primeiro ataque do compasso depois de [measures] (a
  /// prática acumulativa, EX22), e não no fim do último compasso.
  final bool untilNextDownbeat;

  /// Quantos passos tem a cadeia (`hand: sequence`: 3; a prática acumulativa:
  /// uma por parte), e em qual passo esta rodada está (de 0). Só o último passo
  /// conta como rodada: os outros dão um resultado parcial.
  final int chainLength;
  final int step;

  /// O fator do andamento deste passo, além de [speed] (0,8 nas juntas do
  /// `hand: sequence`). Não vai para [RoundResult.speed]: esse é o andamento
  /// escolhido pelo aluno.
  final double speedFactor;

  /// Os compassos (0-based, na ordem em que tocam) que a **tela** esconde, cada
  /// um com uma pausa de compasso por pauta no lugar (T17, §11.2 do formato):
  /// o MusicXML e a avaliação do teclado não mudam, o aluno toca a partitura
  /// inteira. Nota escondida não tem halo nem responde a toque; ao fim da
  /// rodada a tela as revela.
  final Set<int> hiddenMeasures;

  /// A tela começa a rodada ouvindo a frase inteira (contagem, metrônomo, as
  /// duas mãos, os compassos escondidos soando), e só depois o aluno toca; a
  /// escuta de novo refaz o mesmo exercício e não conta (T17, etapa 3).
  final bool listenFirst;

  /// As notas que o **app** toca, pelo `xml:id`, seja qual for a mão do aluno,
  /// e que o teclado não cobra (o compasso de ouça do eco, issue 22). Vão à
  /// trilha como `PerformanceTrack.withOrnaments(app:)`.
  final Set<String> appNotes;

  /// As notas e pausas que a **tela** esconde, pelo `xml:id`, uma a uma, sem
  /// pausa no lugar (o eco, issue 22: a nota de referência fica à vista). Como
  /// em [hiddenMeasures], o MusicXML e a avaliação não mudam, e a tela as
  /// revela no fim da rodada.
  final Set<String> hiddenNotes;

  /// Desenhar com a semente de ids (`xmlIdSeed: 1`): os ids saem iguais aos do
  /// Verovio que o medidor leu (T18, a leitura pela música). Sem a semente, o
  /// Verovio sorteia os ids a cada desenho de um MusicXML sem `xml:id`.
  final bool stableIds;

  /// Os trechos da parte do aluno, cada um a lista dos ids das notas dele em
  /// ordem (T18): a tela os pinta de azul e desenha a faixa com "você". Vazio
  /// numa rodada comum.
  final List<List<String>> studentRuns;

  /// As notas que **não soam nem se cobram**, pelo `xml:id` (o treino de ritmo da
  /// música: só a parte do aluno toca, sem acompanhamento). Continuam na tela
  /// (em cinza, se estão em [appNotes]); saem da trilha (`PerformanceTrack.without`).
  final Set<String> silentNotes;

  /// A volta na hora (LP24): no instante do erro, a música volta ao começo do compasso,
  /// sem contagem, até sair certo (`PracticeCubit.rewindOnError`). Só a
  /// rodada por item da leitura pela música (`musicRound`) a liga.
  final bool rewindOnError;

  /// Quantos compassos a volta de [rewindOnError] repete, contando o do erro
  /// (issue 51: o erro pode começar na passagem do compasso de antes). 1 repete
  /// só o do erro.
  final int repeatMeasures;

  /// A escuta do erro (o Eco, com [rewindOnError]): no "Errou" da escada o app
  /// toca, só de ouvido, o que o aluno tocou e o que era para tocar antes de o
  /// compasso repetir (`PracticeCubit.onMissReplay`). Nada aparece na
  /// partitura.
  final bool replayOnMiss;

  /// A escada de repetição da volta na hora (LP25): os andamentos, como fração do
  /// escrito, que o compasso com erro percorre antes do andamento da rodada (o
  /// controlador usa só os menores que ele). Vazio: o compasso só repete no
  /// andamento da rodada, depois de "só notas".
  final List<double> repeatSpeeds;

  /// A volta sem o degrau "só notas" (EC04, o Eco): a escada começa no andamento
  /// da rodada (ou no menor de [repeatSpeeds]), e o compasso com erro volta a ele
  /// sem passar pelo modo espera (`PracticeCubit.repeatWithoutWait`). Só vale no
  /// tempo real, com [rewindOnError].
  final bool repeatWithoutWait;

  /// O número que a partitura mostra em cada compasso (o `n` que o Verovio dá),
  /// pelo `xml:id` do compasso: o aviso da escada da volta na hora usa. Vazio
  /// onde a rodada não pede.
  final Map<String, String> measureLabels;

  /// As exigências de acorde da cifra (AC05, tocar pela cifra): um passo a mais
  /// no modo espera, e uma janela por ataque no tempo real (AC05b), em cada
  /// ataque (`ChordDemand`, do zywny-comum). Vazio fora da trilha de tocar pela
  /// cifra.
  final List<ChordDemand> chordDemands;

  /// As notas da realização de referência dos ataques de [chordDemands] (AC11): o
  /// que o acorde pede em cada ataque, com o instante e o fim. Só o aluno virtual
  /// as toca (a partitura não as tem); vazio fora da trilha de tocar pela cifra.
  final List<ChordTargetNote> chordReference;

  /// Os trechos do treino Eco (EC03): de ouça e de toque, pelos compassos. Quem
  /// o tem mostra o painel no lugar da partitura até o resultado
  /// (`ExerciseRoundBody`). `null` fora do Eco.
  final EchoPlan? echo;

  /// `ornaments` do `play-score` (EX23): o que se cobra dos enfeites da
  /// partitura do autor. O executor os lê da partitura desenhada
  /// (`withAuthorOrnaments`) e preenche [ornaments], [freeNotes], [groups] e
  /// [chargedOrnaments]. `null`: o enfeite não soa nem se aceita.
  final OrnamentChoice? authorOrnaments;

  /// `trill-start` do `play-score` (EX23), com [authorOrnaments].
  final TrillStart trillStart;

  /// `sustain` do `play-score` (EX23): até onde as notas seguem presas no modo
  /// espera. `null`: a tecla pode soltar logo.
  final SustainSpan? sustain;

  /// Quantas das primeiras notas de cada item de [ornaments] se cobram, pelo id
  /// (EX23, `ornaments: played`); sem o id, só a principal.
  final Map<String, int> chargedOrnaments;

  /// `swing:` do `play-score` (JZ04): o executor cobra e toca a colcheia do
  /// contratempo no tempo do swing; o desenho fica reto. `null`: como escrito.
  final SwingValue? swing;

  /// `click:` do exercício (JZ07): em que tempos o metrônomo soa na rodada com
  /// andamento. `null`: em todos, como sempre. A contagem inicial soa inteira.
  final ClickPlan? click;

  /// As teclas erradas que têm explicação própria (JZ11: a quarta aumentada do
  /// `quartal-climb` feita justa). Vazio nas outras rodadas.
  final List<PitchTrap> traps;

  /// O passo não é o último da cadeia: o resultado é parcial e não entra no
  /// histórico da rodada.
  bool get partial => step < chainLength - 1;

  ScoreRound copyWith({
    double? speed,
    Set<int>? hiddenMeasures,
    bool? listenFirst,
    Set<String>? appNotes,
    Set<String>? hiddenNotes,
    PlayMode? mode,
    bool? rewindOnError,
    bool? replayOnMiss,
    List<double>? repeatSpeeds,
    bool? repeatWithoutWait,
    List<ChordDemand>? chordDemands,
    List<ChordTargetNote>? chordReference,
    EchoPlan? echo,
    bool? stableIds,
    OrnamentFill? ornamentFill,
    ExpressionMarks? marks,
  }) => ScoreRound(
    bytes: bytes,
    fileName: fileName,
    mode: mode ?? this.mode,
    hand: hand,
    speed: speed ?? this.speed,
    pitches: pitches,
    noteIds: noteIds,
    measures: measures,
    bpm: bpm,
    ornaments: ornamentFill?.ornaments ?? ornaments,
    freeNotes: ornamentFill?.free ?? freeNotes,
    // As marcas de expressão (EX07) saem com a troca de andamento: sem elas o
    // staccato, o acento e a ligadura somem quando o aluno muda o andamento.
    marks: marks ?? this.marks,
    groups: ornamentFill?.groups ?? groups,
    adaptiveWindow: ornamentFill != null || adaptiveWindow,
    forgiveSounding: ornamentFill != null || forgiveSounding,
    tremoloHeads: tremoloHeads,
    transpose: transpose,
    keyLabel: keyLabel,
    curtain: curtain,
    untilNextDownbeat: untilNextDownbeat,
    chainLength: chainLength,
    step: step,
    speedFactor: speedFactor,
    hiddenMeasures: hiddenMeasures ?? this.hiddenMeasures,
    listenFirst: listenFirst ?? this.listenFirst,
    appNotes: appNotes ?? this.appNotes,
    hiddenNotes: hiddenNotes ?? this.hiddenNotes,
    stableIds: stableIds ?? this.stableIds,
    studentRuns: studentRuns,
    silentNotes: silentNotes,
    rewindOnError: rewindOnError ?? this.rewindOnError,
    repeatMeasures: repeatMeasures,
    replayOnMiss: replayOnMiss ?? this.replayOnMiss,
    repeatSpeeds: repeatSpeeds ?? this.repeatSpeeds,
    repeatWithoutWait: repeatWithoutWait ?? this.repeatWithoutWait,
    measureLabels: measureLabels,
    chordDemands: chordDemands ?? this.chordDemands,
    chordReference: chordReference ?? this.chordReference,
    echo: echo ?? this.echo,
    authorOrnaments: authorOrnaments,
    trillStart: trillStart,
    sustain: sustain,
    chargedOrnaments: ornamentFill?.charged ?? chargedOrnaments,
    swing: swing,
    click: click,
    traps: traps,
  );
}

/// Uma tecla errada conhecida (JZ11): se [pitch] foi tocada no lugar de uma das
/// notas [noteIds], o resultado mostra [message].
@immutable
class PitchTrap {
  const PitchTrap({
    required this.noteIds,
    required this.pitch,
    required this.message,
  });

  final Set<String> noteIds;
  final int pitch;
  final String message;
}

/// O resultado de uma rodada: [hits] de [total] e o andamento em que foi
/// tocada ([speed]: 1,0 = o escrito).
@immutable
class RoundResult {
  const RoundResult({
    required this.hits,
    required this.total,
    this.speed = 1.0,
    this.notes,
    this.errors,
    this.missed,
    this.measureErrors = const {},
    this.key,
    this.meters = const {},
    this.feedback = const [],
    this.tempo,
    this.partial = false,
    this.firstTry = const [],
    this.rewinds = const {},
    this.remarks = const [],
  });

  /// Retorno que não vale nota (JZ09: o movimento das vozes; JZ11: a quarta
  /// "corrigida"), em frases.
  final List<String> remarks;

  /// A volta na hora (LP24): quantas vezes cada compasso voltou (a ocorrência,
  /// base 0, como [measureErrors]). Vazio sem volta, ou na rodada que não a liga.
  final Map<int, int> rewinds;

  /// Rodada de perguntas: se cada pergunta saiu de primeira, na ordem (LP22: a
  /// sessão "Ache a nota" precisa saber **quais** notas erraram, não só quantas).
  /// Vazio nas outras rodadas.
  final List<bool> firstTry;

  final int hits;
  final int total;
  final double speed;

  /// O andamento em bpm em que a rodada foi tocada, quando o exercício tem
  /// `bpm` ou escada (EX22); `null` nas outras. A escada anda com ele.
  final int? tempo;

  /// Um passo que não é o último da cadeia (EX22): não conta como rodada no
  /// histórico nem no veredito; só diz se o passo passou.
  final bool partial;

  /// O tom da rodada ("Sol maior") quando a partitura foi transposta (EX05);
  /// `null` no tom escrito e nas outras rodadas. O progresso por tom usa.
  final String? key;

  /// Os medidores que o `pass` do autor pede (EX08), pelo id (`legato`,
  /// `balance`…), na ordem da tabela. Vazio quando o `pass` não pede nenhum.
  final Map<String, MeterResult> meters;

  /// Tempo real (T10): as notas da partitura avaliadas (as tocadas, no tempo
  /// ou fora dele, e as perdidas); `null` nas outras rodadas.
  final int? notes;

  /// Tempo real: os erros, notas perdidas e notas erradas (a fora do tempo
  /// dentro da janela não é erro); `null` nas outras rodadas.
  final int? errors;

  /// Tempo real: das [errors], as notas perdidas (não tocadas nem dentro da
  /// janela); o resto são teclas erradas. `null` nas outras rodadas (UX01).
  final int? missed;

  /// Tempo real: os erros de cada compasso que tem algum (a ocorrência, base
  /// 0, como `ScoreTimeline.measures`).
  final Map<int, int> measureErrors;

  /// O retorno do juiz, em frases (EX10): os erros, na ordem; vazio nas
  /// rodadas que não têm juiz com tempo.
  final List<String> feedback;

  /// Porcentagem inteira, arredondada **para baixo** (89,9% não vira 90),
  /// como o `StageResult.percent`. Nada a tocar (`total == 0`) conta 100.
  int get percent => total == 0 ? 100 : hits * 100 ~/ total;

  /// O andamento em % inteira, para baixo (com folga contra o erro de
  /// binário: 0,75 × 100 é 75).
  int get speedPercent => (speed * 100 + 1e-6).floor();

  /// Se a regra pedida pelo `improvise` (JZ21) passou; `null` nas outras
  /// rodadas. Quem tem a regra é o [CourseRoundResult].
  bool? get rulePassed => null;

  /// O veredito da regra do `improvise` em uma linha; `null` nas outras rodadas.
  String? get ruleReason => null;

  @override
  String toString() => 'RoundResult($hits/$total, $percent%, $speedPercent%)';
}

/// Uma nota com hora marcada: a altura MIDI [pitch] soa em [start] segundos
/// desde o começo, por [seconds] segundos (E05, `listen-score`).
@immutable
class TimedNote {
  const TimedNote(this.pitch, this.start, this.seconds);

  final int pitch;
  final double start;
  final double seconds;
}

/// Um clique do metrônomo em [start] segundos desde o começo; [accent] é o
/// tempo forte (a frase de `listen-score`, que toca com o metrônomo).
@immutable
class PhraseClick {
  const PhraseClick(this.start, {this.accent = false});

  final double start;
  final bool accent;
}
