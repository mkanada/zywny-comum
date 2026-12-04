import 'package:flutter/material.dart';

import '../tokens/zywny_tokens.dart';

/// Como o selo aparece (até quatro).
enum ZBadgeTone {
  /// O destaque: fundo `accent`, texto branco (o treino que o aluno continua).
  strong,

  /// Com progresso: fundo `accentSoft`, texto `accentDark`.
  soft,

  /// Sem começar: fundo `chip`, borda `borderSoft`, texto `inkCaption`.
  neutral,

  /// Ainda não existe: sem fundo, borda `border`, texto `inkCaption`.
  outline,
}

/// O selo quadrado de 48 com um texto curto: o passo (`7c`), um número.
class ZBadge extends StatelessWidget {
  /// O selo com o texto e o tom indicados.
  const ZBadge({super.key, required this.text, this.tone = ZBadgeTone.soft});

  /// O texto curto do selo.
  final String text;

  /// O jeito do selo.
  final ZBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final c = t.colors;
    final (fundo, texto) = switch (tone) {
      ZBadgeTone.strong => (c.accent, c.onAccent),
      ZBadgeTone.soft => (c.accentSoft, c.accentDark),
      ZBadgeTone.neutral => (c.chip, c.inkCaption),
      ZBadgeTone.outline => (null, c.inkCaption),
    };
    final borda = switch (tone) {
      ZBadgeTone.outline => Border.all(color: c.border),
      ZBadgeTone.neutral => Border.all(color: c.borderSoft),
      ZBadgeTone.strong || ZBadgeTone.soft => null,
    };
    return Container(
      width: t.layout.minTouchTarget,
      height: t.layout.minTouchTarget,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(t.radius.m),
        border: borda,
      ),
      child: Text(
        text,
        maxLines: 1,
        style: t.text.section.copyWith(color: texto),
      ),
    );
  }
}
