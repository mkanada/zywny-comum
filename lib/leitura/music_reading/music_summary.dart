// LP08: o resumo de uma música do catálogo (T18, "Leitura pela música"). Dart
// puro, sem Flutter. De duas leituras do Verovio (a original, para achar o tom,
// e a transposta, para medir) sai o que a coleção guarda de cada música: a
// transposição, o filtro 1, os trechos e o primeiro nível em que cada um serve,
// e as linhas (pauta e voz) com ataque, para o aluno escolher a melodia e o baixo.
//
// Decisões deste passo:
// - a medida é a `musicMeasure` direto, e não o `musicSongPlan`: o plano exige a
//   numeração da rodada (o documento renderizado, LP04), que o resumo não usa.
//   O filtro 1 recusa e o plano sairia `null`; aqui a recusa fica em `rejections`;
// - `kMusicMeterVersion` sobe quando uma regra ou um número dos filtros muda: o
//   catálogo guarda o resumo com a versão e mede de novo o que não bate;
// - o JSON tem chaves curtas e estáveis (`toJson`/`fromJson`): o resumo guardado
//   sobrevive a um rebuild do app, e um resumo de outra versão só é refeito.
import 'package:xml/xml.dart';

import 'music_demands.dart';
import 'music_filter1.dart';
import 'music_key.dart';
import 'music_limits.dart';
import 'music_meter.dart';
import 'music_parts.dart';
import 'music_piece.dart';
import 'music_song_plan.dart';
import 'music_verovio.dart';

/// A versão do medidor: suba quando uma regra ou um número dos filtros mudar,
/// e o catálogo mede tudo de novo. Subiu para 2 com a recusa da numeração (LP10):
/// os resumos de antes não têm essa recusa e não podem valer mais. Subiu para 3
/// com os níveis em que a música serve (`servedLevels`): o filtro 3 não é
/// monotônico (o "menor" serve no M2 e não no M3), e o resumo de antes não os tem. Subiu para 4
/// e 5 (09/11/2026) com a melodia e o baixo como a nota mais alta e a mais baixa
/// de cada momento: acorde e duas vozes deixaram de recusar. Subiu para 6
/// (09/11/2026) com o título da música (`MusicSummary.title`): o resumo de antes
/// não o tem e a lista mostrava só o nome do arquivo (`001`). Subiu para 7
/// (LP23.1) com os itens que a melodia pede (`demands`) e as raras (`rares`, o
/// corte): o resumo de antes não os tem. Subiu para 8 (LP23.2) com o filtro 1 que
/// só recusa o corte e o nível livre (`kMusicFreeLevel`) em `servedLevels`. Subiu
/// para 9 (LP23.2c) com a falta de cifras: deixou de ser recusa do filtro 1 e
/// virou o motivo de a camada do baixo ficar fechada (`bassBlock`). Subiu para 10
/// (LP23.7) com a densidade da melodia (`notesPerSecond`, a `notas_s`): o começo
/// do andamento de cada música sai dela. Subiu para 11 (LP23, decisões A e B) com
/// a melodia toda na parte do aluno no nível livre (o veredito de antes não a
/// tem) e a apojatura e o ornamento fora do filtro 1 (`figures` saiu). Subiu para 12
/// (LP23.9a) com os itens do baixo (`bassDemands`): o resumo de antes não os tem, e
/// a camada do baixo pede a conta deles. Subiu para 13 (LP23.9b) com os itens da
/// quinta (`fifthDemands`), pelo mesmo motivo. Subiu para 14: o MEI derivado não
/// leva mais a introdução (os ids e a numeração da rodada mudam). Subiu para 15
/// (LP24.4) com o acompanhamento escrito (`hasWrittenAccompaniment`, o que diz se
/// a camada de todas as notas usa o original ou a mão esquerda gerada pelas
/// cifras) e com a pauta de fá que o MEI derivado ganha quando o original tem uma
/// pauta só: o resumo de antes não tem o campo, e a música de uma pauta com
/// cifras deixa de ter o baixo fechado. Subiu para 16 (25/12/2026) sem o corte, sem a
/// recusa da música sem baixo e com o nível livre que aceita todo trecho com nota do
/// aluno: o resumo de antes ainda traz as recusas.
const kMusicMeterVersion = 16;

/// Uma linha que pode ser a melodia ou o baixo (para o aluno escolher).
class MusicLineInfo {
  const MusicLineInfo({
    required this.staff,
    required this.layer,
    required this.attacks,
    required this.lowMidi,
    required this.highMidi,
  });

  /// 1 = pauta de sol, 2 = pauta de fá.
  final int staff;

  /// O n da `<layer>` (voz) dentro da pauta.
  final int layer;

  /// Quantos ataques a linha tem.
  final int attacks;

  /// A nota mais grave e a mais aguda da linha, em MIDI (já transposta).
  final int lowMidi;
  final int highMidi;

  Map<String, Object?> toJson() => {
    's': staff,
    'l': layer,
    'a': attacks,
    'lo': lowMidi,
    'hi': highMidi,
  };

  factory MusicLineInfo.fromJson(Map<String, Object?> json) => MusicLineInfo(
    staff: json['s'] as int,
    layer: json['l'] as int,
    attacks: json['a'] as int,
    lowMidi: json['lo'] as int,
    highMidi: json['hi'] as int,
  );
}

/// Uma recusa do filtro 1: o nome da regra ([MusicRule.name]) e o que a
/// partitura tem, em português.
typedef MusicRejectionInfo = ({String rule, String detail});

/// O que o catálogo guarda de uma música (ver o arquivo).
class MusicSummary {
  const MusicSummary({
    required this.hash,
    required this.name,
    this.title,
    required this.version,
    this.error,
    required this.transpose,
    required this.tonicPc,
    required this.minor,
    required this.meters,
    required this.measures,
    required this.rejections,
    required this.sectionLevels,
    this.firstLevel,
    this.wholeLevel,
    required this.servedLevels,
    required this.lacks,
    required this.lines,
    this.rares = const [],
    this.demands = const [],
    this.bassDemands = const [],
    this.fifthDemands = const [],
    this.bassBlock,
    this.notesPerSecond,
    this.hasWrittenAccompaniment = false,
  });

  /// O resumo de uma música que falhou (o Verovio ou o leitor): todas as listas
  /// vazias e `passes` falso. O catálogo mede de novo, a cada abertura, o
  /// resumo de erro (o erro pode ter sido do leitor, não do arquivo).
  factory MusicSummary.error(String name, String hash, String message) =>
      MusicSummary(
        hash: hash,
        name: name,
        version: kMusicMeterVersion,
        error: message,
        transpose: '0',
        tonicPc: 0,
        minor: false,
        meters: const [],
        measures: 0,
        rejections: const [],
        sectionLevels: const [],
        servedLevels: const [],
        lacks: const {},
        lines: const [],
      );

  /// O resumo do conteúdo (`musicHash`).
  final String hash;

  /// O nome do arquivo na coleção (muda com o arquivo; o [hash] fica).
  final String name;

  /// O título da música como o Verovio o leu da partitura (`null` se a partitura
  /// não tem título, ou se o aparelho não lê o MEI): a tela o mostra no lugar do
  /// nome do arquivo.
  final String? title;

  /// A [kMusicMeterVersion] de quando mediu.
  final int version;

  /// O Verovio ou o leitor falhou; as outras medidas não valem.
  final String? error;

  /// A transposição (`MusicTransposition.verovio`, o valor da opção `transpose`).
  final String transpose;

  /// O tom do original (`MusicKey.tonicPc`) e o modo.
  final int tonicPc;
  final bool minor;

  /// As fórmulas de compasso da música.
  final List<String> meters;

  /// Quantos compassos a música tem, sem a introdução.
  final int measures;

  /// As recusas do filtro 1; vazio quando a música passa.
  final List<MusicRejectionInfo> rejections;

  /// O `firstLevel` de cada trecho, na ordem da música (null: nenhum nível).
  final List<int?> sectionLevels;

  /// O menor nível em que algum trecho serve, e o menor em que todos servem.
  final int? firstLevel;
  final int? wholeLevel;

  /// Os níveis (1 a 5, e o livre, `kMusicFreeLevel`) em que algum trecho serve, na
  /// ordem. Não é um intervalo a partir de [firstLevel]: o filtro 3 não é
  /// monotônico (o "menor" serve no M2 e falta o final no M3). É o mesmo critério
  /// de `MusicSongPlan.sectionsFor`.
  final List<int> servedLevels;

  /// Nível → os nomes dos `MusicLack` dos trechos que não servem nele (sem
  /// repetir). Só traz os níveis em que algum trecho falha.
  final Map<int, List<String>> lacks;

  /// As linhas (pauta, voz) com ataque, da peça já transposta.
  final List<MusicLineInfo> lines;

  /// As dificuldades raras da música (LP23); vazio se não tem nenhuma.
  final List<MusicRareFound> rares;

  /// Os itens que a melodia pede (LP23.1), sem os ids do Verovio (que só valem na
  /// carga em que a música foi lida).
  final List<MusicDemand> demands;

  /// Os itens que o baixo pede (LP23.9a), sem os ids. Vazio sem baixo gerado
  /// (`bassBlock`).
  final List<MusicDemand> bassDemands;

  /// Os itens que a quinta pede (LP23.9b), sem os ids. Vazio sem baixo gerado
  /// (`bassBlock`), e sem os que o baixo já pede (`musicFifthDemandsOf`).
  final List<MusicDemand> fifthDemands;

  /// Por que a camada do baixo fica fechada (LP23.2c), ou `null` se não fica
  /// fechada por isso. Sem cifra a música não tem baixo gerado: a melodia serve
  /// (o original, com a esquerda do app), e o treino do baixo espera o LP23.9.
  /// Não é recusa: a música passa.
  final String? bassBlock;

  /// A densidade da melodia, em ataques por segundo no andamento escrito (a
  /// `notas_s`, o maior trecho de [kMusicSpeedWindowMeasures] compassos); `null`
  /// quando não foi medida (resumo de antes, ou sem leitura). LP23.7: é dela que
  /// sai o andamento de começo da música.
  final double? notesPerSecond;

  /// O original tem acompanhamento escrito: alguma nota na pauta de fá, vista
  /// pela `MusicPiece` da leitura do arquivo original (LP24.4,
  /// `musicHasWrittenAccompaniment`). Com ele, as camadas de todas as notas
  /// tocam o original; sem ele, a mão esquerda gerada pelas cifras.
  final bool hasWrittenAccompaniment;

  /// A música passa no filtro 1 e não deu erro.
  bool get passes => error == null && rejections.isEmpty;

  /// O resumo com mais uma recusa (a da numeração, LP10): a música não passa e
  /// o motivo fica para a tela. Refaz o resumo pelo JSON (como o catálogo ao
  /// trocar o nome), para não repetir os campos.
  MusicSummary withRejection(MusicRejectionInfo rejection) =>
      MusicSummary.fromJson({
        ...toJson(),
        'rj': [
          for (final r in [...rejections, rejection])
            {'r': r.rule, 'd': r.detail},
        ],
      });

  /// O resumo com a camada do baixo fechada pelo [reason] (LP23.2c). A música
  /// continua passando: só o baixo fica para depois, e sem baixo não há itens dele.
  MusicSummary withBassBlock(String reason) => MusicSummary.fromJson({
    ...toJson(),
    'bb': reason,
    'bd': const [],
    'fd': const [],
  });

  /// A música serve no [level]: passa no filtro 1 e algum trecho serve nele
  /// (o mesmo que o plano tem para o nível, `MusicSongPlan.sectionsFor`). Sem
  /// esse trecho a rodada não tem onde tocar, então a música não é candidata.
  bool servesAt(int level) => passes && servedLevels.contains(level);

  Map<String, Object?> toJson() => {
    'h': hash,
    'n': name,
    if (title != null) 'ti': title,
    'v': version,
    if (error != null) 'e': error,
    't': transpose,
    'tp': tonicPc,
    'mi': minor,
    'me': meters,
    'ms': measures,
    'rj': [
      for (final r in rejections) {'r': r.rule, 'd': r.detail},
    ],
    'sl': sectionLevels,
    if (firstLevel != null) 'fl': firstLevel,
    if (wholeLevel != null) 'wl': wholeLevel,
    'sv': servedLevels,
    'lk': {for (final entry in lacks.entries) '${entry.key}': entry.value},
    'ln': [for (final line in lines) line.toJson()],
    'ra': [
      for (final r in rares) {'r': r.rare.name, 'd': r.detail},
    ],
    if (bassBlock != null) 'bb': bassBlock,
    if (notesPerSecond != null) 'nps': notesPerSecond,
    if (hasWrittenAccompaniment) 'wa': true,
    'dm': _demandsJson(demands),
    'bd': _demandsJson(bassDemands),
    'fd': _demandsJson(fifthDemands),
  };

  /// Lê o JSON de [toJson]. Sem `v` (ou com outra versão) não falha: quem
  /// guarda o catálogo vê a versão e mede de novo.
  factory MusicSummary.fromJson(Map<String, Object?> json) {
    final rejections = <MusicRejectionInfo>[
      for (final r in json['rj'] as List<Object?>)
        (
          rule: (r as Map<String, Object?>)['r'] as String,
          detail: r['d'] as String,
        ),
    ];
    final lacks = <int, List<String>>{
      for (final entry
          in ((json['lk'] as Map<String, Object?>?) ?? const {}).entries)
        int.parse(entry.key): [for (final n in entry.value as List) '$n'],
    };
    return MusicSummary(
      hash: json['h'] as String,
      name: json['n'] as String,
      title: json['ti'] as String?,
      version: json['v'] is int ? json['v'] as int : 0,
      error: json['e'] as String?,
      transpose: json['t'] as String,
      tonicPc: json['tp'] as int,
      minor: json['mi'] as bool,
      meters: [for (final m in json['me'] as List) '$m'],
      measures: json['ms'] as int,
      rejections: rejections,
      sectionLevels: [
        for (final level in json['sl'] as List<Object?>)
          level is int ? level : null,
      ],
      firstLevel: json['fl'] as int?,
      wholeLevel: json['wl'] as int?,
      servedLevels: [
        for (final level in (json['sv'] as List<Object?>?) ?? const [])
          level! as int,
      ],
      lacks: lacks,
      lines: [
        for (final line in json['ln'] as List<Object?>)
          MusicLineInfo.fromJson(line as Map<String, Object?>),
      ],
      rares: [
        for (final raw in (json['ra'] as List<Object?>?) ?? const [])
          _rareOf(raw! as Map<String, Object?>),
      ],
      bassBlock: json['bb'] as String?,
      notesPerSecond: (json['nps'] as num?)?.toDouble(),
      hasWrittenAccompaniment: json['wa'] == true,
      demands: _demandsOf(json['dm']),
      bassDemands: _demandsOf(json['bd']),
      fifthDemands: _demandsOf(json['fd']),
    );
  }
}

/// Os itens de um resumo no JSON (sem os ids do Verovio, que não são guardados).
List<Map<String, Object?>> _demandsJson(List<MusicDemand> demands) => [
  for (final d in demands)
    {
      'k': d.kind.name,
      'y': d.key,
      'l': d.label,
      'm': d.measures,
      if (d.train) 't': true,
      if (d.distance != 0) 'g': d.distance,
    },
];

/// A recusa de uma música cuja numeração não liga (LP10). `casas` é a música com
/// casas de 1.ª e 2.ª passagem, que ainda não se numera (decisão do autor: nada
/// de numerar pelo vizinho nem de tocar a casa à parte).
MusicRejectionInfo musicNumberingRejection(MusicNumberingRefusal refusal) =>
    switch (refusal) {
      MusicNumberingRefusal.casas => (
        rule: 'casas',
        detail: 'tem casas de 1.ª e 2.ª passagem; ainda não dá para numerar',
      ),
      MusicNumberingRefusal.salto => (
        rule: 'numeracao',
        detail: 'a numeração dos compassos não liga; ainda não dá para numerar',
      ),
    };

/// O motivo de a camada do baixo ficar fechada numa música sem baixo gerado: sem
/// cifra, ou lida onde o retrato não traz o MEI e o `music.json` (LM16). LP23.2c:
/// não recusa a música, só fecha o baixo (`MusicSummary.bassBlock`).
const String musicNoBassBlock =
    'sem cifras para gerar o baixo (ou este aparelho ainda não as lê)';

/// A transposição de uma música a partir da leitura original do Verovio: a
/// mesma conta de [musicSummaryOf] (tom, medida das partes, `musicTranspositionOf`).
MusicTransposition musicTranspositionOfMusic(
  MusicVerovio original, {
  MusicPartChoice choice = const MusicPartChoice(),
}) {
  final read = readMusic(original);
  return _transpositionOf(read.piece, choice).transposition;
}

/// O resumo a partir das duas leituras do Verovio: a original ([original], sem
/// transpor, para o tom) e a transposta ([transposed], para medir). A
/// transposição é a de [musicTranspositionOfMusic] sobre [original].
// Cinco parâmetros de propósito (o contrato do LP08, LP00): um objeto só para
// eles mudaria a assinatura que o catálogo e os testes usam.
// ignore: number-of-parameters
MusicSummary musicSummaryOf({
  required String name,
  required String hash,
  required MusicVerovio original,
  required MusicVerovio transposed,
  MusicPartChoice choice = const MusicPartChoice(),
  String? title,
}) {
  final origin = readMusic(original);
  final tone = _transpositionOf(origin.piece, choice);
  final read = readMusic(transposed);
  final measurement = musicMeasure(read.piece, read.times, choice: choice);
  final parts = musicParts(read.piece, choice: choice);
  return MusicSummary(
    hash: hash,
    name: name,
    title: title,
    version: kMusicMeterVersion,
    transpose: tone.transposition.verovio,
    tonicPc: tone.key.tonicPc,
    minor: tone.key.minor,
    meters: read.piece.meters,
    measures: read.piece.measures.length,
    rejections: [
      for (final rejection in measurement.filter1)
        (rule: rejection.rule.name, detail: rejection.detail),
    ],
    sectionLevels: [
      for (final section in measurement.sections) section.firstLevel,
    ],
    firstLevel: measurement.firstLevel,
    wholeLevel: measurement.wholeLevel,
    servedLevels: _servedLevelsOf(measurement),
    lacks: _lacksOf(measurement),
    lines: _linesOf(read.piece),
    rares: musicRaresOf(read.piece, parts, measurement.key, read.times),
    demands: _withoutIds(musicDemandsOf(read.piece, parts, measurement.key)),
    bassDemands: _withoutIds(
      musicBassDemandsOf(read.piece, parts, measurement.key),
    ),
    fifthDemands: _withoutIds(
      musicFifthDemandsOf(read.piece, parts, measurement.key),
    ),
    notesPerSecond: musicMelodySpeed(read.piece, parts, read.times).perSecond,
    hasWrittenAccompaniment: musicHasWrittenAccompaniment(origin.piece),
  );
}

/// Os itens sem os ids do Verovio (o resumo os guarda assim).
List<MusicDemand> _withoutIds(Iterable<MusicDemand> demands) => [
  for (final demand in demands) demand.withoutIds(),
];

/// O tom e a transposição de uma peça já lida (a conta de LM05).
({MusicKey key, MusicTransposition transposition}) _transpositionOf(
  MusicPiece piece,
  MusicPartChoice choice,
) {
  final parts = musicParts(piece, choice: choice);
  final key = musicKeyOf(piece, parts);
  return (key: key, transposition: musicTranspositionOf(key, parts));
}

/// Os níveis em que algum trecho serve (ver `MusicSummary.servedLevels`).
List<int> _servedLevelsOf(MusicMeasurement measurement) => [
  for (var level = 1; level <= kMusicFreeLevel; level++)
    if (measurement.sections.any(
      (section) => section.byLevel[level]?.passed ?? false,
    ))
      level,
];

/// Os nomes das faltas de cada nível, dos trechos que não servem nele.
Map<int, List<String>> _lacksOf(MusicMeasurement measurement) {
  final lacks = <int, List<String>>{};
  for (var level = 1; level <= kMusicFreeLevel; level++) {
    final names = <String>[];
    for (final section in measurement.sections) {
      final filter3 = section.byLevel[level];
      if (filter3 == null || filter3.passed) continue;
      for (final shortfall in filter3.shortfalls) {
        if (!names.contains(shortfall.lack.name)) {
          names.add(shortfall.lack.name);
        }
      }
    }
    if (names.isNotEmpty) lacks[level] = names;
  }
  return lacks;
}

/// As linhas (pauta, voz) com ataque da peça, na ordem de pauta e voz. Os
/// ataques vêm das notas da peça (sem a introdução), com a altura MIDI.
List<MusicLineInfo> _linesOf(MusicPiece piece) {
  final midis = <(int, int), List<int>>{};
  for (final note in piece.notes) {
    if (!note.attack) continue;
    final midi = note.midi;
    if (midi == null) continue;
    midis.putIfAbsent((note.staff, note.layer), () => []).add(midi);
  }
  final keys = midis.keys.toList()
    ..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return [
    for (final key in keys)
      MusicLineInfo(
        staff: key.$1,
        layer: key.$2,
        attacks: midis[key]!.length,
        lowMidi: midis[key]!.reduce((a, b) => a < b ? a : b),
        highMidi: midis[key]!.reduce((a, b) => a > b ? a : b),
      ),
  ];
}

/// Uma rara do resumo (o nome da categoria e o motivo).
MusicRareFound _rareOf(Map<String, Object?> json) => MusicRareFound(
  MusicRare.values.byName(json['r'] as String),
  json['d'] as String,
);

/// Os itens de um resumo (`dm` da melodia, `bd` do baixo); sem a lista, nenhum.
List<MusicDemand> _demandsOf(Object? raw) => [
  for (final item in (raw as List<Object?>?) ?? const [])
    _demandOf(item! as Map<String, Object?>),
];

/// Um item do resumo, sem ids (quem o lê não tem a carga do Verovio).
MusicDemand _demandOf(Map<String, Object?> json) => MusicDemand(
  kind: MusicDemandKind.values.byName(json['k'] as String),
  key: json['y'] as String,
  label: json['l'] as String,
  measures: [for (final m in json['m'] as List) m as int],
  train: json['t'] as bool? ?? false,
  distance: json['g'] as int? ?? 0,
);

/// O título da música no MEI que o Verovio exportou (`getMEI`): o `<title>` do
/// `titleStmt`, que o Verovio monta do `movement-title`, do `work-title` ou do
/// título escrito na página. É o cabeçalho que ele devolve, não a leitura do
/// MusicXML do aluno. `null` sem MEI, sem título ou com o título vazio.
String? musicTitleOfMei(String? mei) {
  if (mei == null) return null;
  try {
    final head = XmlDocument.parse(mei)
        .findAllElements('titleStmt')
        .firstOrNull;
    final text = head?.getElement('title')?.innerText;
    final title = text?.replaceAll(RegExp(r'\s+'), ' ').trim();
    return title == null || title.isEmpty ? null : title;
  } on XmlException {
    return null;
  }
}
