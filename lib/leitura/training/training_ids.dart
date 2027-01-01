// Os ids de treino (`trainingId` das fontes): o que vai ao relatório da rodada
// (`ExerciseRoundReport.treino`) e ao registro de tempo (`TrainingSession.treino`).
// A rotina (TC05, `lib/rotina/`) confere a rodada pelo mesmo id, então ele fica
// num arquivo puro, que as fontes e a rotina importam. Mudar um valor muda os
// registros já gravados: não mude.

/// A leitura (a escada de passos, `1a` a `100d`).
const kTreinoLeitura = 'leitura';

/// O nivelamento (T14): a leitura, sem gravar nada.
const kTreinoNivelamento = 'nivelamento';

/// O "só ouvido" (perguntas de ouvido).
const kTreinoSoOuvido = 'so-ouvido';

/// Os acordes pela cifra.
const kTreinoAcordes = 'acordes';

/// Os acordes de ouvido (AC00 e o treino "Acordes de ouvido").
const kTreinoAcordesDeOuvido = 'acordes-de-ouvido';

/// "Montar acordes": contar, decorar os maiores e transformar.
const kTreinoMontarAcordes = 'montar-acordes';

/// O Hanon (H01).
const kTreinoHanon = 'hanon';

/// As escalas (ES00).
const kTreinoEscalas = 'escalas';

/// "Notas na pauta" (TI).
const kTreinoNotasNaPauta = 'notas-na-pauta';

/// "Achar a tecla" (TI).
const kTreinoAcharATecla = 'achar-a-tecla';

/// O Eco (EC00).
const kTreinoEco = 'eco';

/// A trilha integrada (T17).
const kTreinoTrilhaIntegrada = 'trilha-integrada';

/// A leitura pela música (T18, a coleção do aprendizado).
const kTreinoLeituraPelaMusica = 'leitura-pela-musica';

/// "Tocar pela cifra" (AC00).
const kTreinoTocarPelaCifra = 'tocar-pela-cifra';

/// Os itens da rotina do professor (TC05): a partitura enviada, o bloco
/// `zywny-exercise`. Não é um treino do catálogo; é o id com que o app do aluno
/// registra essas rodadas.
const kTreinoDaRotina = 'rotina';
