// EC03 — os textos do painel do Eco, em português e sem jargão.
import 'echo_panel_state.dart';

/// O que o aluno lê antes de começar.
const kEchoIntro = 'Ouça cada trecho e toque em seguida';

/// O título quando é a vez do app.
const kEchoListen = 'Ouça';

/// O título quando um erro fez o trecho voltar ao ouça.
const kEchoListenAgain = 'Ouça de novo';

/// O título quando é a vez do aluno.
const kEchoPlay = 'Sua vez';

/// "Trecho 3 de 8" (o trecho [chunk] é de 0).
String echoChunkText(int chunk, int count) => 'Trecho ${chunk + 1} de $count';

/// O que a fileira de trechos diz de um trecho, para quem lê a tela.
String echoChunkStatusText(EchoChunkStatus status) => switch (status) {
  EchoChunkStatus.pending => 'falta',
  EchoChunkStatus.current => 'o atual',
  EchoChunkStatus.clean => 'feito de primeira',
  EchoChunkStatus.repeated => 'feito com repetição',
};
