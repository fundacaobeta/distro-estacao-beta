#!/usr/bin/env python3
"""Renderiza os artefatos do tenant a partir da composicao validada.

    python renderizar.py --tenant DIR --saida DIR [--nucleo DIR] [--so chromium,desktop,identidade,...]

Renderizadores (cada um e deterministico: mesma entrada, mesmos bytes):
    chromium   politicas gerenciadas do Chromium por secretaria  (chama estacao/politicas/chromium/render.py)
    desktop    dconf, Xfce (xfconf e Kiosk) e KDE Kiosk por secretaria
    identidade sssd.conf, krb5.conf, sudoers e pam-config da estacao (por grupo do diretorio)
    keycloak   realm e clientes OIDC no formato do keycloak-config-cli
    opentofu   tenant.auto.tfvars.json e o JSON Schema do arquivo
    perfis     modulos e pacotes de cada perfil em uso

A saida inclui `renderizados.json` com o sha256 de cada arquivo. Nada e escrito se a
validacao do tenant falhar ou se alguma saida tiver padrao de segredo.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import sys
from pathlib import Path

import chromium
import desktop
import identidade
import keycloak
import pacotes
import tfvars
from comum import RAIZ_REPO, Contexto, ErroRender, json_bytes

import compor
import validar

RENDERIZADORES = {
    "chromium": chromium.renderizar,
    "desktop": desktop.renderizar,
    "identidade": identidade.renderizar,
    "keycloak": keycloak.renderizar,
    "opentofu": tfvars.renderizar,
    "perfis": pacotes.renderizar,
}


def renderizar_tudo(comp: compor.Composicao, so: list[str] | None = None, raiz_repo: Path = RAIZ_REPO,
                    tema_id: str | None = None, tema_update_url: str | None = None) -> tuple[dict[str, bytes], list[str]]:
    """Devolve (arquivos, avisos). `arquivos` mapeia caminho relativo -> bytes."""
    escolhidos = so or sorted(RENDERIZADORES)
    desconhecidos = sorted(set(escolhidos) - set(RENDERIZADORES))
    if desconhecidos:
        raise ErroRender(f"renderizador desconhecido: {', '.join(desconhecidos)} (validos: {', '.join(sorted(RENDERIZADORES))})")
    ctx = Contexto(comp, raiz_repo=raiz_repo, tema_id=tema_id, tema_update_url=tema_update_url)
    arquivos: dict[str, bytes] = {}
    for nome in escolhidos:
        for caminho, dados in RENDERIZADORES[nome](ctx).items():
            if caminho in arquivos:
                raise ErroRender(f"o renderizador {nome} repetiu o arquivo {caminho}")
            arquivos[caminho] = dados
    achados: list[str] = []
    for caminho, dados in arquivos.items():
        achados += validar.varrer_texto(dados.decode("utf-8", errors="replace"), caminho)
    if achados:
        raise ErroRender("padrao de segredo ou dado pessoal na saida; nada foi gravado:\n  - " + "\n  - ".join(achados))
    arquivos["renderizados.json"] = json_bytes({
        "esquema": "beta.renderizados/v1",
        "tenant": comp.orgao["orgao"],
        "nucleo": {"versao": comp.nucleo_versao, "sha256": comp.nucleo_hash},
        "arquivos": {c: hashlib.sha256(d).hexdigest() for c, d in sorted(arquivos.items())},
    })
    return arquivos, ctx.avisos


def gravar(arquivos: dict[str, bytes], saida: Path) -> None:
    for caminho, dados in sorted(arquivos.items()):
        destino = saida / caminho
        destino.parent.mkdir(parents=True, exist_ok=True)
        destino.write_bytes(dados)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--tenant", type=Path, required=True)
    ap.add_argument("--saida", type=Path, required=True)
    ap.add_argument("--nucleo", type=Path, default=compor.raiz_config() / "nucleo")
    ap.add_argument("--so", help="lista de renderizadores separada por virgula")
    ap.add_argument("--tema-id", help="ID da extensao do tema Beta (do empacotar-tema.sh)")
    ap.add_argument("--tema-update-url")
    ap.add_argument("--hoje", help="AAAA-MM-DD, para a validade das excecoes (padrao: hoje)")
    a = ap.parse_args(argv)
    hoje = dt.date.fromisoformat(a.hoje) if a.hoje else dt.date.today()
    rel, comp = validar.validar_tenant(a.tenant, a.nucleo, hoje)
    if not rel.ok or comp is None:
        print("ERRO: o tenant nao passa na validacao:\n  - " + "\n  - ".join(rel.erros), file=sys.stderr)
        return 1
    try:
        arquivos, avisos = renderizar_tudo(comp, a.so.split(",") if a.so else None, tema_id=a.tema_id,
                                           tema_update_url=a.tema_update_url)
    except ErroRender as e:
        print(f"ERRO: {e}", file=sys.stderr)
        return 1
    gravar(arquivos, a.saida)
    for av in avisos:
        print(f"AVISO: {av}", file=sys.stderr)
    print(f"{len(arquivos)} arquivo(s) em {a.saida}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
