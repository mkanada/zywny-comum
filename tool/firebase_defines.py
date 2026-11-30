#!/usr/bin/env python3
"""A configuração do projeto no Firebase vira flags de build (D03).

O projeto no Firebase (plano Spark) é criado no console; os valores dele
(apiKey, projectId, os app_id do Android e da Web, o OAuth Client ID do
"Desktop" e o server_client_id do Android) ficam em `keys/firebase.json`,
**fora do git** — como as chaves das bibliotecas. Este script lê esse
arquivo e imprime as flags `--dart-define` que o app entende.

    tool/firebase_defines.py [ARQ.json]                       imprime as flags
    tool/firebase_defines.py [ARQ.json] --check               diz o que falta
    tool/firebase_defines.py [ARQ.json] --flavor aluno        as flags do app aluno
    tool/firebase_defines.py [ARQ.json] --flavor professor --web
                                                              as flags da Web do professor

Cada app do TC00 (`aprendizado`, `aluno`, `professor`, `responsaveis`) tem o
seu app Android no Firebase. Por isso o arquivo tem um bloco `apps`, com um
objeto por flavor, que **sobrepõe** os valores de topo para aquele app:

    {
      "apiKey": "...", "appIdAndroid": "...", ...      (valores de hoje: o aprendizado)
      "apps": {
        "aluno":        {"appIdAndroid": "..."},
        "professor":    {"appIdAndroid": "...", "appIdWeb": "...", "apiKeyWeb": "..."},
        ...
      }
    }

- Sem `--flavor`, sai o que sai hoje (os valores de topo): o `zywny-musicas` e
  as receitas sem flavor não mudam. Com `--flavor`, o flavor tem de estar em
  `apps` (senão o script sai com 2 e uma mensagem; sem o arquivo, sai vazio,
  como sem flavor).
- `--web` usa `apiKeyWeb` como `ZYWNY_FIREBASE_API_KEY` (a chave de navegador do
  app Web; a Android não serve no navegador). Sem `apiKeyWeb`, fica a `apiKey`.
  A `apiKeyWeb` só existe no flavor da Web (hoje, o professor).

Sem o arquivo (ou sem um valor), a flag correspondente não sai: o app
compila do mesmo jeito e abre **sem** o portão da conta (é assim que os
testes e o roteiro `just telas` rodam).

Os nomes dos valores no JSON e as flags:

    apiKey                 ZYWNY_FIREBASE_API_KEY
    projectId              ZYWNY_FIREBASE_PROJECT_ID
    messagingSenderId      ZYWNY_FIREBASE_MESSAGING_SENDER_ID
    appIdAndroid           ZYWNY_FIREBASE_APP_ID_ANDROID
    appIdWeb               ZYWNY_FIREBASE_APP_ID_WEB
    authDomain             ZYWNY_FIREBASE_AUTH_DOMAIN
    storageBucket          ZYWNY_FIREBASE_STORAGE_BUCKET
    measurementId          ZYWNY_FIREBASE_MEASUREMENT_ID
    googleClientId         ZYWNY_GOOGLE_CLIENT_ID
    googleServerClientId   ZYWNY_GOOGLE_SERVER_CLIENT_ID
    apiKeyWeb              (só com --web, vira apiKey)
"""

import argparse
import json
import sys
from pathlib import Path

# O valor no JSON e a flag que o app lê.
VALUES = {
    "apiKey": "ZYWNY_FIREBASE_API_KEY",
    "projectId": "ZYWNY_FIREBASE_PROJECT_ID",
    "messagingSenderId": "ZYWNY_FIREBASE_MESSAGING_SENDER_ID",
    "appIdAndroid": "ZYWNY_FIREBASE_APP_ID_ANDROID",
    "appIdWeb": "ZYWNY_FIREBASE_APP_ID_WEB",
    "authDomain": "ZYWNY_FIREBASE_AUTH_DOMAIN",
    "storageBucket": "ZYWNY_FIREBASE_STORAGE_BUCKET",
    "measurementId": "ZYWNY_FIREBASE_MEASUREMENT_ID",
    "googleClientId": "ZYWNY_GOOGLE_CLIENT_ID",
    "googleServerClientId": "ZYWNY_GOOGLE_SERVER_CLIENT_ID",
}

# O que é preciso para cada plataforma (D03): no Android e na Web o SDK do
# Firebase; no desktop, o login pelo navegador do sistema.
OBRIGATORIOS = {
    "android": [
        "apiKey",
        "projectId",
        "messagingSenderId",
        "appIdAndroid",
        "googleServerClientId",
    ],
    "web": ["apiKey", "projectId", "messagingSenderId", "appIdWeb"],
    "desktop": ["apiKey", "googleClientId"],
}


def _le(path: Path) -> dict:
    if not path.exists():
        return {}
    try:
        with path.open(encoding="utf-8") as arquivo:
            dados = json.load(arquivo)
    except (OSError, ValueError) as erro:
        print(f"{path}: não deu para ler ({erro})", file=sys.stderr)
        return {}
    return dados if isinstance(dados, dict) else {}


def valores_do_app(dados: dict, flavor: str | None, web: bool) -> dict:
    """Os valores que valem para o app (e a plataforma), já sobrepostos.

    Lança `KeyError` quando o flavor não está em `apps` (e o arquivo tem dados).
    """
    valores = {nome: v for nome, v in dados.items() if nome != "apps"}
    if flavor and dados:
        apps = dados.get("apps")
        if not isinstance(apps, dict) or flavor not in apps:
            raise KeyError(flavor)
        valores.update(apps[flavor] or {})
    if web and valores.get("apiKeyWeb"):
        valores["apiKey"] = valores["apiKeyWeb"]
    return valores


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("arquivo", nargs="?", default="keys/firebase.json")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--flavor", default=None)
    parser.add_argument("--web", action="store_true")
    opcoes = parser.parse_args(argv[1:])

    path = Path(opcoes.arquivo)
    dados = _le(path)
    try:
        valores = valores_do_app(dados, opcoes.flavor, opcoes.web)
    except KeyError as erro:
        print(
            f"{path}: o flavor {erro.args[0]} não está em \"apps\" "
            "(ver tool/firebase_defines.py, no topo)",
            file=sys.stderr,
        )
        return 2

    if opcoes.check:
        rotulo = f" (flavor {opcoes.flavor}{', web' if opcoes.web else ''})" if opcoes.flavor else ""
        print(f"configuração do Firebase em {path}{rotulo}:")
        if not path.exists():
            print("  o arquivo não existe (o app vai abrir sem o portão)")
        for nome, flag in VALUES.items():
            if valores.get(nome):
                print(f"  ok       {nome} -> {flag}")
            else:
                print(f"  faltando {nome} -> {flag}")
        for plataforma, nomes in OBRIGATORIOS.items():
            # A Web usa a chave de navegador (apiKeyWeb); as outras, a do Android.
            base = valores_do_app(dados, opcoes.flavor, plataforma == "web")
            faltando = [n for n in nomes if not base.get(n)]
            if faltando:
                print(f"  {plataforma}: falta {', '.join(faltando)}")
            else:
                print(f"  {plataforma}: completa")
        return 0

    flags = []
    for nome, flag in VALUES.items():
        valor = valores.get(nome)
        if valor:
            flags.append(f"--dart-define={flag}={valor}")
    if flags:
        print(" ".join(flags))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
