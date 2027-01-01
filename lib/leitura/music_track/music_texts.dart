// LP15: os textos da "Minhas músicas" (T18, "Leitura pela música"): por que o
// filtro 1 recusa e a linha de cada música. Dart puro, sem Flutter; a tela da
// trilha sem música usa os mesmos textos (LP16).
//
// Decisões deste passo:
// - a recusa da numeração (LP10) tem regra que não é `MusicRule` (`casas`,
//   `numeracao`): o texto é o próprio `detail` dela, sem o nome da regra;
// - LP24.8: saíram o selo e a conta de treinos da linha (`musicSealText`,
//   `musicTreinosText`) e as opções da caixa de melodia e baixo (LP08).

import '../music_reading/music_reading.dart';
import 'music_collection.dart';

/// Por que o filtro 1 recusa, para o aluno (uma linha por regra).
String musicRuleText(MusicRule rule) => switch (rule) {
  MusicRule.voices => 'não tem melodia para ler',
};

/// A linha de uma música na lista: "Serve na trilha · 2 trechos", ou "Não serve:
/// …" (as recusas do filtro 1), "Não deu para ler o arquivo".
String musicSummaryLine(MusicSummary s) {
  if (s.error != null) return 'Não deu para ler o arquivo';
  if (s.rejections.isNotEmpty) return 'Não serve: ${musicRefusalText(s)}';
  final sections = s.sectionLevels.length;
  final trechos = sections > 1 ? ' · $sections trechos' : '';
  return 'Serve na trilha$trechos';
}

/// Por que o filtro 1 recusa a música [s], em uma linha: as recusas separadas por
/// "; " (vazio se ela passa).
String musicRefusalText(MusicSummary s) =>
    [for (final rejection in s.rejections) _rejectionText(rejection)]
        .join('; ');

/// Uma recusa do resumo: a regra conhecida vira o texto da regra com o detalhe entre
/// parênteses; a da numeração (fora de `MusicRule`) é só o detalhe.
String _rejectionText(MusicRejectionInfo rejection) {
  final rule = _ruleNamed(rejection.rule);
  if (rule == null) return rejection.detail;
  return '${musicRuleText(rule)} (${rejection.detail})';
}

MusicRule? _ruleNamed(String name) {
  for (final rule in MusicRule.values) {
    if (rule.name == name) return rule;
  }
  return null;
}

/// O nome da música na lista: o título da partitura (lido pelo Verovio) e, sem
/// ele, o nome do arquivo sem a extensão.
String musicTitleOf(MusicSummary s) =>
    s.title ?? MusicEntry(name: s.name, hash: s.hash).title;

/// O título no bloco do curso (`zywny-exercise`): o `:` quebra o YAML do bloco,
/// então sai como `·`. Todo treino da música usa esta troca (LP23.6).
String musicCourseTitle(String title) => title.replaceAll(':', ' ·');
