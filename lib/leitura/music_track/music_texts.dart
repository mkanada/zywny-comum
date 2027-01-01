// LP15: os textos da "Minhas músicas" (T18, "Leitura pela música"): por que o
// filtro 1 recusa, o aviso de uma música que não abre e o nome dela. Dart puro, sem
// Flutter. As linhas da lista e da tela "Nenhuma música" estão em `music_list_texts.dart`.
//
// Decisões deste passo:
// - a recusa da numeração (LP10) tem regra que não é `MusicRule` (`casas`,
//   `numeracao`): o texto é o próprio `detail` dela, sem o nome da regra;
// - o motivo de uma música não abrir aparece ao tocar nela (`musicOpenRefusalOf`);
// - LP24.8: saíram o selo e a conta de treinos da linha (`musicSealText`,
//   `musicTreinosText`) e as opções da caixa de melodia e baixo (LP08).

import 'package:zywny_comum/leitura/music_reading/music_reading.dart';

import 'package:zywny_comum/leitura/music_track/music_collection.dart';

/// Por que o filtro 1 recusa, para o aluno (uma linha por regra).
String musicRuleText(MusicRule rule) => switch (rule) {
  MusicRule.voices => 'não tem melodia para ler',
};

/// Por que a música [s] não abre, para o aviso ao tocar nela; `null` se abre.
String? musicOpenRefusalOf(MusicSummary s) {
  if (s.error != null) {
    return 'Não dá para abrir esta música: não deu para ler o arquivo.';
  }
  if (s.rejections.isEmpty) return null;
  return 'Não dá para abrir esta música: ${musicRefusalText(s)}.';
}

/// Por que o filtro 1 recusa a música [s], em uma linha: as recusas separadas por
/// "; " (vazio se ela passa).
String musicRefusalText(MusicSummary s) =>
    s.rejections.map(_rejectionText).join('; ');

/// Uma recusa do resumo: a regra conhecida vira o texto da regra com o detalhe entre parênteses; a da
/// numeração (fora de `MusicRule`) é só o detalhe.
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
