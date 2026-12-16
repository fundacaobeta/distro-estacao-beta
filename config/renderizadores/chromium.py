"""Politicas gerenciadas do Chromium: chama estacao/politicas/chromium/render.py (sem duplicar).

Interface com o renderizador existente: um arquivo CHAVE=valor `BETA_*` e `--edicao`.
Para cada secretaria, a edicao vem do perfil. O ambiente `BETA_*` do processo e ignorado
(zerado durante a chamada), para a saida depender so do tenant.
"""
from __future__ import annotations

import importlib.util
import os
import tempfile
from pathlib import Path

from comum import Contexto, ErroRender, edicao_da

TEMA_ID_PROVISORIO = "a" * 32


def _carregar_render(raiz_repo: Path):
    caminho = raiz_repo / "estacao" / "politicas" / "chromium" / "render.py"
    spec = importlib.util.spec_from_file_location("beta_chromium_render", caminho)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod, caminho.parent


def padrao_chromium(site: str) -> str:
    """`*.dominio` (nosso esquema) vira `dominio`: no formato de URL do Chromium, o dominio
    sem ponto inicial ja cobre os subdominios."""
    return site[2:] if site.startswith("*.") else site


def variaveis(ctx: Contexto, sec: dict) -> dict[str, str]:
    o = ctx.orgao
    dom = o["dominio"]
    nav = sec.get("navegador") or {}
    home = nav.get("pagina_inicial") or f"https://intranet.{dom}/"
    nome = o.get("nome") or o["orgao"].replace("-", " ").title()
    v = {
        "BETA_ORGAO_NOME": nome,
        "BETA_HOME_URL": home,
        "BETA_NOVA_ABA_URL": home,
        "BETA_SUPORTE_URL": f"https://suporte.{dom}/",
        "BETA_TRANSPARENCIA_URL": f"https://transparencia.{dom}/",
        "BETA_PROXY_MODO": "system",
        "BETA_TEMA_ID": ctx.tema_id or TEMA_ID_PROVISORIO,
        "BETA_TEMA_UPDATE_URL": ctx.tema_update_url or "https://extensoes.fundacaobeta.example/tema-beta/update.xml",
        "BETA_EXT_PERMITIDAS": "",
        "BETA_EXT_ESCOLAR": "",
        "BETA_SITES_ESCOLAR": ",".join(padrao_chromium(s) for s in nav.get("sites_liberados") or []),
        "BETA_WEBAPPS": "",
    }
    if (o.get("identidade") or {}).get("maquina", {}).get("kerberos_realm"):
        v["BETA_KERBEROS_AUTH_SERVERS"] = f"*.{dom}"
    return v


def renderizar(ctx: Contexto) -> dict[str, bytes]:
    render, pasta_modelos = _carregar_render(ctx.raiz_repo)
    if not ctx.tema_id:
        ctx.avisos.append("chromium: --tema-id nao informado; usado ID provisorio (nao serve para producao)")
    saida: dict[str, bytes] = {}
    for slug, sec in sorted(ctx.comp.secretarias.items()):
        edicao = edicao_da(ctx, sec)
        with tempfile.TemporaryDirectory(prefix="beta-chromium-") as tmp:
            tmp = Path(tmp)
            env = tmp / "vars.env"
            env.write_text("".join(f"{k}={v}\n" for k, v in sorted(variaveis(ctx, sec).items())), encoding="utf-8")
            guardado = {k: os.environ.pop(k) for k in list(os.environ) if k.startswith("BETA_")}
            try:
                rc = render.main(["--edicao", edicao, "--vars", str(env), "--saida", str(tmp / "out"),
                                  "--modelos", str(pasta_modelos)])
            finally:
                os.environ.update(guardado)
            if rc != 0:
                raise ErroRender(f"chromium/render.py falhou para a secretaria {slug} (edicao {edicao})")
            for arq in sorted((tmp / "out").rglob("*")):
                if arq.is_file():
                    saida[f"chromium/{slug}/{arq.relative_to(tmp / 'out').as_posix()}"] = arq.read_bytes()
    return saida
