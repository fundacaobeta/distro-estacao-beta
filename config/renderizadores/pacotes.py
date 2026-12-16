"""Lista de pacotes e modulos de cada perfil usado pelas secretarias.

Saida: `perfis/<perfil>.json` (modulos, apps, pacotes por familia de distro) e
`perfis/indice.json` (secretaria -> perfil -> edicao). Os pacotes vem de
`catalogo-pacotes.yaml`; modulos e apps sem mapeamento ficam em `sem_mapeamento`,
para o instalador falhar de forma visivel em vez de ignorar em silencio.
"""
from __future__ import annotations

from pathlib import Path

import yaml

from comum import AQUI, Contexto, edicao_da, json_bytes, perfil_da

FAMILIAS = ("debian", "fedora")


def carregar_catalogo(caminho: Path | None = None) -> dict:
    with open(caminho or AQUI / "catalogo-pacotes.yaml", encoding="utf-8") as f:
        return yaml.safe_load(f)


def _uniao(catalogo: dict, secao: str, nomes: list[str], familia: str) -> tuple[list[str], list[str]]:
    pacotes: set[str] = set()
    faltam: list[str] = []
    for n in nomes:
        entrada = (catalogo.get(secao) or {}).get(n)
        if entrada is None:
            faltam.append(n)
        else:
            pacotes.update(entrada.get(familia) or [])
    return sorted(pacotes), sorted(faltam)


def renderizar(ctx: Contexto) -> dict[str, bytes]:
    catalogo = carregar_catalogo()
    perfis_usados: dict[str, dict] = {}
    indice: dict[str, dict] = {}
    for slug, sec in sorted(ctx.comp.secretarias.items()):
        nome = sec["perfil"]
        indice[slug] = {"perfil": nome, "edicao": edicao_da(ctx, sec)}
        perfis_usados[nome] = perfil_da(sec)
    saida: dict[str, bytes] = {}
    for nome, perfil in sorted(perfis_usados.items()):
        modulos = sorted(perfil.get("modulos") or [])
        apps = sorted(perfil.get("apps") or [])
        doc = {"esquema": "beta.perfil-pacotes/v1", "perfil": nome, "modulos": modulos, "apps": apps,
               "edicao_preferida": perfil.get("edicao_preferida"), "pacotes": {}, "sem_mapeamento": {}}
        faltam_m: set[str] = set()
        faltam_a: set[str] = set()
        for fam in FAMILIAS:
            pm, fm = _uniao(catalogo, "modulos", modulos, fam)
            pa, fa = _uniao(catalogo, "apps", apps, fam)
            doc["pacotes"][fam] = sorted(set(pm) | set(pa))
            faltam_m.update(fm)
            faltam_a.update(fa)
        doc["sem_mapeamento"] = {"modulos": sorted(faltam_m), "apps": sorted(faltam_a)}
        saida[f"perfis/{nome}.json"] = json_bytes(doc)
    saida["perfis/indice.json"] = json_bytes({"esquema": "beta.perfis-indice/v1", "secretarias": indice})
    return saida
