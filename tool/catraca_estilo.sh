#!/usr/bin/env bash
# Catraca de estilo (DS06): conta, por arquivo de lib/, os valores soltos de cor,
# fonte, raio e espaço que deviam vir dos tokens do zywny_ui, e garante que eles
# não cresçam. Desenho igual ao da catraca do relógio (tool/catraca_relogio.sh).
#
#   tool/catraca_estilo.sh <raiz-do-repo> [--gravar]
#
# Conta seis padrões: Color(0x (CO); Colors.<nome>, menos Colors.transparent (CS);
# fontSize: com número (FS); BorderRadius.circular( com número (BR);
# SizedBox(height: ou SizedBox(width: com número (SB); e as constantes antigas da
# paleta, kInk, kAccent, kSurface… (K). Confere os .dart de lib/ da raiz, de
# packages/*, de score_bridge/ e de apps/* (sem .dart_tool, build e *.g.dart)
# contra tool/catraca_estilo.txt, uma linha por arquivo com algum contador acima
# de zero:
#
#   lib/foo/bar.dart CO=0 CS=2 FS=1 BR=0 SB=3 K=4
#   lib/ui/brand.dart CO=5 CS=0 FS=0 BR=1 SB=0 K=0 # exceção: a marca não muda com tema
#
# Não contam as linhas que são só comentário (// ou ///). A exceção de propósito
# (o teclado de piano, o seletor de cores, a marca, os próprios tokens) leva
# `# exceção: <motivo>` na linha do registro; o --gravar a mantém.
#
# Sai com 1 se um arquivo novo aparece com valor solto, ou se um contador sobe.
# Se um contador desce, avisa e sai com 0, pedindo para baixar o registro com
# --gravar (o registro só desce). Com --gravar, reescreve o registro com os
# números atuais.

set -euo pipefail

uso() {
  echo "uso: $0 <raiz-do-repo> [--gravar]" >&2
  exit 2
}

gravar=0
raiz=""
for arg in "$@"; do
  case "$arg" in
    --gravar) gravar=1 ;;
    -*) uso ;;
    *)
      [ -z "$raiz" ] || uso
      raiz="$arg"
      ;;
  esac
done
[ -n "$raiz" ] || uso
[ -d "$raiz" ] || { echo "catraca: pasta não existe: $raiz" >&2; exit 2; }
raiz="$(cd "$raiz" && pwd)"
registro="$raiz/tool/catraca_estilo.txt"

# Os .dart de lib/ da raiz, dos pacotes, do score_bridge e dos apps, com o
# caminho relativo à raiz, em ordem.
arquivos() {
  local pasta
  for pasta in "$raiz/lib" "$raiz"/packages/*/lib "$raiz/score_bridge/lib" "$raiz"/apps/*/lib; do
    [ -d "$pasta" ] || continue
    find "$pasta" \( -name .dart_tool -o -name build \) -prune -o \
      -type f -name '*.dart' ! -name '*.g.dart' -print
  done | LC_ALL=C sort | while IFS= read -r f; do
    echo "${f#"$raiz"/}"
  done
}

# Quantas vezes o padrão (grep -P) aparece no texto da entrada.
# $1: o padrão.
conta() {
  { grep -o -P -- "$1" || true; } | wc -l | tr -d ' '
}

# Imprime "CO CS FS BR SB K" do arquivo $1 (caminho completo). As linhas de
# comentário não contam.
contadores() {
  local arq="$1" texto
  texto="$({ grep -v -E '^[[:space:]]*//' -- "$arq" || true; })"
  local co cs fs br sb k
  co=$(printf '%s\n' "$texto" | conta 'Color\(0x')
  cs=$(printf '%s\n' "$texto" | conta '(?<![A-Za-z0-9_])Colors\.(?!transparent\b)[A-Za-z_]\w*')
  fs=$(printf '%s\n' "$texto" | conta 'fontSize:\s*[0-9]')
  br=$(printf '%s\n' "$texto" | conta 'BorderRadius\.circular\(\s*[0-9]')
  sb=$(printf '%s\n' "$texto" | conta 'SizedBox\(\s*(height|width):\s*[0-9]')
  k=$(printf '%s\n' "$texto" | conta '\bk(Ink|InkCaption|InkMuted|IconQuiet|Accent|AccentDark|AccentSoftBg|GoodColor|OkColor|BadColor|LowScoreColor|ScoreNeverColor|LibraryBg|LibraryCardBg|Surface|PanelSideBg|ChipBg|Border|BorderSoft|BorderPanel|Scrim)\b')
  echo "$co $cs $fs $br $sb $k"
}

# Escreve os seis contadores na ordem CO CS FS BR SB K.
formata() {
  printf 'CO=%s CS=%s FS=%s BR=%s SB=%s K=%s' "$@"
}

# Estado atual e registrado, por caminho relativo: "CO CS FS BR SB K".
declare -A ATU=()
declare -A REG=()
declare -A EXC=()

while IFS= read -r rel; do
  read -r co cs fs br sb k <<<"$(contadores "$raiz/$rel")"
  if (( co + cs + fs + br + sb + k > 0 )); then
    ATU[$rel]="$co $cs $fs $br $sb $k"
  fi
done < <(arquivos)

re='^([^ ]+) CO=([0-9]+) CS=([0-9]+) FS=([0-9]+) BR=([0-9]+) SB=([0-9]+) K=([0-9]+)[ ]*$'
if [ -f "$registro" ]; then
  while IFS= read -r linha || [ -n "$linha" ]; do
    case "$linha" in
      ''|'#'*) continue ;;
    esac
    exc=""
    if [[ "$linha" == *" # exceção:"* ]]; then
      exc="${linha#*" # exceção:"}"
      exc="${exc# }"
      linha="${linha%%" # exceção:"*}"
    fi
    if [[ ! "$linha" =~ $re ]]; then
      echo "catraca: linha inválida em ${registro#"$raiz"/}: $linha" >&2
      exit 2
    fi
    p="${BASH_REMATCH[1]}"
    REG[$p]="${BASH_REMATCH[2]} ${BASH_REMATCH[3]} ${BASH_REMATCH[4]} ${BASH_REMATCH[5]} ${BASH_REMATCH[6]} ${BASH_REMATCH[7]}"
    EXC[$p]="$exc"
  done < "$registro"
fi

if [ "$gravar" -eq 1 ]; then
  mkdir -p "$(dirname "$registro")"
  tmp="$registro.novo"
  {
    for p in "${!ATU[@]}"; do
      read -r -a av <<<"${ATU[$p]}"
      linha="$p $(formata "${av[@]}")"
      if [ -n "${EXC[$p]:-}" ]; then
        linha="$linha # exceção: ${EXC[$p]}"
      fi
      echo "$linha"
    done | LC_ALL=C sort
  } > "$tmp"
  mv "$tmp" "$registro"
  echo "registro gravado: ${#ATU[@]} arquivos em ${registro#"$raiz"/}"
  exit 0
fi

if [ ! -f "$registro" ]; then
  echo "catraca: falta ${registro#"$raiz"/}; rode com --gravar para criá-lo" >&2
  exit 1
fi

# Totais atuais, para a linha de OK.
tot=(0 0 0 0 0 0)
for p in "${!ATU[@]}"; do
  read -r -a av <<<"${ATU[$p]}"
  for i in 0 1 2 3 4 5; do
    tot[i]=$(( tot[i] + av[i] ))
  done
done
resumo="$(formata "${tot[@]}")"

mais=()
menos=()
while IFS= read -r p; do
  [ -n "$p" ] || continue
  read -r -a rv <<<"${REG[$p]:-0 0 0 0 0 0}"
  read -r -a av <<<"${ATU[$p]:-0 0 0 0 0 0}"
  acima=0
  abaixo=0
  for i in 0 1 2 3 4 5; do
    if (( av[i] > rv[i] )); then acima=1; fi
    if (( av[i] < rv[i] )); then abaixo=1; fi
  done
  detalhe="  $p  registrado: $(formata "${rv[@]}")  agora: $(formata "${av[@]}")"
  if [ "$acima" -eq 1 ]; then mais+=("$detalhe"); fi
  if [ "$abaixo" -eq 1 ]; then menos+=("$detalhe"); fi
done < <(printf '%s\n' "${!ATU[@]}" "${!REG[@]}" | LC_ALL=C sort -u)

if [ ${#mais[@]} -eq 0 ] && [ ${#menos[@]} -eq 0 ]; then
  echo "catraca de estilo ok (${#ATU[@]} arquivos; $resumo)"
  exit 0
fi

status=0
if [ ${#mais[@]} -gt 0 ]; then
  echo "catraca de estilo: valor solto acima do registro (use os tokens do zywny_ui: context.zt; ou marque a exceção no registro com # exceção: <motivo>):"
  printf '%s\n' "${mais[@]}"
  status=1
fi
if [ ${#menos[@]} -gt 0 ]; then
  echo "aviso: há valores soltos a menos do que o registro (o registro ficou para trás). Atualize com tool/catraca_estilo.sh <raiz> --gravar. Arquivos:"
  printf '%s\n' "${menos[@]}"
fi
if [ ${#mais[@]} -gt 0 ]; then
  echo "catraca de estilo: $resumo"
fi
exit "$status"
