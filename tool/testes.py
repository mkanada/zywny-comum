#!/usr/bin/env python3
"""A suíte inteira de um dos repositórios, com os testes leves agrupados.

O `flutter test` compila e abre um processo para cada arquivo, e isso custa mais
de 1 s por arquivo: em centenas deles, mais do que o próprio teste. Aqui os leves
vão juntos, em grupos gerados em `build/testes/`, cada arquivo num `group` com o
caminho dele (é o nome que aparece na falha). Nenhum arquivo sai do lugar, e
`flutter test <arquivo>` continua valendo.

Ficam sozinhos, no processo deles: os de widget (só uma partitura se desenha por
processo), os que tocam o Verovio, os que têm anotação de arquivo (`@Tags`) e os
demorados de `tool/testes_sozinhos.txt` (do repositório; opcional).

Uso: testes.py <repositório> [opções do flutter test]
     testes.py <repositório> <arquivos ou pastas> [opções]   (sem agrupar)

Usado pelo `just test` do zywny-aprendizado e pelo `testes_comum.sh` (a raiz do
zywny-comum).
"""

import os
import re
import sys
from pathlib import Path

# A partir da raiz do repositório, que é a pasta de trabalho.
GRUPOS = Path("build/testes")
LISTA = Path("tool/testes_sozinhos.txt")
POR_GRUPO = 30

SOZINHO = re.compile(
    r"testWidgets|verovio|render_helper|passage_player|music_support|^@",
    re.IGNORECASE | re.MULTILINE,
)
MAIN = re.compile(r"^void main\(\) *(\{|=>)", re.MULTILINE)


def leve(arquivo: Path, lista: set[str]) -> bool:
    if arquivo.as_posix() in lista:
        return False
    texto = arquivo.read_text(encoding="utf-8")
    return MAIN.search(texto) is not None and SOZINHO.search(texto) is None


def gravar_grupos(leves: list[Path]) -> list[str]:
    GRUPOS.mkdir(parents=True, exist_ok=True)
    for velho in GRUPOS.glob("grupo_*_test.dart"):
        velho.unlink()
    grupos = []
    for n, inicio in enumerate(range(0, len(leves), POR_GRUPO)):
        parte = leves[inicio : inicio + POR_GRUPO]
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
        destino = GRUPOS / f"grupo_{n:02}_test.dart"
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
    leves = [a for a in todos if leve(a, lista)]
    juntos = set(leves)
    sozinhos = [a.as_posix() for a in todos if a not in juntos]
    # Os demorados primeiro, para nenhum sobrar no fim com os outros núcleos parados.
    sozinhos.sort(key=lambda a: a not in lista)
    grupos = gravar_grupos(leves)
    print(
        f"{len(todos)} arquivos de teste: {len(sozinhos)} sozinhos e "
        f"{len(leves)} em {len(grupos)} grupos",
        file=sys.stderr,
        flush=True,
    )
    os.execvp("flutter", ["flutter", "test", *args, *sozinhos, *grupos])


if __name__ == "__main__":
    main()
