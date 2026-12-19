// LP15: os textos da "Minhas músicas" (T18, "Leitura pela música"): por que o
// filtro 1 recusa e a linha de cada música. Dart puro, sem Flutter; a tela da
// trilha sem música usa os mesmos textos (LP16).
//
// Decisões deste passo:
// - a recusa da numeração (LP10) tem regra que não é `MusicRule` (`casas`,
//   `numeracao`): o texto é o próprio `detail` dela, sem o nome da regra;
// - LP23.8b: sem níveis. O corte (`reach`) diz as raras da música em texto
//   simples ("tem quiáltera e muda de tom").
// - LP24.8: saíram o selo e a conta de treinos da linha (`musicSealText`,
//   `musicTreinosText`) e as opções da caixa de melodia e baixo (LP08).

import '../music_reading/music_reading.dart';
import 'music_collection.dart';

/// Por que o filtro 1 recusa, para o aluno (uma linha por regra).
String musicRuleText(MusicRule rule) => switch (rule) {
  MusicRule.voices => 'não tem melodia ou baixo para ler',
  MusicRule.reach => 'difícil demais por enquanto',
};

/// A linha de uma música na lista: "Serve na trilha · 2 trechos", ou "Não serve:
/// …" (o corte e as outras recusas do filtro 1), "Não deu para ler o arquivo".
String musicSummaryLine(MusicSummary s) {
  if (s.error != null) return 'Não deu para ler o arquivo';
  if (s.rejections.isNotEmpty) return 'Não serve: ${musicRefusalText(s)}';
  final sections = s.sectionLevels.length;
  final trechos = sections > 1 ? ' · $sections trechos' : '';
  return 'Serve na trilha$trechos';
}

/// O que a música tem de raro, em texto simples para o aluno: "tem quiáltera e
/// muda de tom". Vazio se não tem raras.
String musicCutText(List<MusicRareFound> rares) {
  final texts = <String>[];
  for (final rare in rares) {
    for (final text in _rareTexts(rare)) {
      if (!texts.contains(text)) texts.add(text);
    }
  }
  return texts.isEmpty ? '' : 'tem ${_joinE(texts)}';
}

/// Uma rara em um ou dois trechos de texto (o cromatismo pode ser os dois).
List<String> _rareTexts(MusicRareFound rare) => switch (rare.rare) {
  MusicRare.tuplet => const ['quiáltera'],
  MusicRare.chromatic => [
    if (rare.detail.contains('armadura')) 'muda de tom',
    if (rare.detail.contains('alteradas')) 'muitas notas alteradas',
  ],
  MusicRare.meter => [
    rare.detail.contains('troca') ? 'troca de fórmula' : 'fórmula rara',
  ],
  MusicRare.range => const ['extensão grande'],
  MusicRare.speed => const ['notas muito rápidas'],
};

/// "a", "a e b", "a, b e c".
String _joinE(List<String> items) => items.length <= 1
    ? items.join()
    : '${items.sublist(0, items.length - 1).join(', ')} e ${items.last}';

/// Por que o filtro 1 recusa a música [s], em uma linha: as recusas separadas por
/// "; " (vazio se ela passa).
String musicRefusalText(MusicSummary s) =>
    [for (final rejection in s.rejections) _rejectionText(s, rejection)]
        .join('; ');

/// Uma recusa do resumo: o corte diz as raras da música (`musicCutText`); a
/// regra conhecida vira o texto da regra com o detalhe entre parênteses; a da
/// numeração (fora de `MusicRule`) é só o detalhe.
String _rejectionText(MusicSummary s, MusicRejectionInfo rejection) {
  final rule = _ruleNamed(rejection.rule);
  if (rule == MusicRule.reach) {
    final cut = musicCutText(s.rares);
    if (cut.isNotEmpty) return cut;
  }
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
