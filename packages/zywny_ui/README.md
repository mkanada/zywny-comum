# zywny_ui — o design system do Zywny

O pacote dos tokens, do tema e dos componentes dos três apps. O plano completo
está em `zywny-aprendizado/docs/plano/DS00-design-system.md`.

## O que é

`zywny_ui` é a biblioteca de cores, espaços, textos, componentes e catálogo que
os apps do Zywny usam. Ela existe para o aluno, o professor, os responsáveis e o
app de músicas terem a mesma cara: um cartão é um cartão em qualquer tela, e uma
cor de erro quer dizer a mesma coisa em todo lugar.

Para usar no app, declare o pacote no `pubspec.yaml`:

```yaml
dependencies:
  zywny_ui:
    path: ../zywny-comum/packages/zywny_ui
```

E importe uma vez:

```dart
import 'package:zywny_ui/zywny_ui.dart';
```

O plano do design system (as decisões, os passos e o que fica fora) é o
`zywny-aprendizado/docs/plano/DS00-design-system.md`.

## Princípios

- **Papel e tinta, sóbrio.** O app parece um caderno de música: fundo claro,
  texto escuro, uma cor de destaque e nada gritando sem motivo.
- **A partitura é sempre preto no branco.** Nenhum tema, cor de destaque ou
  modo escuro pinta a partitura. Ela é o conteúdo.
- **As cores de significado são fixas.** `good` é certo, `bad` é errado e `ok`
  é pendente. O aluno pode trocar as cores em Cores; o tema não troca o
  significado delas.
- **Um botão principal por tela.** A ação mais importante é o `FilledButton`;
  as outras são contornadas ou de texto.

## Tokens

Os tokens ficam no tema e são lidos pelo `context.zt`:

```dart
final cor = context.zt.colors.ink;      // a cor do texto
final espaco = context.zt.space.m;      // 12
final raio = context.zt.radius.l;       // 16
final legenda = context.zt.text.caption; // o estilo da legenda
```

Nunca escreva o valor à mão num código novo. `context.zt` já devolve os tokens
clássicos quando o tema não os tem.

### Cores

São 26 nomes. Todos vêm de `ZClassicPalette`; o nome antigo `k…` valeu no
`zywny_comum` até o DS14 e segue na tabela como referência.

| token | valor | nome antigo | quando usar |
|---|---|---|---|
| `ink` | `#FF1C1D20` | `kInk` | texto principal, títulos |
| `inkCaption` | `#FF5B5E66` | `kInkCaption` | legenda, texto de apoio |
| `inkMuted` | `#FF696B73` | `kInkMuted` | texto apagado, de menos peso que a legenda |
| `iconQuiet` | `#FF4A4D55` | `kIconQuiet` | ícone discreto |
| `accent` | `#FF2F5BD3` | `kAccent` | a cor do app, o botão principal |
| `accentDark` | `#FF1F3F9E` | `kAccentDark` | destaque sobre fundo claro |
| `accentSoft` | `#FFE3E9FA` | `kAccentSoftBg` | fundo de destaque, item escolhido |
| `onAccent` | `#FFFFFFFF` | `Colors.white` | texto e ícone sobre o destaque |
| `good` | `#FF0E795E` | `kGoodColor` | certo, feito, acerto |
| `ok` | `#FF965F00` | `kOkColor` | atenção, pendente |
| `bad` | `#FFBF3E29` | `kBadColor` | erro, ação destrutiva |
| `goodTint` | `#FF0E7A5F` | — | fundo suave de avisos e pastilhas; não é texto |
| `okTint` | `#FFC07A00` | — | fundo suave de avisos e pastilhas; não é texto |
| `badTint` | `#FFC8412B` | — | fundo suave de avisos e pastilhas; não é texto |
| `lowScore` | `#FF686B72` | `kLowScoreColor` | nota baixa |
| `scoreNever` | `#FFDDD9D0` | `kScoreNeverColor` | nota que nunca foi dada |
| `background` | `#FFEEECE7` | `kLibraryBg` | fundo das telas |
| `card` | `#FFF4F2ED` | `kLibraryCardBg` | fundo de cartões |
| `surface` | `#FFFFFFFF` | `kSurface` | painel, diálogo, linha de lista |
| `panelSide` | `#FFFBFAF7` | `kPanelSideBg` | barra e painel lateral |
| `chip` | `#FFECEAE4` | `kChipBg` | fundo de pastilha |
| `border` | `#FFD2CEC4` | `kBorder` | borda padrão |
| `borderSoft` | `#FFE2DED5` | `kBorderSoft` | borda suave de cartão |
| `borderPanel` | `#FFDDD9D0` | `kBorderPanel` | borda de painel |
| `scrim` | `#611C1D22` | `kScrim` | véu atrás do diálogo |
| `shadow` | `#FF000000` | `Colors.black` | sombra |

### Contraste

O teste `test/tokens/contrast_test.dart` mede os pares pela WCAG 2. Estes
passam em AA (≥ 4,5:1) e podem levar texto:

- `ink`, `inkCaption`, `iconQuiet`, `accent` e `accentDark` sobre
  `background`, `card`, `surface`, `panelSide` e `chip`;
- `accentDark` e `inkCaption` sobre `accentSoft`;
- `onAccent` sobre `accent`, `ink`, `bad` e `good`;
- `inkMuted`, `ok`, `lowScore`, `bad` e `good` sobre `surface`, `card`,
  `background` e `panelSide` (escurecidas no DS07, com o mesmo matiz);
- o texto de cada `ZTone` sobre o fundo da própria pastilha;
- o texto de cada `ZBadgeTone` sobre o fundo do próprio selo.

Estes **não** servem para texto; use `ink` no texto e a cor no fundo, na borda
ou no ícone:

| par | contraste | o que fazer |
|---|---|---|
| `inkMuted`, `ok`, `lowScore`, `bad` e `good` sobre `chip` | ≈ 4,42 a 4,46 | na pastilha, o texto é `ink` ou `inkCaption`; a cor vai no ponto, na borda ou no ícone |

Antes do DS07 essas cinco cores eram mais claras (`inkMuted` ≈ 2,7 e `ok` ≈ 3,5
sobre `surface`) e não serviam para texto. As cores das notas na partitura são
outras (as que o aluno escolhe em Cores) e não mudaram.

### Espaço

| token | valor | quando usar |
|---|---|---|
| `xxs` | 2 | entre título e legenda |
| `xs` | 4 | entre ícone e texto |
| `s` | 8 | entre itens próximos |
| `m` | 12 | entre campos e linhas |
| `l` | 16 | recuo de dentro de cartão |
| `xl` | 24 | entre blocos |
| `xxl` | 32 | topo de tela vazia |

Para um espaço entre widgets use o `ZGap`; para recuo use `EdgeInsets` com os
mesmos degraus.

### Raio

| token | valor | quando usar |
|---|---|---|
| `s` | 8 | linha de lista e selo |
| `m` | 12 | pastilha pequena, selo |
| `l` | 16 | cartão e diálogo |
| `pill` | 999 | pastilha, botão arredondado |

### Layout

| token | valor | quando usar |
|---|---|---|
| `maxContentWidth` | 720 | a largura da coluna de conteúdo |
| `minTouchTarget` | 48 | o alvo mínimo de toque |

### Texto

O grupo se chama `text` (e não `type`) porque `type` é a chave do
`ThemeExtension`. São 9 estilos:

| token | fonte | tamanho | peso | cor | quando usar |
|---|---|---|---|---|---|
| `display` | Source Serif 4 | 28 | 600 | `ink` | número grande e título de destaque |
| `displayLarge` | Source Serif 4 | 56 | 600 | `ink` | a cifra grande, lida de longe (fora da escala) |
| `title` | Source Serif 4 | 22 | 600 | `ink` | barra e título da tela |
| `section` | Source Serif 4 | 18 | 600 | `ink` | título de seção |
| `body` | IBM Plex Sans | 15 | 400 | `ink` | texto corrido |
| `bodyStrong` | IBM Plex Sans | 15 | 600 | `ink` | texto corrido em destaque |
| `caption` | IBM Plex Sans | 13 | 400 | `inkCaption` | legenda |
| `captionSmall` | IBM Plex Sans | 12 | 400 | `inkCaption` | legenda pequena |
| `label` | IBM Plex Sans | 13 | 600 | `ink` | texto de pastilha e selo |

A escala de tamanhos é `kZTypeScale`: **12, 13, 15, 18, 22, 28, 40**. Todo
`fontSize` novo cai num destes valores. Na migração, o 14 e o 16 de hoje caem
no 13 e no 15.

O `displayLarge` (56) fica fora da escala de propósito: é a cifra grande que
o aluno lê de longe. `kZTypeScale.last` continua 40.

### O tamanho da interface

`ZywnyTokens.classic.scaled(fator)` multiplica espaços, raios, textos e alvo
de toque pelo fator (as configurações, "Tela", 0,85–1,5; 1,0 é hoje). As cores
e a largura máxima da coluna (720) não mudam: a coluna limita o comprimento
da linha, não o tamanho da letra. O app aplica a escala acima de todas as
rotas (`InterfaceScale`, no `zywny_comum`), que também multiplica o texto do
Material e os ícones sem tamanho próprio — um controle só move tudo que é
relativo.

### A paleta clássica

`ZClassicPalette` guarda os hexadecimais em `static const`. Ela existe porque o
campo de um objeto `const` não é uma expressão constante: com a paleta à parte,
`ZywnyColors.classic` e as constantes `k…` antigas leem o mesmo valor.

`ZywnyTokens.classic` é `final`, não `const`: os estilos de texto vêm do
`google_fonts` e não são constantes.

Dentro de um `CustomPainter`, **não** leia `context.zt`: passe a cor (e o raio)
já prontos pelo construtor. O pintor não tem `BuildContext` e precisa repintar
quando o valor muda.

## Tema

O `MaterialApp` usa o tema montado pelos tokens:

```dart
MaterialApp(
  theme: buildAppTheme(ZywnyTokens.classic),
  home: const HomeScreen(),
)
```

`buildAppTheme()` sem argumento já usa o `classic`. Ele monta:

- o esquema de cores escrito à mão a partir dos tokens (nada de `fromSeed`);
- a barra creme com o título serifado de 22;
- o diálogo branco com raio 16 e o título serifado (o `text.title`, 22, como o
  da barra, com a altura de linha de antes: `height` 1.45);
- o `SnackBar` flutuante e escuro;
- os botões (`FilledButton` no `accent`), a chave, o deslizador e a escolha
  segmentada.

O tema dos campos (`inputDecorationTheme`) ainda é o do Material. A proposta
de um tema de campos do DS fica para o DS07 em diante.

## Anatomia de uma tela

1. **Barra.** A `AppBar` do tema: creme, título serifado de 22. Não pinte uma
   barra por tela.
2. **Corpo.** O `ZPageColumn`: os lados seguros e uma coluna de no máximo 720,
   centrada. A barra do Android pode ficar por cima do app, embaixo ou de lado
   (UX20); os lados seguros afastam o conteúdo dela, e o fundo do `Scaffold`
   continua indo até a borda.
3. **Seções.** Cada bloco tem um `ZSection` com título e legenda opcional.
4. **Rodapé.** Os botões do fim da tela ficam fora da rolagem (UX21 E25): numa
   `Column`, o `Expanded` da lista em cima e a linha de botões embaixo.

Dentro do `ZSafeSides`, `MediaQuery.paddingOf(context).bottom` já é zero. Se a
lista precisa de folga no fim, some essa folga uma vez: o recuo do sistema já
foi aplicado.

## Componentes

Todos são `StatelessWidget` de apresentação: recebem dados e callbacks pelo
construtor e não guardam estado do app.

### ZGap

Um espaço da escala entre dois widgets, no lugar de um `SizedBox` com número.

**Não use** para recuo de dentro de um cartão (aí é `EdgeInsets`) nem para
esconder um problema de layout.

```dart
Column(
  children: [
    const Text('Treinos'),
    const ZGap(ZSpace.s),
    const Text('Escolha por onde começar'),
  ],
)
```

`ZGap.horizontal(ZSpace.s)` é a largura, dentro de uma `Row`.

![ZGap](test/components/goldens/z_gap.png)

### ZSafeSides

O recuo das barras do sistema nos lados e no fim. O topo é da `AppBar`.

**Não use** duas vezes na mesma tela nem em volta de um conteúdo que já está
dentro do `ZPageColumn`.

```dart
ZSafeSides(
  child: ListView(children: const [ZListRow(title: 'Escalas')]),
)
```

![ZSafeSides dentro do ZPageColumn](test/components/goldens/z_page_column.png)

### ZPageColumn

O corpo de uma tela de lista ou formulário: os lados seguros e a coluna de 720.

**Não use** na partitura, no teclado ou em qualquer tela que ocupa a largura
toda.

```dart
Scaffold(
  appBar: AppBar(title: const Text('Músicas')),
  body: ZPageColumn(
    child: ListView(children: const [ZListRow(title: 'Escalas')]),
  ),
)
```

![ZPageColumn](test/components/goldens/z_page_column.png)

### ZSection

O título serifado da seção, a legenda e o conteúdo. O título já é lido como
cabeçalho pelo leitor de tela.

**Não use** como título de diálogo nem para um texto solto que não abre um
bloco.

```dart
ZSection(
  title: 'Treinos',
  caption: 'Escolha por onde começar',
  child: ZCard(child: Text('Escalas e arpejos.')),
)
```

![ZSection](test/components/goldens/z_section.png)

### ZCard

O cartão do app, em quatro variantes: `plain`, `outlined`, `highlighted` e
`dashed`. Com `onTap`, o cartão inteiro é tocável.

**Não use** para uma linha de lista (é o `ZListRow`) nem para embrulhar a
partitura.

```dart
ZCard(
  onTap: () => abrirTreino(),
  child: const ZListRow(title: 'Escalas', subtitle: '5 minutos'),
)
```

![ZCard](test/components/goldens/z_card.png)

### ZListRow

Uma linha de lista com título, legenda e espaços para um widget à esquerda e
outro à direita. O fundo e o toque ficam no `Material` da própria linha.

**Não use** para uma configuração com interruptor ou deslizador (é o
`ZSettingRow`) nem para um cartão com blocos dentro.

A pegadinha do `ListTile.tileColor` (UX21 E3): o `tileColor` pinta o fundo
**fora** do recorte da rolagem, e a linha que rola passa por cima do cabeçalho.
O `ZListRow` já resolve isso com um `Material` próprio; não volte a usar
`ListTile(tileColor:)`.

```dart
ZListRow(
  title: 'Escalas',
  subtitle: '5 minutos',
  leading: const ZBadge(text: '3'),
  trailing: const Icon(Icons.chevron_right),
  onTap: () => abrirTreino(),
)
```

![ZListRow](test/components/goldens/z_list_row.png)

### ZSettingRow

Uma linha de configuração: interruptor (`.toggle`), número num intervalo
(`.slider`) ou escolha entre até quatro opções (`.choice`). O valor vem do
Cubit da tela; o componente não guarda nada.

**Não use** com mais de quatro opções (aí é uma tela ou um seletor próprio).

```dart
ZSettingRow.toggle(
  title: 'Metrônomo',
  subtitle: 'Marca o tempo enquanto você toca',
  value: state.metronomeOn,
  onToggle: cubit.setMetronome,
)
```

![ZSettingRow](test/components/goldens/z_setting_row.png)

### ZPill

A pastilha de situação: "conectado", "em teste", "feito", "erro". O ponto ou o
ícone e a borda levam a cor do tom.

**Não use** para um número (é o `ZBadge`) nem para uma frase longa.

```dart
const ZPill(label: 'Conectado', tone: ZTone.good)
```

![ZPill](test/components/goldens/z_pill.png)

### ZBadge

O selo quadrado de 48 com um texto curto: o passo (`7c`), um número. São quatro
tons: `strong` (o treino que o aluno continua), `soft` (com progresso),
`neutral` (sem começar, com a borda suave `borderSoft` para não sumir no fundo
da página) e `outline` (ainda não existe).

**Não use** com mais de três caracteres nem para uma situação com frase (é o
`ZPill`).

```dart
const ZBadge(text: '7c', tone: ZBadgeTone.strong)
```

![ZBadge](test/components/goldens/z_badge.png)

### ZStatTile

Um número grande com o rótulo e um ícone opcional: os minutos de hoje, as
rodadas limpas.

**Não use** para um número que faz parte de uma frase; aí é o `body` com
`bodyStrong`.

```dart
const ZStatTile(
  value: '12',
  label: 'minutos hoje',
  icon: Icons.timer_outlined,
)
```

![ZStatTile](test/components/goldens/z_stat_tile.png)

### ZBanner

Um aviso fixo na tela, com tom (`info`, `warning`, `error`) e ação opcional.
Não some sozinho.

**Não use** para uma mensagem curta que passa (é o `showZSnack`) nem empilhe
vários avisos na mesma tela.

```dart
ZBanner(
  tone: ZBannerTone.warning,
  message: 'O teclado desconectou.',
  actionLabel: 'Conectar',
  onAction: cubit.reconnect,
)
```

![ZBanner](test/components/goldens/z_banner.png)

### ZEmptyState

A lista vazia: ícone, frase e, se houver, a ação que enche a lista.

**Não use** quando a lista falhou ao carregar; aí é um `ZBanner` com "Tentar de
novo".

```dart
ZEmptyState(
  icon: Icons.library_music_outlined,
  message: 'Ainda não há músicas.',
  actionLabel: 'Acrescentar pasta',
  onAction: cubit.addFolder,
)
```

![ZEmptyState](test/components/goldens/z_empty_state.png)

### showZSnack

Uma mensagem curta, que some sozinha ("Música acrescentada."). Tira a que está
à vista antes.

**Não use** para um estado que dura: o `SnackBar` some e a pessoa perde a
informação.

Chame num `BlocListener` ou num `onPressed`, nunca no `builder`.

```dart
BlocListener<MusicCubit, MusicState>(
  listener: (context, state) {
    if (state.saved) showZSnack(context, 'Música acrescentada.');
  },
  child: const MusicScreen(),
)
```

![showZSnack](test/components/goldens/z_snack.png)

### showZConfirm

Pergunta e devolve `true` só se a pessoa confirmou. O botão de confirmar leva o
verbo ("Apagar", nunca "OK") e sai em `bad` quando a ação não se desfaz.

**Não use** para uma ação que se desfaz; aí é a ação "Desfazer" do
`showZSnack`.

Chame num `BlocListener` ou num `onPressed`, nunca no `builder`.

```dart
onPressed: () async {
  final ok = await showZConfirm(
    context,
    const ZConfirm(
      title: 'Apagar a música?',
      message: 'O progresso dela some.',
      confirmLabel: 'Apagar',
      destructive: true,
    ),
  );
  if (ok) cubit.delete();
},
```

![showZConfirm](test/components/goldens/z_confirm.png)

## Retorno ao usuário

| situação | use |
|---|---|
| Aconteceu agora e some | `showZSnack` |
| Estado que dura enquanto a tela está aberta | `ZBanner` |
| Antes de uma ação que não se desfaz | `showZConfirm` |
| Lista vazia, com a ação que a enche | `ZEmptyState` |

O `SnackBar` é para o passado ("salvei"). O `ZBanner` é para o presente ("o
teclado está desconectado"). O diálogo é para o futuro ("vou apagar?").

## Botões

Os botões são os do Material, com o tema do DS. **Não** se embrulham num
widget do pacote.

- `FilledButton`: o principal, **um por tela**.
- `OutlinedButton`: os outros.
- `TextButton`: ação leve, dentro de diálogo e aviso.
- `IconButton`: sempre com `tooltip`.

O rótulo é o verbo: "Apagar", nunca "OK". Ação destrutiva sempre com
`showZConfirm(..., destructive: true)`.

![Botões e controles](test/components/goldens/botoes_e_controles.png)

## Acessibilidade

- Contraste AA: 4,5:1 no texto e 3:1 em ícone e borda que informam.
- Alvo de toque de 48 (`context.zt.layout.minTouchTarget`).
- O texto cresce com a escala do sistema sem cortar. Nada de altura fixa numa
  caixa com texto.
- `Semantics(header: true)` nos títulos de seção; o `ZSection` já põe.
- `tooltip` em todo botão de ícone.

## Texto

- Escreva "professor" e "aluno", não "usuário" nem "docente".
- Frases curtas. Uma ideia por frase.
- Sem termo técnico desnecessário. Se precisa explicar, não é para a tela.
- O verbo no botão, não o substantivo: "Apagar", não "Exclusão".

As regras da revisão de telas estão em
`zywny-aprendizado/docs/plano/UX00-avaliacao-das-telas.md`.

## Fazer / Não fazer

Um botão principal por tela.

![Fazer: um botão principal](test/guide/goldens/fazer_um_principal.png)

Dois botões principais disputam a atenção.

![Não fazer: dois botões principais](test/guide/goldens/nao_fazer_dois_principais.png)

O cartão e a seção vêm dos tokens.

![Fazer: ZCard com ZSection](test/guide/goldens/fazer_zcard.png)

Um `Card` solto, com raio, cor e tamanho escritos à mão, sai diferente em cada
tela.

![Não fazer: Card solto](test/guide/goldens/nao_fazer_card_solto.png)

Antes de apagar, pergunte com o botão destrutivo em `bad`.

![Fazer: confirmar antes de apagar](test/guide/goldens/fazer_confirmar_destrutivo.png)

O teclado desconectado é um estado que dura: fica no `ZBanner`, com a ação.

![Fazer: ZBanner com ação](test/guide/goldens/fazer_banner.png)

O `SnackBar` some, e a pessoa perde o aviso de que o teclado continua
desconectado.

![Não fazer: SnackBar para um estado](test/guide/goldens/nao_fazer_snack_para_estado.png)

## O catálogo

O catálogo mostra cada componente nos seus estados, com o nome do widget ao
lado. São sete abas: **Tokens**, **Texto**, **Estrutura**, **Marcas**,
**Retorno**, **Botões** e **Formulários**.

Para abrir:

- no app: sete toques no cabeçalho de "Sobre o Zywny", em Configurações;
- no desktop: `Ctrl+Shift+D`;
- no app dos responsáveis, que não tem a tela "Sobre": só pelo atalho.

O roteiro de capturas tem um grupo próprio, o `p`:

```bash
tool/telas_todas.sh --plain-name "p:"
```

As fotos do catálogo ficam em `test/catalog/goldens/`:

![Catálogo: tokens](test/catalog/goldens/catalogo_tokens.png)

![Catálogo: estrutura](test/catalog/goldens/catalogo_estrutura.png)

![Catálogo: marcas](test/catalog/goldens/catalogo_marcas.png)

![Catálogo: retorno](test/catalog/goldens/catalogo_retorno.png)

![Catálogo: botões](test/catalog/goldens/catalogo_botoes.png)

![Catálogo: formulários](test/catalog/goldens/catalogo_formularios.png)

## A catraca de estilo

O `zywny-comum/tool/catraca_estilo.sh <repo>` (DS06) conta os valores soltos por
arquivo; arquivo novo com valor solto quebra o `just qualidade`.

## Acrescentar um componente

1. Até quatro variantes. Mais que isso é outro componente.
2. `StatelessWidget`, só apresentação. Nada de estado do app.
3. Cores, espaços, raios e texto pelos tokens.
4. Teste de widget e golden em `test/components/`.
5. Uma página ou um exemplar no catálogo.
6. A subseção neste guia: para que serve, quando não usar, exemplo e imagem.

O caso raro fica local na tela, usando os tokens. Nem tudo precisa virar
componente do pacote.
