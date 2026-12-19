// Os limites do medidor (T18, LM00). Dart puro, sem Flutter.
// Todo número de limite fica aqui, com o comentário do porquê; o LM14 (a
// passada nos hinos) é quem os ajusta.

/// Tolerância das comparações de tempo, em semínimas: o `onset` do leitor e o
/// `qstamp` do timemap são exatos até aqui.
const double kMusicTimeTolerance = 1e-6;

/// A altura (MIDI) que a mediana da melodia procura depois da transposição: sol4
/// (67), a referência da posição de começo do aluno (LM05). A oitava escolhida
/// é a que põe a mediana o mais perto dela.
const int kMusicMelodyCentreMidi = 67;

/// De quantos compassos seguidos é a janela da velocidade (a maior densidade
/// conta nessa janela). Primeira versão; o LM14 confere. O filtro 1 já não
/// recusa a velocidade (LP23.2): a medida fica para o corte (`kMusicRareNotesPerSecond`)
/// e para o relatório.
const int kMusicSpeedWindowMeasures = 2;

/// O tamanho de um trecho, em compassos (LM08, decisão 13 do T18: "8 a 16
/// compassos"). A música que cabe em [kMusicSectionMax] fica inteira.
/// Primeira versão; o LM14 confere.
const int kMusicSectionMin = 8;
const int kMusicSectionMax = 16;

/// Quanto dura, em semínimas, a nota longa que fecha uma frase (LM08, decisão 5
/// do LM00: "mínima ou maior"). A mínima vale 2.
const double kMusicPhraseLongNote = 2;

/// Quantos graus diatônicos seguidos cabem debaixo da mão: a posição de cinco
/// dedos é uma janela de 5 teclas brancas (LM09, decisão 6 do LM00). A janela
/// vai de [low] a `low + kMusicHandWindow - 1`.
const int kMusicHandWindow = 5;

/// A posição de uma linha sem nota com ataque no trecho: o dó central (dó4, grau
/// 28). Só para a medida não ser nula (LM09).
const int kMusicHandEmptyLow = 28;

/// A figura (o `dur` do MEI) da semínima: a unidade das fórmulas de compasso
/// ("3/4" tem 3 semínimas; "6/8" tem 6 colcheias, que são 3).
const int kMusicQuarterDur = 4;

/// As figuras (o `dur` do MEI) que o aluno toca **na direita** em cada nível
/// (filtro 2, LM10, revisto no LM16): M1 e M2 só a semínima; M3 também a mínima e
/// a semibreve; M4 igual; M5 ainda a colcheia. Quem não está na lista não entra
/// (o app toca).
const Map<int, Set<int>> kMusicFiguresByLevel = {
  1: {4},
  2: {4},
  3: {1, 2, 4},
  4: {1, 2, 4},
  5: {1, 2, 4, 8},
};

/// O primeiro nível em que a esquerda do aluno toca a quinta do acorde com o baixo
/// (M3, LM16); antes (M2) é só a nota de baixo, e no M1 a esquerda é do app.
const int kMusicFifthFromLevel = 3;

/// O primeiro nível com ligadura de valor (M4): a nota que abre uma ligadura
/// só é do aluno a partir dele.
const int kMusicTieLevel = 4;

/// O primeiro nível com ponto de aumento (M5), e quantos pontos a figura pode
/// ter nele (um só).
const int kMusicDotLevel = 5;
const int kMusicMaxDots = 1;

/// Ataques seguidos que fazem um trecho do aluno (filtro 3, T18: "pelo menos 3
/// notas seguidas"). Um compasso inteiro também conta (LM11).
const kMusicRunMinNotes = 3;

/// Até que nível as mãos do aluno se alternam: nenhum (LM16: o M1 é só a
/// direita e, do M2 em diante, as duas mãos tocam juntas).
const kMusicAlternateUntilLevel = 0;

/// O primeiro nível em que a esquerda é do aluno (M2, LM16): o baixo gerado pelas
/// cifras, uma nota por compasso. No M1 a esquerda é toda do app.
const int kMusicLeftHandFromLevel = 2;

/// O primeiro nível em que o aluno precisa tocar o fim da melodia (M3): antes,
/// a nota final longa (mínima ou semibreve) fica com o app.
const int kMusicEndingFromLevel = 3;

/// Até que nível a pausa corta o trecho do aluno; do M4 em diante ela fica
/// dentro dele (T18, filtro 3). Primeira versão; o LM14 confere.
const kMusicRestCutUntilLevel = 3;

/// O maior salto, em graus diatônicos, entre dois ataques seguidos de um trecho:
/// uma terça (2). Um salto maior começa outro trecho (T18, filtro 3).
const int kMusicRunMaxLeap = 2;

/// A batida, em semínimas: a entrada do trecho tem de cair numa batida (nas
/// fórmulas x/4, a semínima é o tempo; LM11).
const double kMusicBeat = 1;

/// Trechos do aluno (sem contar a tônica final) num trecho da música (filtro 3,
/// LM12; T18: "pelo menos 2 trechos").
const int kMusicMinRuns = 2;

/// A fração mínima dos ataques da melodia que é do aluno (filtro 3, T18: "uns
/// 20 a 25%"). Primeira versão; o LM14 confere.
const double kMusicMinShare = 0.20;

/// Com um trecho do aluno só, ele vale se cobre esta fração da melodia (a
/// música que, do M3 em diante, vira um trecho único e longo). Primeira versão;
/// o LM14 confere.
const double kMusicMinShareSingleRun = 0.5;

/// Compassos seguidos sem o aluno tocar (filtro 3, T18: "no máximo 4"). Primeira
/// versão; o LM14 confere.
const int kMusicMaxWaitMeasures = 4;

/// Quantos níveis M o filtro 2 tem (M1 a M5, LM00 e T18, decisão 2). Os M são a
/// escada da tela (o "M2" do cartão) e a numeração do CSV; a música já não é
/// filtrada por eles (LP23.2): quem a filtra é o nível livre, [kMusicFreeLevel].
const int kMusicLevels = 5;

/// O nível livre (LP23.2, decisão 1 do LP23: a escolha é livre): aceita toda figura,
/// ponto e ligadura de valor, e a melodia toda com a mão direita. O aluno toca a
/// camada da melodia (a esquerda é do app); o baixo e a quinta entram em camadas
/// depois (LP23.9). Serve o filtro 2, o filtro 3 e as etapas.
const int kMusicFreeLevel = kMusicLevels + 1;

// --- LP23.1: o que a música pede (`music_demands.dart`) e o corte ---

/// A figura (o `dur` do MEI) que todo aluno sabe ler: a semínima, sem ponto e
/// sem quiáltera (LP23: "para quem só sabe semínima em 4/4"). Qualquer outra
/// figura da melodia é um item a aprender.
const int kMusicBaselineDur = 4;

/// A fórmula que todo aluno sabe ler (LP23). Qualquer outra é um item.
const String kMusicBaselineMeter = '4/4';

/// Graus diatônicos entre dois ataques seguidos que fazem um salto: uma sexta
/// (5 graus, dó4 a lá4). Salto menor não é item (LP23.1, "sexta ou mais").
const int kMusicLeapDegrees = 5;

/// Quantas trocas de posição de uma camada viram treino, as maiores (LP23,
/// decisão 8). Toda troca que vem junto com um salto também vira treino.
const int kMusicPositionTrainCount = 3;

/// Quantas dificuldades raras (o corte, LP23) tiram a música de alcance: duas ou
/// mais. Uma rara conta uma vez, mesmo que tenha mais de um motivo (a mudança de
/// armadura e as notas alteradas são uma só, o cromatismo).
const int kMusicRaresOutOfReach = 2;

/// Notas alteradas diferentes (fora da armadura) que a música pode ter antes de
/// o cromatismo virar rara: mais de 3 (LP23, tabela das raras).
const int kMusicRareAlteredNotes = 3;

/// As fórmulas que a rara "fórmula" aceita: 2/4, 3/4, 4/4, 6/8, 2/2 e 6/4. Fora
/// delas, e em qualquer troca de fórmula, a fórmula é rara.
const Set<String> kMusicRareMeters = {'2/4', '3/4', '4/4', '6/8', '2/2', '6/4'};

/// A figura (o `dur`) da fusa: a melodia com fusa é rara, como a quiáltera.
const int kMusicRareFusaDur = 32;

/// Ataques da melodia por segundo, no andamento escrito, a partir dos quais a
/// velocidade é rara ("mais de 3 notas/s"; a medida `notas_s` do CSV).
const double kMusicRareNotesPerSecond = 3;

/// A extensão da melodia, em graus diatônicos (contados como o `musicMelodyRange`),
/// a partir da qual é rara: mais de 14.
const int kMusicRareRangeDegrees = 14;

/// O andamento escrito: o teto do andamento de uma música (a prévia "Ouvir" toca nele).
const double kMusicSpeedCeiling = 1.0;
