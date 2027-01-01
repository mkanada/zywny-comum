#!/usr/bin/env python3
"""A suíte inteira de um dos repositórios, com os testes leves agrupados.

O `flutter test` compila e abre um processo para cada arquivo, e isso custa mais
de 1 s por arquivo: em centenas deles, mais do que o próprio teste. Aqui os leves
vão juntos, em grupos gerados em `build/testes/`, cada arquivo num `group` com o
caminho dele (é o nome que aparece na falha). Nenhum arquivo sai do lugar, e
`flutter test <arquivo>` continua valendo.

Os de widget e os outros vão em grupos separados: o primeiro `testWidgets` inicia o
binding de teste, que vale para o processo inteiro. Ficam sozinhos, no processo deles:
os de widget que usam o Verovio, direto ou por um arquivo de apoio (um desenho que não
acaba prende a fila do Verovio para quem vem depois); os que comparam imagens (o
caminho do golden é relativo ao arquivo que roda); os que têm anotação de arquivo
(`@Tags`); e os de `tool/testes_sozinhos.txt` (do repositório; opcional): os demorados e
os que não convivem com outros.

Uso: testes.py <repositório> [opções do flutter test]
     testes.py <repositório> <arquivos ou pastas> [opções]   (sem agrupar)

Usado pelo `just test` do zywny-aprendizado e do zywny-musicas, pelo `just tudo` e
pelo `testes_comum.sh` (a raiz do zywny-comum).
"""

import os
import re
import sys
from pathlib import Path

# A partir da raiz do repositório, que é a pasta de trabalho.
GRUPOS = Path("build/testes")
LISTA = Path("tool/testes_sozinhos.txt")
POR_GRUPO = 20

SOZINHO = re.compile(r"matchesGoldenFile|^@", re.MULTILINE)
VEROVIO = re.compile(
    r"verovio|render_helper|passage_player|music_support", re.IGNORECASE
)
MAIN = re.compile(r"^void main\(\) *(\{|=>)", re.MULTILINE)
IMPORT = re.compile(r"^(?:import|export) '([^':]+\.dart)'", re.MULTILINE)


def usa_verovio(arquivo: Path, vistos: set[Path]) -> bool:
    """Se o teste, ou um arquivo de apoio que ele importa, usa o Verovio."""
    arquivo = Path(os.path.normpath(arquivo))
    if arquivo in vistos or not arquivo.exists():
        return False
    vistos.add(arquivo)
    texto = arquivo.read_text(encoding="utf-8")
    return VEROVIO.search(texto) is not None or any(
        usa_verovio(arquivo.parent / importado, vistos)
        for importado in IMPORT.findall(texto)
    )


def tipo(arquivo: Path, lista: set[str]) -> str:
    """O grupo do arquivo: `tela` (widget), `outros` ou `sozinho`."""
    if arquivo.as_posix() in lista:
        return "sozinho"
    texto = arquivo.read_text(encoding="utf-8")
    if MAIN.search(texto) is None or SOZINHO.search(texto) is not None:
        return "sozinho"
    if "testWidgets" not in texto:
        return "outros"
    return "sozinho" if usa_verovio(arquivo, set()) else "tela"


def gravar_grupos(nome: str, leves: list[Path]) -> list[str]:
    grupos = []
    quantos = -(-len(leves) // POR_GRUPO)
    for n in range(quantos):
        # Intercalado: os vizinhos de uma pasta pesada não caem todos no mesmo grupo.
        parte = leves[n::quantos]
        linhas = [
            "// Gerado por zywny-comum/tool/testes.py; não edite.",
            "import 'package:flutter_test/flutter_test.dart';",
            *(f"import '../../{a.as_posix()}' as t{i};" for i, a in enumerate(parte)),
            "",
            "void main() {",
            *(f"  group('{a.as_posix()}', t{i}.main);" for i, a in enumerate(parte)),
            "}",
            "",
        ]
        destino = GRUPOS / f"grupo_{nome}_{n:02}_test.dart"
        destino.write_text("\n".join(linhas), encoding="utf-8")
        grupos.append(destino.as_posix())
    return grupos


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    os.chdir(sys.argv[1])
    args = sys.argv[2:]
    if any(Path(a).exists() for a in args):
        os.execvp("flutter", ["flutter", "test", *args])

    texto = LISTA.read_text(encoding="utf-8") if LISTA.exists() else ""
    lista = {
        linha.strip()
        for linha in texto.splitlines()
        if linha.strip() and not linha.startswith("#")
    }
    sumidos = sorted(a for a in lista if not Path(a).exists())
    if sumidos:
        sys.exit(f"{LISTA.name}: não existe(m) mais: {', '.join(sumidos)}")

    todos = sorted(Path("test").rglob("*_test.dart"))
    por_tipo: dict[str, list[Path]] = {"sozinho": [], "tela": [], "outros": []}
    for a in todos:
        por_tipo[tipo(a, lista)].append(a)
    GRUPOS.mkdir(parents=True, exist_ok=True)
    for velho in GRUPOS.glob("grupo_*_test.dart"):
        velho.unlink()
    grupos = [g for t in ("outros", "tela") for g in gravar_grupos(t, por_tipo[t])]
    sozinhos = [a.as_posix() for a in por_tipo["sozinho"]]
    # Os demorados e os grupos primeiro, para nenhum sobrar no fim com os outros
    # núcleos parados.
    demorados = [a for a in sozinhos if a in lista]
    curtos = [a for a in sozinhos if a not in lista]
    print(
        f"{len(todos)} arquivos de teste: {len(sozinhos)} sozinhos e "
        f"{len(todos) - len(sozinhos)} em {len(grupos)} grupos",
        file=sys.stderr,
        flush=True,
    )
    os.execvp("flutter", ["flutter", "test", *args, *demorados, *grupos, *curtos])


if __name__ == "__main__":
    main()
