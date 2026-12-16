// "Sobre o Zywny": de onde vem o nome e o que o aplicativo quer ser.
//
// Os fatos sobre Wojciech Żywny (1756–1842) foram conferidos em fontes:
// nascido em Mšeno, na Boêmia; radicado em Varsóvia; primeiro professor de
// piano de Chopin a partir de 1816. As fontes divergem sobre quando as aulas
// terminaram (1819, 1821 ou 1822), por isso o texto diz só "a partir de
// 1816".

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:zywny_bloc/zywny_bloc.dart';
import 'package:zywny_ui/zywny_ui.dart';

import '../ui/brand.dart';
import 'about_cubit.dart';

/// O alvo dos sete toques: o cabeçalho vinho, com a versão.
const Key kAboutCatalogTapKey = ValueKey<String>('sobre-catalogo');

/// O motto da abertura (`SplashScreen`); aqui, no cabeçalho.
const String kAboutMotto = 'Todo grande pianista começou na primeira tecla.';

/// "Versão 1.0.3 (4)", ou vazio se o aparelho não souber dizer.
Future<String> packageVersionText() async {
  try {
    final info = await PackageInfo.fromPlatform();
    if (info.version.isEmpty) return '';
    final build = info.buildNumber.isEmpty ? '' : ' (${info.buildNumber})';
    return 'Versão ${info.version}$build';
  } on Object {
    return '';
  }
}

/// A página padrão do Flutter com as licenças dos pacotes (e a do soundfont,
/// registrada em `lib/about/licenses.dart`).
void showAppLicenses(BuildContext context, String version) {
  showLicensePage(
    context: context,
    applicationName: 'Zywny',
    applicationVersion: version.isEmpty ? null : version,
    applicationLegalese: 'Copyright (c) 2023, mkanada',
  );
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({
    super.key,
    this.loadVersion = packageVersionText,
    this.openLicenses = showAppLicenses,
    this.buildTime = kBuildTime,
  });

  /// A hora do build (ISO 8601); os testes trocam por uma fixa.
  final String buildTime;

  /// De onde vem a versão; os testes trocam por um texto fixo.
  final Future<String> Function() loadVersion;

  /// Abre a página de licenças; os testes trocam por um falso.
  final void Function(BuildContext context, String version) openLicenses;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          AboutCubit(loadVersion: loadVersion, buildTime: buildTime)..load(),
      child: _AboutView(openLicenses: openLicenses),
    );
  }
}

/// A página: a versão vem do [AboutCubit] acima dela.
class _AboutView extends StatelessWidget {
  const _AboutView({required this.openLicenses});

  final void Function(BuildContext context, String version) openLicenses;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return BlocListener<AboutCubit, AboutState>(
      listenWhen: (a, b) => b.catalogOpens > a.catalogOpens,
      listener: (context, _) =>
          unawaited(Navigator.of(context).push(zCatalogRoute())),
      child: Scaffold(
        backgroundColor: t.colors.card,
        appBar: AppBar(
          title: const Text('Sobre o Zywny'),
          backgroundColor: t.colors.card,
          surfaceTintColor: Colors.transparent,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              // Rolagem simples, sem `ListView`: o conteúdo é curto, e assim
              // tudo está montado (leitor de tela, busca de texto).
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  t.space.l,
                  t.space.xs,
                  t.space.l,
                  t.space.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(),
                    const ZGap(ZSpace.xl),
                    ..._nameSection(),
                    const ZGap(ZSpace.l),
                    ..._aimSection(),
                    const ZGap(ZSpace.l),
                    ..._creditsSection(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// O cabeçalho, com a versão e a hora do build, alvo dos sete toques.
  Widget _header() =>
      BlocSelector<AboutCubit, AboutState, ({String version, String built})>(
        selector: (state) => (version: state.version, built: state.builtAt),
        // DS04: sete toques no cabeçalho (o da versão) abrem o
        // catálogo do design system; o cabeçalho inteiro, porque a
        // versão some quando o aparelho não a informa. Um
        // `Listener`, não um `GestureDetector`: o detector de
        // toque entra na arena e atrasa a rolagem que começa no
        // cabeçalho até o dedo passar da folga (18 dp).
        builder: (context, head) => Listener(
          key: kAboutCatalogTapKey,
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) =>
              context.read<AboutCubit>().pressHeader(e.position),
          onPointerUp: (e) =>
              context.read<AboutCubit>().releaseHeader(e.position),
          onPointerCancel: (_) => context.read<AboutCubit>().cancelHeader(),
          child: _Header(version: head.version, built: head.built),
        ),
      );

  /// De onde vem o nome: o professor de Chopin e o que o nome quer dizer.
  List<Widget> _nameSection() => const [
    ZSection(
      title: 'De onde vem o nome',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Paragraph(
            'Wojciech Żywny (1756–1842) foi violinista, pianista e '
            'professor. Nasceu na Boêmia, hoje República Tcheca, e viveu '
            'em Varsóvia, onde, a partir de 1816, ensinou piano a um '
            'menino de seis anos chamado Frédéric Chopin.',
          ),
          _Paragraph(
            'Żywny deu a Chopin o alicerce: as primeiras lições, o gosto '
            'por Bach e Mozart, a alegria de tocar. E, segundo se conta, '
            'teve a humildade de admitir quando o aluno já não tinha '
            'mais o que aprender com ele.',
          ),
          _Paragraph(
            'O nome do app é uma homenagem a esse professor: o de quem '
            'ensina a primeira tecla, com paciência, para que o aluno '
            'possa ir mais longe do que ele. No app, o Ż perdeu o ponto: '
            'Zywny. Lê-se, mais ou menos, “JÍV-ni”.',
          ),
        ],
      ),
    ),
  ];

  /// O que o Zywny quer ser: um professor de bolso, e as metas do app.
  List<Widget> _aimSection() => const [
    ZSection(
      title: 'O que o Zywny quer ser',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Paragraph(
            'Um professor de bolso para quem toca teclado. A ideia é '
            'simples: você toca de verdade, e o app escuta.',
          ),
          ZGap(ZSpace.xs),
          _Goal(
            icon: Icons.piano,
            lead: 'Treinar no seu teclado.',
            text:
                'Ligue um teclado MIDI e o Zywny acompanha cada nota que '
                'você toca: espera por você (modo espera) ou anda no '
                'ritmo da música (tempo real), e mostra o que acertou e '
                'o que errou.',
          ),
          _Goal(
            icon: Icons.school_outlined,
            lead: 'Ensinar do zero.',
            text:
                'O curso inicial leva do teclado e da pauta até uma '
                'peça a duas mãos. Professores podem escrever os seus '
                'próprios cursos.',
          ),
          _Goal(
            icon: Icons.route,
            lead: 'Estudar com método.',
            text:
                'Cada música vira uma trilha de trechos curtos e etapas '
                'que se liberam como fases de um jogo, do devagar ao '
                'andamento real.',
          ),
          _Goal(
            icon: Icons.library_music_outlined,
            lead: 'Trazer a sua música.',
            text:
                'O Zywny não traz partituras: elas chegam em '
                'bibliotecas que você instala. Dá para transpor para um '
                'tom mais fácil, mudar o tamanho da notação e escolher '
                'as cores.',
          ),
          _Goal(
            icon: Icons.devices_outlined,
            lead: 'Estar onde você estiver.',
            text: 'No celular, no computador e no navegador.',
          ),
        ],
      ),
    ),
  ];

  /// Os créditos (o Verovio e o som do piano) e as licenças.
  List<Widget> _creditsSection(BuildContext context) => [
    ZSection(
      title: 'Créditos',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Paragraph(
            'As partituras são desenhadas com o Verovio. O som do piano '
            'vem do soundfont TimGM6mb.',
          ),
          const ZGap(ZSpace.xs),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => openLicenses(
                context,
                context.read<AboutCubit>().state.version,
              ),
              icon: const Icon(Icons.description_outlined, size: 18),
              label: const Text('Licenças de código aberto'),
            ),
          ),
        ],
      ),
    ),
  ];
}

class _Header extends StatelessWidget {
  const _Header({required this.version, required this.built});

  final String version;
  final String built;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Container(
      padding: EdgeInsets.all(t.space.xl),
      decoration: BoxDecoration(
        color: kBrandWine,
        borderRadius: BorderRadius.circular(t.radius.l),
      ),
      child: Column(
        children: [
          const MonogramZ(size: 84),
          const ZGap(ZSpace.xs),
          Text(
            'Zywny',
            style: t.text.display.copyWith(
              fontFamily: kBrandSerif,
              package: kBrandPackage,
              fontWeight: FontWeight.w600,
              color: kBrandCream,
            ),
          ),
          const ZGap(ZSpace.s),
          Text(
            kAboutMotto,
            textAlign: TextAlign.center,
            style: t.text.section.copyWith(
              fontFamily: kBrandSerif,
              package: kBrandPackage,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
              height: 1.3,
              color: kBrandSoft,
            ),
          ),
          for (final (i, line) in [version, built].indexed)
            if (line.isNotEmpty) ...[
              ZGap(i == 0 ? ZSpace.m : ZSpace.xs),
              Text(
                line,
                style: t.text.caption.copyWith(
                  fontFamily: kBrandSans,
                  package: kBrandPackage,
                  fontWeight: FontWeight.w500,
                  color: kBrandMuted,
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: context.zt.space.s),
    child: Text(text, style: context.zt.text.body.copyWith(height: 1.5)),
  );
}

class _Goal extends StatelessWidget {
  const _Goal({required this.icon, required this.lead, required this.text});

  final IconData icon;
  final String lead;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.zt;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: t.space.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: t.colors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: t.colors.accentDark),
          ),
          const ZGap.horizontal(ZSpace.m),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$lead ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: text),
                ],
              ),
              style: t.text.body.copyWith(height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
