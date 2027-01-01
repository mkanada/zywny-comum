// LP25 — A escada de repetição na partitura: o aviso grande de "Errou" e o de
// "Acertou" (cada um fica 2 s; quem cronometra é o `PracticeCubit`, que só
// muda o `repeat`), e a faixa com o compasso e o degrau enquanto ele repete.
//
// Só desenha o estado que o controlador publica (`PracticeCubit.repeat`):
// nada de temporizador aqui.
import 'package:flutter/material.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_comum/practice/practice_controller.dart';
import 'package:zywny_ui/zywny_ui.dart';

/// A parte da largura da partitura que o selo do degrau pode ocupar (N4): o resto
/// fica livre para o "0 erros" e o que mais estiver no alto.
const double _pillMaxWidthShare = 0.6;

/// O nome de um degrau para o aluno: "só notas", ou o andamento em porcentagem
/// do escrito ("50%", "90%").
String repeatRungLabel(RepeatRung rung) =>
    rung.isWait ? 'só notas' : '${(rung.speed! * 100).round()}%';

/// O compasso como a partitura o numera ([label], o `n` do Verovio), ou "este
/// compasso" quando a rodada não o traz.
String repeatMeasureText(String? label) =>
    label == null || label.isEmpty ? 'este compasso' : 'o compasso $label';

/// Os compassos que a volta refaz, pelos números da partitura ([labels], na
/// ordem em que se tocam): um só é o [repeatMeasureText]; com mais (issue 51),
/// "os compassos 15 e 16" ou "os compassos 14 a 16".
String repeatSpanText(List<String?> labels) {
  if (labels.length == 1) return repeatMeasureText(labels.single);
  if (labels.any((l) => l == null || l.isEmpty)) return 'estes compassos';
  final between = labels.length == 2 ? 'e' : 'a';
  return 'os compassos ${labels.first} $between ${labels.last}';
}

/// O texto do aviso "Errou" (UX16, N5): o título já diz o erro ("Errou o compasso
/// 5"), então o texto diz só o que vem: o primeiro degrau, [first]. Com um degrau
/// só (só notas e notas e duração) não há "primeiro". No Eco ([echo]) a escada não
/// tem "só notas": a música volta ao ouça do trecho (issue 31).
String repeatMissedText(RepeatRung first, int rungCount, {bool echo = false}) {
  if (echo) return 'Ouça o trecho de novo e repita.';
  if (!first.isWait) return 'Vamos repetir, a ${repeatRungLabel(first)}.';
  return rungCount > 1
      ? 'Vamos repetir, primeiro só as notas.'
      : 'Vamos repetir, só com as notas.';
}

/// O título da escuta do erro: a fase em que o app está.
String repeatListenTitle(RepeatListen listen) => switch (listen) {
  RepeatListen.played => 'Ouça o que você tocou',
  RepeatListen.expected => 'Agora, o que era para tocar',
  RepeatListen.expectedOnly => 'Você não tocou nada. Ouça o que era para tocar',
  RepeatListen.none => '',
};

/// O texto de apoio da escuta: depois dela o compasso repete.
String repeatListenText(RepeatListen listen) => switch (listen) {
  RepeatListen.none => '',
  _ => 'Só de ouvido: as notas seguem escondidas. Depois o compasso repete.',
};

/// A camada da escada sobre a partitura: o aviso de "Errou" ou de "Acertou" (um
/// véu sobre boa parte da partitura, com o texto grande), ou, sem aviso, a faixa
/// com o compasso, o degrau e a contagem.
class ExerciseRepeatLayer extends StatelessWidget {
  const ExerciseRepeatLayer({
    super.key,
    required this.status,
    required this.measureLabel,
    required this.phone,
    this.echo = false,
    this.repeatedMeasures,
  });

  /// A rodada é do Eco: o erro volta ao ouça do trecho, não ao "só notas".
  final bool echo;

  /// O estado da escada (`PracticeCubit.repeatView`, que é o `state.repeat`).
  final StateStreamable<RepeatStatus?> status;

  /// O número que a partitura mostra no compasso [measure] (`null` se não há).
  final String? Function(int measure) measureLabel;

  /// O trecho que a volta do erro em [measure] refaz
  /// (`ScoreRoundRunner.repeatedMeasuresOf`); `null` é só o compasso.
  final ({int first, int last}) Function(int measure)? repeatedMeasures;

  /// No celular, o texto do aviso é menor.
  final bool phone;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<StateStreamable<RepeatStatus?>, RepeatStatus?>(
      bloc: status,
      builder: (context, state) {
        if (state == null) return const SizedBox.shrink();
        final c = context.zt.colors;
        final measure = repeatMeasureText(measureLabel(state.measure));
        // Um Stack por dentro: os filhos são posicionados aqui, e quem põe a
        // camada na partitura é um `Positioned.fill` de fora.
        return Stack(
          fit: StackFit.expand,
          children: [
            // A escuta do erro (o Eco): só de ouvido, sem pintar nada na partitura.
            if (state.listen != RepeatListen.none)
              _notice(
                title: repeatListenTitle(state.listen),
                text: repeatListenText(state.listen),
                color: c.accentDark,
              )
            else
              switch (state.notice) {
                RepeatNotice.missed => _notice(
                  title: 'Errou $measure',
                  text: repeatMissedText(
                    state.rung,
                    state.rungCount,
                    echo: echo,
                  ),
                  color: c.bad,
                ),
                RepeatNotice.passed => _notice(
                  title: 'Acertou $measure',
                  text:
                      'Agora a ${repeatRungLabel(state.rung)}, com uma contagem de '
                      'um compasso.',
                  color: c.good,
                ),
                RepeatNotice.none => _pill(state),
              },
          ],
        );
      },
    );
  }

  /// O aviso grande: um véu sobre a partitura inteira e um cartão no meio.
  Widget _notice({
    required String title,
    required String text,
    required Color color,
    Widget? action,
  }) => Positioned.fill(
    child: _RepeatNotice(
      title: title,
      text: text,
      color: color,
      action: action,
      phone: phone,
    ),
  );

  /// A faixa no alto: o compasso, o degrau e quantos há, ou a contagem. Fica à
  /// esquerda, com no máximo [_pillMaxWidthShare] da partitura: o texto quebra a
  /// linha em vez de sair cortado, e o selo não cobre o "0 erros" que fica no
  /// mesmo alto, à direita (no celular em pé, o selo passava por cima dele).
  Widget _pill(RepeatStatus state) {
    final span =
        repeatedMeasures?.call(state.measure) ??
        (first: state.measure, last: state.measure);
    final measures = repeatSpanText([
      for (var i = span.first; i <= span.last; i++) measureLabel(i),
    ]);
    // Com mais de um compasso, a contagem também diz quais: o segundo pode
    // estar na página que ainda não apareceu (issue 52).
    final which = span.last > span.first ? ' · $measures' : '';
    final text = state.countingIn
        ? 'Contagem · ${repeatRungLabel(state.rung)}$which'
        : '${_capital(measures)} · ${repeatRungLabel(state.rung)} · '
              'degrau ${state.rungIndex + 1} de ${state.rungCount}';
    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (context, box) {
            final t = context.zt;
            return Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: EdgeInsets.only(left: t.space.m, top: t.space.s),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: box.maxWidth * _pillMaxWidthShare,
                  ),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: t.space.m,
                      vertical: t.space.xs,
                    ),
                    decoration: BoxDecoration(
                      color: t.colors.accentSoft,
                      borderRadius: BorderRadius.circular(t.radius.pill),
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        text,
                        textAlign: TextAlign.center,
                        style: t.text.label.copyWith(
                          color: t.colors.accentDark,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// A primeira letra maiúscula ("o compasso 5" → "O compasso 5").
  static String _capital(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

/// O cartão do aviso sobre a partitura: o véu que não pega toque e o cartão que
/// pega (para o botão do erro).
class _RepeatNotice extends StatelessWidget {
  const _RepeatNotice({
    required this.title,
    required this.text,
    required this.color,
    required this.action,
    required this.phone,
  });

  final String title;
  final String text;
  final Color color;
  final Widget? action;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: ColoredBox(color: t.colors.surface.withValues(alpha: 0.78)),
        ),
        _card(t),
      ],
    );
  }

  /// O cartão no meio do véu.
  Widget _card(ZywnyTokens t) => Center(
    child: Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        margin: EdgeInsets.all(t.space.l),
        padding: EdgeInsets.symmetric(
          horizontal: phone ? t.space.l : t.space.xl,
          vertical: phone ? t.space.l : t.space.xl,
        ),
        decoration: BoxDecoration(
          color: t.colors.surface,
          borderRadius: BorderRadius.circular(t.radius.l),
          border: Border.all(color: color, width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: phone
                    ? t.text.title.fontSize
                    : t.text.display.fontSize,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const ZGap(ZSpace.s),
            Text(
              text,
              textAlign: TextAlign.center,
              style: phone
                  ? t.text.body
                  : t.text.body.copyWith(fontSize: t.text.section.fontSize),
            ),
            if (action != null) ...[const ZGap(ZSpace.m), action!],
          ],
        ),
      ),
    ),
  );
}
