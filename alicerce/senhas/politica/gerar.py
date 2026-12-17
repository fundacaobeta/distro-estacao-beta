#!/usr/bin/env python3
"""Gera a politica gerenciada do Chromium para o Bitwarden (sem rede, determinista).
Saida: JSON para /etc/chromium/policies/managed/beta-senhas.json
Uso: gerar.py --servidor https://senhas.exemplo.gov.br [--atualizacao URL] [--bloquear-demais]
O ID e o da extensao oficial na Chrome Web Store (confirmar na pagina da loja; ver ESTUDO.md)."""
import argparse, json, sys

ID_BITWARDEN = "nngceckbapebfimnlniiiahkandclblb"
LOJA = "https://clients2.google.com/service/update2/crx"
CHAVES = ("base", "webVault", "api", "identity", "icons", "notifications", "events")  # managed_schema.json


def gerar(servidor, atualizacao=LOJA, bloquear_demais=False, extra=None):
    if not servidor.startswith("https://"):
        raise ValueError("o servidor de senhas precisa ser https://")
    ambiente = {"base": servidor.rstrip("/")}
    for k, v in (extra or {}).items():
        if k not in CHAVES:
            raise ValueError(f"chave fora do esquema da extensao: {k}")
        ambiente[k] = v
    pol = {"ExtensionInstallForcelist": [f"{ID_BITWARDEN};{atualizacao}"],
           "PasswordManagerEnabled": False}  # recomendado na doc do Bitwarden (um gerenciador so)
    if bloquear_demais:
        # A TI libera so o catalogo. A forcelist tem precedencia sobre a blocklist.
        pol["ExtensionInstallBlocklist"] = ["*"]
    pol["3rdparty"] = {"extensions": {ID_BITWARDEN: {"environment": ambiente}}}
    return pol


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--servidor", required=True)
    p.add_argument("--atualizacao", default=LOJA)
    p.add_argument("--bloquear-demais", action="store_true")
    a = p.parse_args()
    try:
        print(json.dumps(gerar(a.servidor, a.atualizacao, a.bloquear_demais), indent=2, sort_keys=True))
    except ValueError as e:
        sys.exit(f"erro: {e}")
