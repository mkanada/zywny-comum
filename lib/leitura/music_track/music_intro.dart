// A explicação da primeira vez (T18, "Leitura pela música"): ao entrar num tipo de
// treino ou numa figura musical que nunca viu, o aluno lê uma explicação curta com
// um exemplo na pauta (que ele pode ouvir). Dart puro, sem Flutter: aqui só estão
// os textos e os exemplos (em ABC, que o app já desenha nas lições); a tela está em
// `music_intro_dialog.dart` e o "já vi" em `music_intro_store.dart`.
//
// Decisões:
// - **uma explicação por assunto, uma vez só**: a chave do assunto é o que o
//   registro guarda. Cada assunto (a camada, as etapas, a volta na hora) tem chave
//   fixa (`kMusicIntro…`), e a explicação da camada vale para qualquer música;
// - o exemplo é só para ver e ouvir: não é lido de volta (a regra do Verovio vale
//   para MusicXML e MEI que o aluno traz, não para o ABC que o app escreve).
// - LP24.7: a trilha tem as camadas (`MusicItemLayer`) de todas as notas (`all`) e
//   no tom original (`original`), as etapas e a volta na hora. Cada um tem a sua
//   chave; `musicItemIntroKeys` diz o que uma etapa pede.
// - LP24.8: saíram as explicações dos treinos que a trilha retirou (ache a nota,
//   ritmo, nota alterada, troca de posição, salto) e as de figura, ligadura, pausa
//   e fórmula (`musicIntroOfDemand`, que pedia os treinos de ritmo).
import 'music_item.dart';

/// Os assuntos fixos da trilha (camadas, etapas e volta na hora), as chaves do
/// registro.
const kMusicIntroSong = 'a-musica';
const kMusicIntroBass = 'camada-baixo';
const kMusicIntroFifth = 'camada-quinta';

/// Os assuntos da trilha de hoje (LP24.7): as camadas de todas as notas e no tom
/// original, as etapas e a volta na hora.
const kMusicIntroAll = 'camada-todas';
const kMusicIntroOriginal = 'camada-original';
const kMusicIntroStages = 'etapas';
const kMusicIntroRewind = 'volta-na-hora';

/// A volta na hora nas etapas de um degrau só ("só notas" e "notas e duração"):
/// o compasso repete só com as notas, sem subir degrau (ND10).
const kMusicIntroRewindOneRung = 'volta-na-hora-um-degrau';

/// A etapa "notas e duração" (ND10): a primeira vez que o aluno abre uma etapa
/// `hold`, antes da rodada.
const kMusicIntroHold = 'notas-e-duracao';

/// Uma explicação: o assunto ([key]), o título, o texto e o exemplo na pauta.
class MusicIntro {
  const MusicIntro({
    required this.key,
    required this.title,
    required this.text,
    required this.abc,
    this.bass = false,
    this.caption,
  });

  /// A chave do registro de "já vi".
  final String key;

  final String title;

  /// O texto: duas ou três frases curtas, separadas por linha em branco.
  final String text;

  /// O exemplo, em ABC completo (`X:`), pronto para o Verovio.
  final String abc;

  /// O exemplo está na clave de fá.
  final bool bass;

  /// A legenda sob a pauta.
  final String? caption;
}

/// A chave da explicação de cada camada da trilha de hoje (LP24.7).
String musicItemLayerIntroKey(MusicItemLayer layer) => switch (layer) {
  MusicItemLayer.melody => kMusicIntroSong,
  MusicItemLayer.bass => kMusicIntroBass,
  MusicItemLayer.fifth => kMusicIntroFifth,
  MusicItemLayer.all => kMusicIntroAll,
  MusicItemLayer.original => kMusicIntroOriginal,
};

/// As explicações que uma etapa [stage] da camada [layer] pede, na ordem: a da
/// camada (uma vez por camada), a das etapas, a da etapa "notas e duração" (só
/// na `hold`) e a da volta na hora. As três últimas são de uma vez só, e a volta
/// tem de aparecer antes do primeiro erro: a primeira etapa que o aluno abre as
/// mostra.
List<String> musicItemIntroKeys(MusicItemLayer layer, MusicStage stage) => [
  musicItemLayerIntroKey(layer),
  kMusicIntroStages,
  if (stage == MusicStage.hold) kMusicIntroHold,
  // Só notas e notas e duração têm um degrau: a volta delas não sobe degrau.
  if (stage == MusicStage.notes || stage == MusicStage.hold)
    kMusicIntroRewindOneRung
  else
    kMusicIntroRewind,
];

/// A explicação do assunto fixo [key] (tipo de treino ou camada), ou `null` se a
/// chave não é uma delas.
MusicIntro? musicIntroOfKey(String key) => _fixed[key];

/// ABC completo: a fórmula [time], a unidade de nota [unit] (`1/4`), a armadura de
/// dó e o [body] com a barra final.
String _abc(
  String body, {
  String time = '4/4',
  String unit = '1/4',
  bool bass = false,
}) =>
    'X:1\nT:exemplo\nM:$time\nL:$unit\nK:C clef=${bass ? 'bass' : 'treble'}\n'
    '${body.trim()} |]\n';

final Map<String, MusicIntro> _fixed = {
  kMusicIntroSong: MusicIntro(
    key: kMusicIntroSong,
    title: 'Tocar a música',
    text:
        'Você começa pela melodia, só com a mão direita: a nota mais alta de cada '
        'momento. O app toca o resto.\n\n'
        'Cada trecho tem as etapas: só notas, com a música esperando você; notas e '
        'duração, segurando cada nota; depois 50%, 75%, 90% e 100% do andamento '
        'escrito.',
    abc: _abc('E E F G | G F E D | C C D E | E3 D D2'),
    caption: 'A melodia de uma música, como a pauta mostra.',
  ),
  kMusicIntroBass: MusicIntro(
    key: kMusicIntroBass,
    title: 'A camada do baixo',
    text:
        'Esta camada soma a mão esquerda à melodia: uma nota por compasso, a nota '
        'de baixo do acorde.\n\n'
        'Ela fica na clave de fá. A melodia continua na direita: agora você toca '
        'as duas mãos.',
    abc: _abc('C,4 | F,4 | G,4 | C,4', bass: true),
    bass: true,
    caption: 'O baixo: uma nota por compasso, na clave de fá.',
  ),
  kMusicIntroFifth: MusicIntro(
    key: kMusicIntroFifth,
    title: 'A camada da quinta',
    text:
        'Esta camada soma a quinta ao baixo: a mão esquerda toca duas notas juntas '
        'em cada compasso, o baixo e a quinta do acorde.\n\n'
        'A quinta é a nota cinco graus acima do baixo; as duas soam juntas.',
    abc: _abc('[C,G,]4 | [F,C]4 | [G,D]4 | [C,G,]4', bass: true),
    bass: true,
    caption: 'Baixo e quinta, tocados juntos.',
  ),
  kMusicIntroAll: MusicIntro(
    key: kMusicIntroAll,
    title: 'Todas as notas',
    text:
        'Esta camada é a música inteira: você toca todas as notas, a melodia e o '
        'acompanhamento, cada uma na sua mão.\n\n'
        'O app não toca nada. Se a música traz o acompanhamento escrito, é ele que '
        'você toca; se não traz, a mão esquerda segue as cifras, com um acorde a '
        'cada troca de cifra.',
    abc: _abc('E E F G | G F E D'),
    caption: 'Todas as notas da pauta: nenhuma é tocada pelo app.',
  ),
  kMusicIntroOriginal: MusicIntro(
    key: kMusicIntroOriginal,
    title: 'No tom original',
    text:
        'Esta camada é igual à de todas as notas, com uma diferença: a música fica '
        'no tom em que está escrita, sem ser transposta.\n\n'
        'Nas outras camadas, a música é levada para o tom com menos acidentes. '
        'Aqui os acidentes são os da armadura que a partitura traz.',
    abc:
        'X:1\nT:exemplo\nM:4/4\nL:1/4\nK:G clef=treble\nF G A B | c d B G |]\n',
    caption: 'Em sol maior, o fá já vem sustenido pela armadura.',
  ),
  kMusicIntroStages: MusicIntro(
    key: kMusicIntroStages,
    title: 'As etapas',
    text:
        'Cada trecho da música tem seis etapas: só notas, em que a música espera '
        'você; notas e duração, em que cada nota tem de ser segurada pelo tempo '
        'dela; e 50%, 75%, 90% e 100% do andamento escrito. Você escolhe a que quer '
        'tentar, na ordem que quiser.\n\n'
        'Em notas e duração, segure cada tecla até a barrinha encher: ela enche '
        'com um pouco mais da metade do tempo que a nota dura (60%), então não '
        'precisa contar até o fim.\n\n'
        'Uma etapa fica feita com duas passadas limpas seguidas: sem nota errada, '
        'sem compasso que volte e, nas etapas com andamento, no andamento da etapa. '
        'Uma passada que não sai limpa zera a conta.',
    abc: _abc('C C G G | A A G2'),
    caption: 'O mesmo trecho, nas seis etapas.',
  ),
  kMusicIntroHold: MusicIntro(
    key: kMusicIntroHold,
    title: 'Notas e duração',
    text:
        'Agora cada nota tem um tempo. Aperte a tecla e segure: a barrinha ao lado '
        'da nota vai enchendo.\n\n'
        'Quando ela encher, a nota está feita e a música segue. Se soltar antes, a '
        'barrinha esvazia e você aperta de novo.',
    abc: _abc('C2 E2 | G4 E4 C2'),
    caption: 'Cada nota fica o tempo que ela dura.',
  ),
  kMusicIntroRewind: MusicIntro(
    key: kMusicIntroRewind,
    title: 'Volta na hora',
    text:
        'Se você erra uma nota, o compasso para e o aviso "Errou" aparece. Depois '
        'o compasso repete, começando só com as notas (a música espera você).\n\n'
        'Quando ele sai certo, o compasso sobe um degrau, com uma contagem: 50%, '
        '75%, 90% e 100%, até o andamento da etapa. Errou num degrau, volta às notas. '
        'A música só segue quando o compasso sai certo no último degrau. A passada '
        'com repetição não conta para as duas seguidas.',
    abc: _abc('C D E F | G A B c'),
    caption:
        'Errou no primeiro compasso? Ele repete, começando só com as notas.',
  ),
  kMusicIntroRewindOneRung: MusicIntro(
    key: kMusicIntroRewindOneRung,
    title: 'Volta na hora',
    text:
        'Se você erra uma nota, o compasso para e o aviso "Errou" aparece. Depois '
        'o compasso repete, começando só com as notas (a música espera você). '
        'Quando ele sai certo, a música segue. A passada com repetição não conta '
        'para as duas seguidas.',
    abc: _abc('C D E F | G A B c'),
    caption:
        'Errou no primeiro compasso? Ele repete, começando só com as notas.',
  ),
};
