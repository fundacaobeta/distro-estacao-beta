#!/usr/bin/env python3
"""Gera a politica gerenciada do Chromium para o Bitwarden (sem rede, determinista).
Saida: JSON para /etc/chromium/policies/managed/beta-senhas.json
Uso: gerar.py --servidor https://senhas.exemplo.gov.br [--edicao comum|lite|escolar] [--atualizacao URL] [--bloquear-demais]
     gerar.py --edicao lite --componentes   (lista o que a edicao instala)
Decisao do dono (17/12): a extensao vai em toda edicao; o app desktop so na Comum.
O ID e o da extensao oficial na Chrome Web Store (confirmar na pagina da loja; ver ESTUDO.md)."""
import argparse, json, sys

ID_BITWARDEN = "nngceckbapebfimnlniiiahkandclblb"
LOJA = "https://clients2.google.com/service/update2/crx"
EDICOES = ("comum", "lite", "escolar")
APP_DESKTOP = {"comum": True, "lite": False, "escolar": False}  # decisao do dono, #70
CHAVES = ("base", "webVault", "api", "identity", "icons", "notifications", "events")  # managed_schema.json


def componentes(edicao):
    """O que a edicao instala. A extensao entra sempre; o app desktop so na Comum."""
    if edicao not in EDICOES:
        raise ValueError(f"edicao desconhecida: {edicao} (use {', '.join(EDICOES)})")
    return {"edicao": edicao, "extensao": True, "app_desktop": APP_DESKTOP[edicao]}


def gerar(servidor, atualizacao=LOJA, bloquear_demais=False, extra=None, edicao="comum"):
    """Politica do Chromium. E a mesma nas tres edicoes (so a extensao usa managed storage);
    a edicao so e validada aqui. A politica do app desktop (BITWARDEN_NO_UPDATER) vem do pacote."""
    componentes(edicao)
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
    p.add_argument("--servidor")
    p.add_argument("--atualizacao", default=LOJA)
    p.add_argument("--bloquear-demais", action="store_true")
    p.add_argument("--edicao", default="comum", choices=EDICOES)
    p.add_argument("--componentes", action="store_true")
    a = p.parse_args()
    try:
        if a.componentes:
            print(json.dumps(componentes(a.edicao), indent=2, sort_keys=True))
        else:
            if not a.servidor:
                sys.exit("erro: --servidor e obrigatorio")
            print(json.dumps(gerar(a.servidor, a.atualizacao, a.bloquear_demais, edicao=a.edicao), indent=2, sort_keys=True))
    except ValueError as e:
        sys.exit(f"erro: {e}")
