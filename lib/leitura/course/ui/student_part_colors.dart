// LP11: as cores da parte do aluno na leitura pela música (T18). A cor padrão
// é a de `kPracticeStudentColor` (teal, na paleta do zywny-comum), e a conferência
// do medidor (`tool/music_meter.dart`) usa a mesma. O cinza do app
// (`kStudentAppNotesColor`) é o da mão do app de sempre, só um pouco mais claro.
import 'package:flutter/material.dart';
import 'package:zywny_comum/practice/practice_colors.dart';

/// A parte do aluno (padrão): as notas dele em repouso e o aviso "você". Quem
/// escolhe outra cor é `SettingsState.studentPartColor` (Cores, "Notas do aluno").
const kStudentPartColor = kPracticeStudentColor;

/// As notas que o app toca (e o aluno não), paradas na pauta: o cinza da mão do
/// app (`kPracticeAppHandColor`, `0xFFB8B8BD`) um pouco mais claro, para a parte
/// do aluno se destacar. O destaque durante o som é outro (`softenedHighlight`).
const kStudentAppNotesColor = Color(0xFFC9C9CE);

/// A faixa atrás de cada trecho do aluno: a cor dele, com 14% de opacidade
/// (`0x24` de 255). Transparente, para que a faixa não tape o halo nem as
/// notas escondidas do eco.
Color studentBandOf(Color part) => part.withAlpha(0x24);

/// O aviso acima da primeira nota de cada trecho do aluno.
const kStudentBandLabel = 'você';

/// O destaque das notas que o app toca (leitura pela música): a cor do destaque
/// do aluno, misturada com branco (a mesma cor, mais suave). Em cinza, como a
/// nota parada, o destaque quase não aparecia.
Color softenedHighlight(Color highlight) =>
    Color.lerp(highlight, Colors.white, 0.4)!;
