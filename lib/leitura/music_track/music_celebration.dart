// O parabéns de uma camada feita (T18, "Leitura pela música"): quando o aluno
// termina a melodia (ou o baixo, ou a quinta) de uma música no andamento escrito,
// uma tela cheia, com confete, diz que ele conseguiu e pergunta o que vem agora:
// acrescentar a próxima camada da mesma música ou escolher outra música.
//
// Decisões:
// - o texto e as escolhas saem de `MusicItemCelebration` (Dart puro, testável); a
//   tela só os desenha;
// - a festa vale para toda camada: a camada fecha quando todas as suas etapas
//   estão feitas, e oferece outra camada **pendente** da mesma música (`next`) ou
//   outra música (e "Ficar aqui", que volta ao painel do resultado);
// - o confete cai uma vez (5 s) e para: nada de animação infinita; uma vibração
//   curta acompanha a chegada (`HapticFeedback`), que falha em silêncio onde não
//   há motor de vibração;
// - voltar (o gesto do sistema) é "Ficar aqui".
//
// LP24.5: a tela desenha qualquer [MusicCelebrationText] (LP24.8: só o do item
// sobrou, [MusicItemCelebration]).
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zywny_ui/zywny_ui.dart';

import 'music_item.dart';

/// A escolha do aluno diante do parabéns.
enum MusicCelebrationChoice {
  /// Acrescentar a próxima camada da mesma música.
  nextLayer,

  /// Escolher outra música.
  otherSong,

  /// Ficar no painel do resultado.
  stay,
}

/// O que a tela do parabéns escreve: o título, o que o aluno fez, a comemoração (se
/// fechou), a pergunta e o botão da próxima camada (`null`: só outra música e
/// "Ficar aqui").
abstract interface class MusicCelebrationText {
  String get title;
  String get headline;
  String? get milestone;
  String get question;
  String? get nextLabel;
}

/// O parabéns de uma camada do LP24 (LP24.5): a camada que fechou (todos os
/// trechos, e a música inteira quando há, nas seis etapas), a música, outra
/// camada da música que ainda falta (`null`: nenhuma) e a comemoração de N, se fechou.
class MusicItemCelebration implements MusicCelebrationText {
  const MusicItemCelebration({
    required this.layer,
    required this.songTitle,
    this.next,
    this.milestone,
  });

  final MusicItemLayer layer;
  final String songTitle;

  /// Outra camada da música que ainda não está feita; `null` se todas estão.
  final MusicItemLayer? next;

  @override
  final String? milestone;

  @override
  String get title => next == null ? 'Música completa!' : 'Parabéns!';

  @override
  String get headline =>
      'Você fechou a camada “${musicItemLayerText(layer)}” de “$songTitle”: '
      'todos os trechos, nas seis etapas!';

  @override
  String get question => switch (next) {
    final next? => 'Quer seguir para “${musicItemLayerText(next)}”?',
    null => 'Todas as camadas desta música estão feitas. Que tal outra música?',
  };

  @override
  String? get nextLabel => switch (next) {
    final next? => 'Ir para “${musicItemLayerText(next)}”',
    null => null,
  };
}

/// O nome de uma camada do LP24, para o aluno.
String musicItemLayerText(MusicItemLayer layer) => switch (layer) {
  MusicItemLayer.melody => 'Melodia',
  MusicItemLayer.bass => 'Melodia + baixo',
  MusicItemLayer.fifth => 'Melodia + baixo + quinta',
  MusicItemLayer.all => 'Todas as notas',
  MusicItemLayer.original => 'Todas as notas, no tom original',
};

/// Mostra o parabéns de [celebration] em tela cheia e devolve a escolha do aluno
/// (`stay` se ele só volta).
Future<MusicCelebrationChoice> showMusicCelebration(
  BuildContext context,
  MusicCelebrationText celebration,
) async {
  final choice = await Navigator.of(context).push<MusicCelebrationChoice>(
    PageRouteBuilder<MusicCelebrationChoice>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, _, _) =>
          MusicCelebrationScreen(celebration: celebration),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
  return choice ?? MusicCelebrationChoice.stay;
}

/// A duração do confete.
const kMusicConfettiDuration = Duration(seconds: 5);

class MusicCelebrationScreen extends StatefulWidget {
  const MusicCelebrationScreen({super.key, required this.celebration});

  final MusicCelebrationText celebration;

  @override
  State<MusicCelebrationScreen> createState() => _MusicCelebrationScreenState();
}

class _MusicCelebrationScreenState extends State<MusicCelebrationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _confetti = AnimationController(
    vsync: this,
    duration: kMusicConfettiDuration,
  );

  @override
  void initState() {
    super.initState();
    _confetti.forward();
    _buzz();
  }

  /// A vibração curta da chegada; sem motor de vibração, nada acontece.
  Future<void> _buzz() async {
    try {
      await HapticFeedback.heavyImpact();
    } on Object {
      // O aparelho não vibra.
    }
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  void _pick(MusicCelebrationChoice choice) =>
      Navigator.of(context).pop(choice);

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    final celebration = widget.celebration;
    final nextLabel = celebration.nextLabel;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pick(MusicCelebrationChoice.stay);
      },
      child: Scaffold(
        backgroundColor: t.colors.accentDark,
        body: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [t.colors.accent, t.colors.accentDark],
                  ),
                ),
                child: SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: t.space.xl,
                        vertical: t.space.l,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: _content(celebration, nextLabel),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: ConfettiPainter(_confetti)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(MusicCelebrationText celebration, String? nextLabel) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _trophy(),
        const ZGap(ZSpace.s),
        ..._texts(celebration),
        const ZGap(ZSpace.l),
        ..._buttons(nextLabel),
      ],
    );
  }

  /// O troféu, que chega com um pulo.
  Widget _trophy() => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 1100),
    curve: Curves.elasticOut,
    builder: (_, value, child) => Transform.scale(scale: value, child: child),
    child: const Icon(
      Icons.emoji_events_rounded,
      size: 120,
      color: Color(0xFFFFD54A),
    ),
  );

  /// O título grande, o que o aluno fez, a comemoração (se fechou) e a pergunta.
  List<Widget> _texts(MusicCelebrationText celebration) {
    final t = context.zt;
    return [
      Text(
        celebration.title,
        textAlign: TextAlign.center,
        style: serifDisplay(
          fontSize: kZTypeScale.last,
          fontWeight: FontWeight.w700,
          color: t.colors.onAccent,
        ),
      ),
      const ZGap(ZSpace.m),
      Text(
        celebration.headline,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: t.text.section.fontSize,
          height: 1.3,
          color: t.colors.onAccent,
          fontWeight: FontWeight.w600,
        ),
      ),
      if (celebration.milestone case final milestone?) ...[
        const ZGap(ZSpace.m),
        Text(
          milestone,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: t.text.body.fontSize,
            color: const Color(0xFFFFD54A),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
      const ZGap(ZSpace.xl),
      Text(
        celebration.question,
        textAlign: TextAlign.center,
        style: t.text.body.copyWith(color: Colors.white70),
      ),
    ];
  }

  /// As escolhas: com próxima camada, ela e "outra música"; sem ela, "outra
  /// música" e "Ficar aqui".
  List<Widget> _buttons(String? nextLabel) {
    final t = context.zt;
    final other = nextLabel == null
        ? FilledButton(
            style: _bright(t),
            onPressed: () => _pick(MusicCelebrationChoice.otherSong),
            child: const Text('Escolher outra música'),
          )
        : OutlinedButton(
            style: _outline(t),
            onPressed: () => _pick(MusicCelebrationChoice.otherSong),
            child: const Text('Escolher outra música'),
          );
    return [
      if (nextLabel != null) ...[
        FilledButton(
          style: _bright(t),
          onPressed: () => _pick(MusicCelebrationChoice.nextLayer),
          child: Text(nextLabel),
        ),
        const ZGap(ZSpace.s),
      ],
      other,
      if (nextLabel == null) ...[
        const ZGap(ZSpace.s),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: t.colors.onAccent),
          onPressed: () => _pick(MusicCelebrationChoice.stay),
          child: const Text('Ficar aqui'),
        ),
      ],
    ];
  }

  ButtonStyle _bright(ZywnyTokens t) => FilledButton.styleFrom(
    backgroundColor: t.colors.surface,
    foregroundColor: t.colors.accentDark,
    minimumSize: const Size.fromHeight(52),
    textStyle: TextStyle(
      fontSize: t.text.section.fontSize,
      fontWeight: FontWeight.w700,
    ),
  );

  ButtonStyle _outline(ZywnyTokens t) => OutlinedButton.styleFrom(
    foregroundColor: t.colors.onAccent,
    side: const BorderSide(color: Colors.white70),
    minimumSize: const Size.fromHeight(52),
    textStyle: TextStyle(
      fontSize: t.text.section.fontSize,
      fontWeight: FontWeight.w600,
    ),
  );
}

/// O confete: pedaços coloridos que caem balançando, cada um com a sua hora de
/// largada, e param no fim da animação. As posições vêm de uma semente fixa (a
/// mesma chuva a cada vez, e testes estáveis).
class ConfettiPainter extends CustomPainter {
  ConfettiPainter(this.animation, {int pieces = 110})
    : _pieces = _make(pieces),
      super(repaint: animation);

  final Animation<double> animation;
  final List<_Piece> _pieces;

  static const _colors = [
    Color(0xFFFFD54A),
    Color(0xFFFF6B6B),
    Color(0xFF4ECDC4),
    Color(0xFFFFFFFF),
    Color(0xFFB388FF),
    Color(0xFF7BDCB5),
  ];

  static List<_Piece> _make(int count) {
    final random = Random(7);
    return [
      for (var i = 0; i < count; i++)
        _Piece(
          x: random.nextDouble(),
          delay: random.nextDouble() * 0.45,
          fall: 0.55 + random.nextDouble() * 0.45,
          sway: 10 + random.nextDouble() * 26,
          phase: random.nextDouble() * pi * 2,
          spin: 2 + random.nextDouble() * 6,
          width: 6 + random.nextDouble() * 7,
          color: _colors[random.nextInt(_colors.length)],
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final paint = Paint();
    for (final piece in _pieces) {
      final p = ((t - piece.delay) / piece.fall).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      final x = piece.x * size.width + sin(p * 9 + piece.phase) * piece.sway;
      final y = -20 + p * (size.height + 40);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p * piece.spin * pi);
      paint.color = piece.color;
      canvas
        ..drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: piece.width,
            height: piece.width * 0.55,
          ),
          paint,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter oldDelegate) => false;
}

class _Piece {
  const _Piece({
    required this.x,
    required this.delay,
    required this.fall,
    required this.sway,
    required this.phase,
    required this.spin,
    required this.width,
    required this.color,
  });

  final double x;
  final double delay;
  final double fall;
  final double sway;
  final double phase;
  final double spin;
  final double width;
  final Color color;
}
