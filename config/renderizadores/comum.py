"""Utilitarios comuns dos renderizadores (beta.tenant/v1 composto -> arquivos).

Cada renderizador expoe `renderizar(ctx) -> dict[str, bytes]` (caminho relativo -> conteudo).
Nao grava nada em disco e nao le relogio nem ambiente: mesma entrada, mesmos bytes.
"""
from __future__ import annotations

import json
import sys
from dataclasses import dataclass, field
from pathlib import Path

AQUI = Path(__file__).resolve().parent
RAIZ_CONFIG = AQUI.parent
RAIZ_REPO = RAIZ_CONFIG.parent
sys.path.insert(0, str(RAIZ_CONFIG / "ferramentas"))

import compor  # noqa: E402


class ErroRender(Exception):
    pass


@dataclass
class Contexto:
    comp: compor.Composicao
    raiz_repo: Path = RAIZ_REPO
    tema_id: str | None = None
    tema_update_url: str | None = None
    avisos: list[str] = field(default_factory=list)

    @property
    def orgao(self) -> dict:
        return self.comp.orgao


def json_bytes(obj) -> bytes:
    return (json.dumps(obj, ensure_ascii=False, sort_keys=True, indent=2) + "\n").encode("utf-8")


def texto_bytes(texto: str) -> bytes:
    return texto.encode("utf-8")


def perfil_da(doc: dict) -> dict:
    """Perfil resolvido de uma secretaria ou maquina composta."""
    nome = doc.get("perfil")
    perfil = (doc.get("perfis") or {}).get(nome)
    if perfil is None:
        raise ErroRender(f"perfil desconhecido: {nome!r}")
    return perfil


def edicao_da(ctx: Contexto, doc: dict) -> str:
    perfil = perfil_da(doc)
    ed = perfil.get("edicao_preferida", "comum")
    permitidas = (ctx.orgao.get("edicoes") or {}).get("permitidas") or ["lite", "comum", "escolar", "workstation"]
    if ed not in permitidas:
        raise ErroRender(f"o perfil {doc.get('perfil')!r} prefere a edicao {ed!r}, que o tenant nao permite ({permitidas})")
    return ed
