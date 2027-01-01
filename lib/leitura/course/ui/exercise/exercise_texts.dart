// BL30a — os textos e as legendas puras da tela do exercício
// (`exercise_screen.dart`): o que o aluno lê quando a rodada não monta, a
// legenda da rodada, a linha do passe e a linha dos tons. Dart puro, sem widget
// e sem estado: quem chama lê o que precisa e passa aqui.

import 'package:zywny_comum/leitura/course/exercise/score_round.dart';

import 'package:zywny_comum/leitura/course/exercise/pass_check.dart';

import '../exercise_source.dart';

/// O que o aluno lê quando a rodada não monta por um erro que ninguém previu.
/// O erro de verdade vai para o log ("Reportar bug").
const kRoundFailedText =
    'Não deu para montar este exercício. Use "Reportar bug", nas '
    'configurações, para enviar o que aconteceu.';

/// O som da rodada não abre (o motor não sobe).
const kNoSoundText = 'Não deu para abrir o som.';

/// Um tipo de rodada que a tela não sabe mostrar.
const kUnknownRoundText = 'Tipo de exercício desconhecido.';

/// Sem teclado, o play pede o teclado: o aviso e o botão que abre o seletor.
const kConnectKeyboardText = 'Conecte o teclado para tocar.';
const kConnectKeyboardLabel = 'Conectar';

/// O veredito do passe em uma linha ("Exercício passado · 2 de 3 rodadas
/// seguidas"). `null` sem veredito.
String? linhaDoPasse(PassVerdict? verdict) {
  if (verdict == null) return null;
  return verdict.exercisePassed
      ? 'Exercício passado · ${verdict.reason}'
      : verdict.reason;
}

/// A legenda da barra: "rodada 2", e, numa rodada transposta (EX05), o tom
/// antes: "Em Sol maior · rodada 2 de 4". [ladder] é a escada de andamento
/// (EX22), que aparece sem o tom; [planejadas] são as rodadas do passe.
String legendaDaRodada({
  required int rodada,
  required String? ladder,
  required String? tom,
  required int? planejadas,
}) {
  if (tom == null) {
    return ladder == null ? 'rodada $rodada' : 'rodada $rodada · $ladder';
  }
  return 'Em $tom · rodada $rodada'
      '${planejadas == null ? '' : ' de $planejadas'}';
}

/// O resumo dos tons do exercício (EX05), com uma parte por rodada transposta:
/// "Dó ✓ · Sol ✓ · Ré 82%" (✓ quando a rodada passou). `null` sem tons.
String? linhaDosTons(List<RoundResult> history, ExerciseSource source) {
  final parts = [
    for (final round in history)
      if (round.key case final key?)
        '${key.split(' ').first} '
            '${source.verdict([round]).roundPassed ? '✓' : '${round.percent}%'}',
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}
