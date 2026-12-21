#!/usr/bin/env python3
"""Validador do repositorio de um tenant (beta.tenant/v1).

Etapas, na ordem:
  1. composicao das camadas e verificacao das travas (compor.py);
  2. esquema JSON Schema 2020-12 sobre o orgao, cada secretaria e cada maquina;
  3. regras entre campos que o esquema nao expressa;
  4. varredura de segredo e de dado pessoal;
  5. excecoes (vencida reprova; a 15 dias do vencimento avisa);
  6. nucleo.lock contra o nucleo local;
  7. (opcional) existencia dos arquivos de politica citados.

Uso:
    python validar.py --tenant DIR [--nucleo DIR] [--consorcio ARQ]
                      [--hoje AAAA-MM-DD] [--raiz-politicas DIR]
Saida: mensagens em portugues. Codigo 0 se nao houver erro, 1 se houver.
"""
from __future__ import annotations

import argparse
import copy
import datetime as dt
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterator

import yaml
from jsonschema import Draft202012Validator

import compor
from compor import ErroComposicao

AVISO_EXCECAO_DIAS = 15

NIVEL_SUPORTE = {
    "ucs": "suportado",
    "samba-ad": "suportado",
    "ad-existente": "suportado",
    "freeipa": "suportado",
    "openldap": "suportado-com-ressalva",
}

PADROES_SEGREDO = [
    (re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----"), "chave privada"),
    (re.compile(r"\bAKIA[0-9A-Z]{16}\b"), "chave de acesso AWS"),
    (re.compile(r"\bgh[pousr]_[A-Za-z0-9]{30,}\b"), "token do GitHub"),
    (re.compile(r"\bxox[abprs]-[A-Za-z0-9-]{10,}"), "token do Slack"),
    (re.compile(r"\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\."), "token JWT"),
    (re.compile(r"\bAGE-SECRET-KEY-[A-Z0-9]{20,}"), "chave privada age"),
    (re.compile(r"[a-z][a-z0-9+.-]*://[^/\s:@]+:[^/\s:@]+@"), "credencial dentro de URL"),
]
PADRAO_CPF = re.compile(r"(?<!\d)\d{3}\.\d{3}\.\d{3}-\d{2}(?!\d)")
CHAVE_SENSIVEL = re.compile(r"(senha|password|passwd|secret(?!aria)|segredo|token|api[_-]?key|chave_privada)", re.I)


@dataclass
class Relatorio:
    erros: list[str] = field(default_factory=list)
    avisos: list[str] = field(default_factory=list)

    @property
    def ok(self) -> bool:
        return not self.erros


# --------------------------------------------------------------------------- esquema

def carregar_esquema(raiz: Path | None = None) -> dict:
    raiz = raiz or compor.raiz_config()
    return yaml.safe_load((raiz / "esquema" / "tenant.v1.schema.yaml").read_text(encoding="utf-8"))


def _caminho(erro) -> str:
    return ".".join(str(p) for p in erro.absolute_path) or "(raiz)"


def traduzir(erro) -> str:
    """Mensagem em portugues para um erro do jsonschema."""
    onde = _caminho(erro)
    v, val, inst = erro.validator, erro.validator_value, erro.instance
    if v == "required":
        faltam = [c for c in val if isinstance(inst, dict) and c not in inst]
        return f"{onde}: campo(s) obrigatorio(s) ausente(s): {', '.join(faltam)}"
    if v == "additionalProperties":
        props = erro.schema.get("properties", {})
        extras = sorted(k for k in inst if k not in props) if isinstance(inst, dict) else []
        return f"{onde}: campo(s) nao previsto(s) no esquema: {', '.join(extras)}"
    if v == "enum":
        return f"{onde}: valor {inst!r} invalido; aceitos: {', '.join(map(str, val))}"
    if v == "const":
        return f"{onde}: o valor deve ser exatamente {val!r} (recebido {inst!r})"
    if v == "type":
        tipos = val if isinstance(val, list) else [val]
        nomes = {"string": "texto", "integer": "numero inteiro", "number": "numero", "boolean": "verdadeiro/falso", "array": "lista", "object": "mapa"}
        return f"{onde}: tipo invalido; esperado {' ou '.join(nomes.get(t, t) for t in tipos)}"
    if v == "pattern":
        return f"{onde}: o valor {inst!r} nao tem o formato esperado ({val})"
    if v == "minimum":
        return f"{onde}: o valor {inst} e menor que o minimo {val}"
    if v == "maximum":
        return f"{onde}: o valor {inst} e maior que o maximo {val}"
    if v == "minItems":
        return f"{onde}: a lista precisa ter ao menos {val} item(ns)"
    if v == "minProperties":
        return f"{onde}: precisa ter ao menos {val} entrada(s)"
    if v == "uniqueItems":
        return f"{onde}: a lista tem itens repetidos"
    if v == "propertyNames":
        return f"{onde}: nome de chave invalido: {erro.message.split(' does not')[0]}"
    if v == "not":
        return f"{onde}: valor nao permitido"
    return f"{onde}: {erro.message}"


def validar_esquema(doc: dict, esquema: dict) -> list[str]:
    val = Draft202012Validator(esquema)
    erros = sorted(val.iter_errors(doc), key=lambda e: list(map(str, e.absolute_path)))
    return [traduzir(e) for e in erros]


# --------------------------------------------------------------------------- regras entre campos

def derivar_campos(doc: dict) -> dict:
    """Preenche campos derivados (nao editaveis). Devolve copia."""
    saida = copy.deepcopy(doc)
    maq = saida.get("identidade", {}).get("maquina")
    if isinstance(maq, dict) and maq.get("provedor") in NIVEL_SUPORTE:
        maq["nivel_suporte"] = NIVEL_SUPORTE[maq["provedor"]]
    return saida


def regras_entre_campos(doc: dict) -> list[str]:
    e: list[str] = []
    ident = doc.get("identidade", {}) or {}
    maq = ident.get("maquina", {}) or {}
    app = ident.get("aplicacao", {}) or {}
    porte = doc.get("porte")
    bkp = doc.get("backup", {}) or {}

    if porte == "P" and bkp.get("habilitado") is False:
        e.append("backup.habilitado: o porte P nao pode desligar o backup")
    replicas = maq.get("replicas")
    if isinstance(replicas, int):
        if porte == "P" and replicas != 1:
            e.append("identidade.maquina.replicas: o porte P usa 1 instancia do diretorio, com backup")
        if porte in ("M", "G") and replicas < 2:
            e.append(f"identidade.maquina.replicas: o porte {porte} exige 2 ou mais replicas do diretorio")

    realm = ident.get("realm")
    if realm and doc.get("ibge") and doc.get("orgao"):
        esperado = f"beta-{doc['ibge']}" if doc.get("esfera") == "municipal" else f"beta-{doc['orgao']}"
        if realm != esperado:
            e.append(f"identidade.realm: deveria ser {esperado!r} para esfera {doc.get('esfera')!r}")

    dom = doc.get("dominio")
    if dom and maq.get("dominio"):
        if not maq["dominio"].endswith("." + dom):
            e.append(f"identidade.maquina.dominio: deve ser um subdominio dedicado de {dom!r}")
        if maq.get("kerberos_realm") and maq["kerberos_realm"] != maq["dominio"].upper():
            e.append(f"identidade.maquina.kerberos_realm: deve ser o dominio em maiusculas ({maq['dominio'].upper()})")

    if "nivel_suporte" in maq and maq.get("provedor") in NIVEL_SUPORTE and maq["nivel_suporte"] != NIVEL_SUPORTE[maq["provedor"]]:
        e.append("identidade.maquina.nivel_suporte: campo derivado do provedor; nao pode ser editado")

    provs = app.get("provedores", []) or []
    tipos = {p.get("tipo") for p in provs if isinstance(p, dict)}
    for i, p in enumerate(provs):
        if not isinstance(p, dict):
            continue
        t = p.get("tipo")
        if t == "ldap" and p.get("ref") != "maquina":
            e.append(f"identidade.aplicacao.provedores.{i}: provedor ldap precisa de ref: maquina")
        if t in ("entra", "google") and "segredo_ref" not in p:
            e.append(f"identidade.aplicacao.provedores.{i}: provedor {t} exige segredo_ref (referencia SOPS)")
        if t == "entra" and "tenant_id" not in p:
            e.append(f"identidade.aplicacao.provedores.{i}: provedor entra exige tenant_id")
    login = maq.get("login_nuvem")
    for nuvem in ("entra", "google"):
        if login and nuvem in login.split("+") and nuvem not in tipos:
            e.append(f"identidade.maquina.login_nuvem: usa {nuvem}, mas identidade.aplicacao.provedores nao tem o provedor {nuvem}")
    if (app.get("govbr") or {}).get("habilitar") and app.get("keycloak") is False:
        e.append("identidade.aplicacao.govbr: o gov.br exige o Keycloak, que e sempre instalado")

    if doc.get("topologia") == "consorcio" and not doc.get("consorcio"):
        e.append("consorcio: a topologia 'consorcio' exige informar o consorcio")

    perfis = set((doc.get("perfis") or {}).keys())
    grupos_vistos: dict[str, str] = {}
    for slug, s in (doc.get("secretarias") or {}).items():
        if s.get("perfil") not in perfis:
            e.append(f"secretarias.{slug}.perfil: perfil {s.get('perfil')!r} nao existe em perfis")
        g = s.get("grupo")
        if g in grupos_vistos:
            e.append(f"secretarias.{slug}.grupo: o grupo {g!r} ja e usado por {grupos_vistos[g]!r}")
        grupos_vistos[g] = slug
    if doc.get("perfil") and doc["perfil"] not in perfis:
        e.append(f"perfil: perfil {doc['perfil']!r} nao existe em perfis")

    modulos = set((doc.get("modulos") or {}).keys())
    opcionais = {k for k, v in (doc.get("modulos") or {}).items() if (v or {}).get("opcional")}
    for slug, p in (doc.get("perfis") or {}).items():
        for m in p.get("modulos", []) or []:
            if m not in modulos:
                e.append(f"perfis.{slug}.modulos: modulo {m!r} nao existe em modulos")
            elif m in opcionais:
                e.append(f"perfis.{slug}.modulos: modulo opcional {m!r} so entra por modulos_extra (TI), nunca por padrao do perfil")
        if p.get("edicao_preferida") == "lite":
            if (p.get("ram_min_gb") or 2) > 4:
                e.append(f"perfis.{slug}: edicao lite com ram_min_gb acima de 4")
            if p.get("gpu") == "dedicada":
                e.append(f"perfis.{slug}: edicao lite nao pode exigir GPU dedicada")
        if p.get("dados") == "sigiloso" and p.get("rede") == "padrao" and "dados-sigilosos" in (p.get("modulos") or []):
            e.append(f"perfis.{slug}: dados sigilosos com modulo dados-sigilosos exigem rede restrita ou isolada")
        if p.get("sessao") in ("efemera", "quiosque") and "sessao-efemera" not in (p.get("modulos") or []) and p.get("sessao") == "efemera":
            e.append(f"perfis.{slug}: sessao efemera exige o modulo sessao-efemera")
        if "acesso-publico" in (p.get("modulos") or []) and p.get("dados") != "comum":
            e.append(f"perfis.{slug}: acesso publico so com dados comuns")

    filas = {f.get("nome") for f in ((doc.get("servicos_base") or {}).get("impressao") or {}).get("filas", [])}
    for nome in doc.get("impressoras", []) or []:
        if nome not in filas:
            e.append(f"impressoras: a fila {nome!r} nao existe em servicos_base.impressao.filas")
    return e


# --------------------------------------------------------------------------- segredos e dados pessoais

def percorrer(obj: Any, caminho: str = "") -> Iterator[tuple[str, str | None, Any]]:
    """Gera (caminho, chave, valor) para cada folha."""
    if isinstance(obj, dict):
        for k, v in obj.items():
            yield from percorrer(v, f"{caminho}.{k}" if caminho else str(k))
        return
    if isinstance(obj, list):
        for i, v in enumerate(obj):
            yield from percorrer(v, f"{caminho}.{i}")
        return
    chave = caminho.rsplit(".", 1)[-1] if caminho else None
    yield caminho, chave, obj


def varrer_segredos(obj: Any, origem: str = "") -> list[str]:
    achados = []
    for caminho, chave, valor in percorrer(obj):
        local = f"{origem}{caminho}" if not origem else f"{origem}: {caminho}"
        if not isinstance(valor, str):
            continue
        for padrao, nome in PADROES_SEGREDO:
            if padrao.search(valor):
                achados.append(f"{local}: parece conter {nome}. Use uma referencia sops:// e mantenha o valor cifrado")
        if PADRAO_CPF.search(valor):
            achados.append(f"{local}: parece conter CPF (dado pessoal nao entra no repositorio)")
        if chave and CHAVE_SENSIVEL.search(chave) and not chave.endswith("_ref") and valor and not valor.startswith("sops://"):
            achados.append(f"{local}: campo sensivel com valor em texto claro; use uma referencia sops:// (chave terminada em _ref)")
    return achados


def varrer_texto(texto: str, origem: str) -> list[str]:
    """Varredura de texto livre (arquivos gerados)."""
    achados = []
    for padrao, nome in PADROES_SEGREDO:
        if padrao.search(texto):
            achados.append(f"{origem}: parece conter {nome}")
    if PADRAO_CPF.search(texto):
        achados.append(f"{origem}: parece conter CPF")
    return achados


# --------------------------------------------------------------------------- excecoes e lock

def validar_excecoes(dir_tenant: Path, hoje: dt.date) -> tuple[list[str], list[str]]:
    erros, avisos = [], []
    pasta = dir_tenant / "excecoes"
    if not pasta.is_dir():
        return erros, avisos
    for arq in sorted(pasta.glob("*.yaml")):
        nome = f"excecoes/{arq.name}"
        try:
            d = compor.carregar_yaml(arq)
        except ErroComposicao as ex:
            erros.append(f"{nome}: {ex.violacoes[0].mensagem}")
            continue
        for campo in ("alvo", "justificativa", "dono", "vencimento"):
            if not d.get(campo):
                erros.append(f"{nome}: campo obrigatorio ausente: {campo}")
        if d.get("justificativa") and len(str(d["justificativa"]).strip()) < 20:
            erros.append(f"{nome}: a justificativa precisa explicar o motivo (minimo de 20 caracteres)")
        venc = d.get("vencimento")
        if isinstance(venc, dt.datetime):
            venc = venc.date()
        elif isinstance(venc, str):
            try:
                venc = dt.date.fromisoformat(venc)
            except ValueError:
                erros.append(f"{nome}: vencimento invalido ({venc!r}); use AAAA-MM-DD")
                continue
        if isinstance(venc, dt.date):
            if venc < hoje:
                erros.append(f"{nome}: excecao vencida em {venc.isoformat()}. Renove com nova justificativa ou remova o arquivo")
            elif (venc - hoje).days <= AVISO_EXCECAO_DIAS:
                avisos.append(f"{nome}: a excecao vence em {(venc - hoje).days} dia(s) ({venc.isoformat()})")
    return erros, avisos


def validar_lock(dir_tenant: Path, dir_nucleo: Path, doc: dict) -> list[str]:
    arq = dir_tenant / "nucleo.lock"
    if not arq.is_file():
        return ["nucleo.lock: arquivo ausente. Ele fixa a versao e o hash do nucleo (R1)"]
    lock = compor.carregar_yaml(arq)
    erros = []
    versao_local = compor.versao_nucleo(dir_nucleo)
    declarada = (doc.get("nucleo") or {}).get("versao")
    if declarada != versao_local:
        erros.append(f"nucleo.versao: o tenant pede {declarada!r}, mas o nucleo disponivel e {versao_local!r}")
    if lock.get("versao") != declarada:
        erros.append(f"nucleo.lock: versao {lock.get('versao')!r} difere de nucleo.versao {declarada!r} do tenant.yaml")
    real = compor.hash_nucleo(dir_nucleo)
    if lock.get("sha256") != real:
        erros.append(f"nucleo.lock: sha256 nao confere com o nucleo (esperado {real}). Atualize o lock por PR")
    return erros


def validar_politicas(doc: dict, raiz: Path) -> list[str]:
    refs = set((doc.get("politicas") or {}).get("arquivos", []) or [])
    for p in (doc.get("perfis") or {}).values():
        refs.update(p.get("politicas", []) or [])
    for m in (doc.get("modulos") or {}).values():
        refs.update(m.get("politicas", []) or [])
    return [f"politicas: arquivo citado nao existe em {raiz}: {r}" for r in sorted(refs) if not (raiz / r).is_file()]


# --------------------------------------------------------------------------- orquestracao

def validar_tenant(dir_tenant: Path, dir_nucleo: Path | None = None, hoje: dt.date | None = None,
                   raiz_politicas: Path | None = None, consorcio: Path | None = None,
                   raiz_esquema: Path | None = None) -> tuple[Relatorio, compor.Composicao | None]:
    dir_nucleo = dir_nucleo or compor.raiz_config() / "nucleo"
    hoje = hoje or dt.date.today()
    rel = Relatorio()

    try:
        comp = compor.compor_tenant(dir_tenant, dir_nucleo, consorcio)
    except ErroComposicao as ex:
        rel.erros += [str(v) for v in ex.violacoes]
        return rel, None
    rel.avisos += comp.avisos

    esquema = carregar_esquema(raiz_esquema)
    alvos = [("orgao", comp.orgao)]
    alvos += [(f"secretaria {s}", d) for s, d in comp.secretarias.items()]
    alvos += [(f"maquina {m}", d) for m, d in comp.maquinas.items()]
    vistos: set[str] = set()
    for nome, doc in alvos:
        base = derivar_campos(doc)
        msgs = validar_esquema(base, esquema) + regras_entre_campos(doc) + varrer_segredos(doc)
        for m in msgs:
            # o mesmo problema do orgao reaparece em todas as composicoes; mostrar uma vez
            chave = m if nome != "orgao" else m
            if chave in vistos:
                continue
            vistos.add(chave)
            rel.erros.append(m if nome == "orgao" else f"({nome}) {m}")
    ex_erros, ex_avisos = validar_excecoes(dir_tenant, hoje)
    rel.erros += ex_erros
    rel.avisos += ex_avisos
    rel.erros += validar_lock(dir_tenant, dir_nucleo, comp.orgao)
    if raiz_politicas is not None:
        rel.erros += validar_politicas(comp.orgao, raiz_politicas)
    # lembrete explicito: secretaria/maquina so reforcam; ja garantido na composicao
    return rel, comp


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Valida o repositorio de um tenant Beta.")
    ap.add_argument("--tenant", type=Path, required=True)
    ap.add_argument("--nucleo", type=Path, default=compor.raiz_config() / "nucleo")
    ap.add_argument("--consorcio", type=Path)
    ap.add_argument("--hoje", type=dt.date.fromisoformat, help="data de referencia (AAAA-MM-DD); padrao: hoje")
    ap.add_argument("--raiz-politicas", type=Path, help="raiz do repositorio para conferir a existencia das politicas citadas")
    a = ap.parse_args(argv)
    rel, comp = validar_tenant(a.tenant, a.nucleo, a.hoje, a.raiz_politicas, a.consorcio)
    for m in rel.avisos:
        print(f"AVISO: {m}")
    for m in rel.erros:
        print(f"ERRO: {m}", file=sys.stderr)
    if rel.ok:
        print(f"OK: tenant valido ({len(comp.secretarias)} secretarias, {len(comp.maquinas)} maquinas, nucleo {comp.nucleo_versao}).")
        return 0
    print(f"FALHOU: {len(rel.erros)} erro(s).", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
