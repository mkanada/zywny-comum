# zywny-comum

Núcleo compartilhado pelos dois apps do zywny:

- **zywny-musicas** — bibliotecas `.zywny` (músicas), partitura, treino.
- **zywny-aprendizado** — cursos e lições, exercícios, leitura à vista.

Este repositório não é um app. É o pacote Dart `zywny_comum` (em `lib/`) mais
os pacotes que ele usa:

| Pasta | O que é |
|---|---|
| `lib/` | partitura (`render/`), prática e MIDI (`practice/`, `midi/`), som (`audio/`), configurações (`settings/`), interface (`ui/`), trilha (`trail/`), sobre (`about/`), pacotes recebidos do sistema (`incoming/`) e três telas comuns em `app/` |
| `lib/leitura/` | o exercício "Leitura pela música" (camadas, trechos, etapas e a volta na hora), ver abaixo |
| `packages/` | `zywny_music`, `zywny_course_format`, `zywny_audio`, `zywny_midi`, `zywny_library`, `zywny_auth`, `zywny_diag` (workspace Dart) |
| `score_bridge/` | parser do `.vsb` e `ScenePainter` |
| `native/zywny_audio/` | motor de áudio em Rust (`libzywny_audio`) |
| `web_src/` | motor de áudio para a Web (JavaScript) |
| `tool/` | scripts de build do Verovio e do motor de áudio |

## Como os apps usam

Cada app aponta para este repositório com um caminho ao lado dele:

```
../zywny-comum        # este repositório
../verovio_flutter_bridge   # o Verovio (como antes)
```

O `pubspec.yaml` de cada app declara `zywny_comum` e os pacotes que importa
direto (Dart não resolve dependência transitiva em imports). Os scripts de
build leem `ZYWNY_COMUM` (padrão `../zywny-comum`) e escrevem a saída na pasta
do app que os chamou.

## Leitura pela música (`lib/leitura/`)

O exercício "Leitura pela música" existe só aqui, em `lib/leitura/` (o medidor, a trilha,
o motor da rodada, as peças da tela e a tela base). O `zywny-aprendizado` e o
`zywny-musicas` o usam, e uma correção aqui vale para os dois. Não há cópia: a catraca
`tool/catraca_copias.sh`, que o `just qualidade` do aprendizado roda, falha se um arquivo
de `lib/` de um app existir também em `lib/leitura/`. As pastas têm os nomes de sempre
(`music_track/`, `music_reading/`, `course/`).

Ficaram no aprendizado: a coleção "Minhas músicas" (escolher pasta, importar arquivos,
guardar as medidas ao lado deles), o aluno virtual, as perguntas e as grades de acordes,
as frases do aluno, e a lição do curso como origem da rodada. Eles se ligam ao que é daqui
por ganchos: `CourseRoundCubit` estende `ExerciseRoundCubit` e `CourseExerciseScreen`
estende `ExerciseScreen` (os `@protected` são os pontos de encaixe); `CourseScreenDeps`
estende `ExerciseDeps`, cujo `exerciseScreen` abre a tela; e `SightLayersStore` implementa
`MusicLayersStore`, que guarda a conta das camadas no aparelho.

Para abrir a trilha de uma música: um `MusicCatalog` com ela, `refresh()`, um
`DepsDeExercicio` (som e entrada MIDI) e a `MusicSongScreen`. O exemplo é
`zywny-musicas/lib/app/leitura/`. Os testes ficam em `test/leitura/`.

## Testes

- `flutter analyze` e `tool/testes.py .` na raiz: testes dos widgets e da lógica
  compartilhada (`test/`), com os leves agrupados num processo só (o `flutter test` faz
  o mesmo sem agrupar). `tool/testes_comum.sh` roda também os pacotes.
- Dentro de `packages/*` e `score_bridge/`: `flutter test` ou `dart test`,
  conforme o pacote.
- `test/fixtures/*.vsb` e `score_bridge/test/fixtures/` são exportações do
  corpus do Verovio. Ficam versionadas (como no zywny original): um clone
  limpo roda os testes de render e de `score_bridge` sem copiar nada.

## Fontes

As fontes Cormorant Garamond e Instrument Sans ficam em `assets/fonts/` e são
declaradas aqui. Os apps não as redeclaram.
