"""Valida um manifesto beta.instalacao/v1: esquema, hash e catalogo (sem editar o catalogo)."""
import json
from pathlib import Path

import jsonschema

from .decidir import hash_configuracao
from .erros import ErroDecisao

ESQUEMA = Path(__file__).resolve().parents[1] / "esquema" / "beta.instalacao.v1.schema.json"


def carregar_esquema():
    return json.loads(ESQUEMA.read_text(encoding="utf-8"))


def validar_manifesto(m, catalogo):
    """Devolve lista de erros (vazia = valido). Cada erro e texto curto."""
    erros = []
    v = jsonschema.Draft202012Validator(carregar_esquema())
    for e in sorted(v.iter_errors(m), key=lambda e: list(e.absolute_path)):
        erros.append("esquema: /%s: %s" % ("/".join(str(p) for p in e.absolute_path), e.message))
    if erros:
        return erros
    c = m["configuracao"]
    if hash_configuracao(c) != m["hash_configuracao"]:
        erros.append("hash: hash_configuracao nao confere com a configuracao (manifesto adulterado)")
    p = c["perfil"]
    if p["id"] not in catalogo.perfis:
        return erros + ["catalogo: perfil %r nao existe" % p["id"]]
    cat = catalogo.perfis[p["id"]]
    for campo in ("familia", "ram_min_gb", "gpu", "sessao", "dados", "rede", "modulos", "apps"):
        if p[campo] != cat[campo]:
            erros.append("catalogo: campo %s do perfil %s difere do catalogo atual" % (campo, p["id"]))
    for mod in c["modulos"]:
        if mod not in catalogo.modulos:
            erros.append("catalogo: modulo %r nao existe" % mod)
    for mod in sorted(set(p["modulos"]) & set(catalogo.opcionais())):
        erros.append("catalogo: modulo opcional %r nao pode ser padrao do perfil %s (so por modulos_extra)" % (mod, p["id"]))
    if not set(p["modulos"]) <= set(c["modulos"]):
        erros.append("coerencia: modulos do perfil ausentes de configuracao.modulos")
    if set(c["modulos_sugeridos"]) & set(c["modulos"]):
        erros.append("coerencia: modulo sugerido tambem aparece como aplicado")
    if c["edicao"] == "workstation":
        if c["edicao_desktop"] != "comum":
            erros.append("coerencia: a edicao workstation exige edicao_desktop comum")
    elif c["edicao"] != "escolar" and c["edicao"] != c["edicao_desktop"]:
        erros.append("coerencia: edicao %s exige edicao_desktop igual" % c["edicao"])
    if c["politica"] != {"edicao": c["edicao"], "desktop": c["edicao_desktop"]}:
        erros.append("coerencia: politica diverge da edicao")
    if m["origem"]["edicao_forcada"] and m["origem"]["edicao_forcada"]["para"] != c["edicao"]:
        erros.append("coerencia: edicao_forcada.para diverge de configuracao.edicao")
    if c["catalogo_sha256"] != catalogo.sha256 and not erros:
        erros.append("aviso-catalogo: o catalogo mudou desde a decisao (sha256 diferente); refazer a decisao")
    return erros


def exigir_valido(m, catalogo):
    erros = validar_manifesto(m, catalogo)
    if erros:
        raise ErroDecisao("; ".join(erros), "manifesto_invalido")
