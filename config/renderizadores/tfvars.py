"""Variaveis do OpenTofu: `tenant.auto.tfvars.json`, no contrato `beta.tfvars/v1`.

O contrato pertence a alicerce/infra (CONTRATO-TFVARS.md e tfvars.schema.json); o renderizador
se adapta a ele. Por isso a projecao usa o PROPRIO esquema do infra: copia do tenant composto so
o que o esquema lista, na ordem do esquema, e valida o resultado contra ele antes de devolver.
Campo novo no tenant que o infra ainda nao aceita e descartado em silencio (por contrato);
campo novo que o infra passe a listar entra sem mudar este arquivo.

O arquivo nao tem segredo: so referencias `sops://`.
"""
from __future__ import annotations

import json

import jsonschema

from comum import Contexto, ErroRender

CAMINHO_ESQUEMA_REL = ("alicerce", "infra", "tfvars.schema.json")


def carregar_esquema(raiz_repo) -> dict:
    caminho = raiz_repo.joinpath(*CAMINHO_ESQUEMA_REL)
    if not caminho.is_file():
        raise ErroRender(f"contrato do infra ausente: {'/'.join(CAMINHO_ESQUEMA_REL)}")
    return json.loads(caminho.read_text(encoding="utf-8"))


def projetar(valor, esquema):
    """Mantem de `valor` so o que `esquema` lista; chaves na ordem do esquema."""
    if isinstance(valor, dict):
        props = esquema.get("properties")
        if props is not None:
            return {k: projetar(valor[k], props[k]) for k in props if k in valor}
        adicional = esquema.get("additionalProperties")
        return {k: projetar(valor[k], adicional if isinstance(adicional, dict) else {}) for k in sorted(valor)}
    if isinstance(valor, list):
        return [projetar(x, esquema.get("items") or {}) for x in valor]
    return valor


def bloco_dns(orgao: dict) -> dict:
    """Ate a spec servidores/dns-e-filtragem definir `dns` no tenant (CONTRATO-TFVARS.md, regra 4)."""
    nav = orgao.get("navegador") or {}
    permitidos = sorted({s for s in nav.get("sites_liberados") or [] if "*" not in s})
    return {"filtro": "blocky", "upstream_dot": [], "listas_bloqueio": [],
            "dominios_bloqueados": sorted(set(nav.get("sites_bloqueados") or [])),
            "dominios_permitidos": permitidos}


def tfvars(ctx: Contexto) -> dict:
    esquema = carregar_esquema(ctx.raiz_repo)
    fonte = dict(ctx.orgao)
    fonte["esquema_tfvars"] = "beta.tfvars/v1"
    fonte["dns"] = bloco_dns(ctx.orgao)
    doc = {"tenant": projetar(fonte, esquema["properties"]["tenant"])}
    erros = sorted(jsonschema.Draft202012Validator(esquema).iter_errors(doc), key=lambda e: list(e.path))
    if erros:
        raise ErroRender("tfvars fora do contrato do infra (alicerce/infra/tfvars.schema.json):\n  - "
                         + "\n  - ".join(f"{'/'.join(map(str, e.path))}: {e.message}" for e in erros))
    return doc


def renderizar(ctx: Contexto) -> dict[str, bytes]:
    # chaves na ordem do esquema (regra 5 do contrato), sem sort_keys
    texto = json.dumps(tfvars(ctx), ensure_ascii=False, indent=2) + "\n"
    esquema = ctx.raiz_repo.joinpath(*CAMINHO_ESQUEMA_REL).read_bytes()
    return {"opentofu/tenant.auto.tfvars.json": texto.encode("utf-8"), "opentofu/tfvars.schema.json": esquema}
