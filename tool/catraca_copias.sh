#!/usr/bin/env bash
# Catraca de cópias (leitura única, passo 19): confere que nenhum arquivo .dart de
# lib/ deste app existe também em lib/leitura/ do zywny-comum, pelo mesmo caminho
# relativo (lib/x/y.dart do app e lib/leitura/x/y.dart daqui). O exercício "Leitura
# pela música" mora só no zywny-comum: um arquivo nos dois lados vira duas versões
# que divergem, e uma correção num lado não chega ao outro.
#
#   tool/catraca_copias.sh <raiz-do-app>
#
# A pasta do zywny-comum é a deste script (tool/ fica na raiz dele), então não
# depende do caminho do app. Conta os .dart de lib/leitura/ (sem build, .dart_tool,
# .git, node_modules nem .pub-cache), como o campo `pares` da régua.
#
# Sai com 0 e diz que não há cópias se nenhum caminho existe nos dois lados. Sai com
# 1 e lista os caminhos se algum existe: a cópia deste app se apaga, e o que falta
# (ganchos, perguntas, grade) fica em outro arquivo daqui. Não há exceção.

set -euo pipefail

uso() {
  echo "uso: $0 <raiz-do-app>" >&2
  exit 2
}

[ $# -eq 1 ] || uso
raiz="$1"
[ -d "$raiz/lib" ] || { echo "catraca_copias: não há lib/ em $raiz" >&2; exit 2; }
raiz="$(cd "$raiz" && pwd)"
comum="$(cd "$(dirname "$0")/.." && pwd)"
base="$comum/lib/leitura"

total=0
copias=()
if [ -d "$base" ]; then
  while IFS= read -r -d '' f; do
    rel="${f#"$base"/}"
    total=$((total + 1))
    if [ -f "$raiz/lib/$rel" ]; then
      copias+=("lib/$rel")
    fi
  done < <(find "$base" \( -name .dart_tool -o -name build -o -name .git \
      -o -name node_modules -o -name .pub-cache \) -prune \
      -o -type f -name '*.dart' -print0 | LC_ALL=C sort -z)
fi

if [ ${#copias[@]} -eq 0 ]; then
  echo "catraca de cópias: não há cópias entre lib/ deste app e lib/leitura/ do zywny-comum ($total arquivos conferidos)"
  exit 0
fi

echo "catraca de cópias: ${#copias[@]} arquivo(s) existem nos dois lados:"
printf '  %s\n' "${copias[@]}"
echo "catraca de cópias: falhou. O exercício mora só em zywny-comum/lib/leitura/: apague a cópia deste app." >&2
exit 1
