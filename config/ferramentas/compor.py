#!/usr/bin/env python3
"""Composicao das camadas de configuracao e verificacao das travas do nucleo.

Camadas, da mais geral para a mais especifica:
    nucleo -> estado -> consorcio -> orgao -> secretaria -> maquina

Regras (gestao/configuracao-como-codigo, R3):
  * cada camada e mesclada sobre a anterior (dicionarios fundem; listas e valores
    simples substituem; `null` remove a chave);
  * um valor marcado como TRAVA em nucleo/travas.yaml so pode ser REFORCADO.
    Se uma camada inferior o afrouxa (ou o remove), a composicao falha com mensagem
    em portugues indicando a camada, o campo e os valores;
  * secretaria e maquina so podem mexer em um conjunto pequeno de campos.

Uso:
    python compor.py --tenant DIR [--nucleo DIR] [--consorcio ARQ]
                     [--secretaria SLUG | --maquina ID] [--formato json|yaml]
    python compor.py --hash-nucleo [--nucleo DIR]

Os caminhos padrao vem de BETA_CONFIG_RAIZ (variavel de ambiente) ou da pasta
`config/` que contem este script.
"""
from __future__ import annotations

import argparse
import copy
import hashlib
import json
import os
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import yaml

CAMADAS = ("nucleo", "estado", "consorcio", "orgao", "secretaria", "maquina")

# Campos de primeiro nivel que as camadas inferiores podem alterar.
ESCOPO_POR_CAMADA = {
    "secretaria": {"perfil", "grupos", "impressoras", "navegador", "travas", "apps"},
    "maquina": {"perfil", "grupos", "impressoras", "navegador", "travas"},
}

REGRAS = {"fixo", "ordem", "numero_minimo", "numero_maximo", "conjunto_minimo", "conjunto_maximo"}


def raiz_config() -> Path:
    env = os.environ.get("BETA_CONFIG_RAIZ")
    return Path(env) if env else Path(__file__).resolve().parents[1]


@dataclass(frozen=True)
class Violacao:
    camada: str
    caminho: str
    mensagem: str

    def __str__(self) -> str:
        return f"[{self.camada}] {self.caminho}: {self.mensagem}"


class ErroComposicao(Exception):
    """Composicao rejeitada. `violacoes` traz todas as causas encontradas."""

    def __init__(self, violacoes: list[Violacao]):
        self.violacoes = violacoes
        super().__init__("\n".join(str(v) for v in violacoes))


# --------------------------------------------------------------------------- utilidades

def carregar_yaml(caminho: Path) -> Any:
    try:
        with open(caminho, encoding="utf-8") as f:
            dados = yaml.safe_load(f)
    except yaml.YAMLError as e:
        raise ErroComposicao([Violacao("arquivo", str(caminho), f"YAML invalido: {e}")]) from e
    return {} if dados is None else dados


_AUSENTE = object()


def obter(doc: dict, caminho: str) -> Any:
    atual: Any = doc
    for parte in caminho.split("."):
        if not isinstance(atual, dict) or parte not in atual:
            return _AUSENTE
        atual = atual[parte]
    return atual


def mesclar(base: Any, sobre: Any) -> Any:
    """Mescla `sobre` em `base` sem alterar nenhum dos dois."""
    if isinstance(base, dict) and isinstance(sobre, dict):
        saida = copy.deepcopy(base)
        for chave, valor in sobre.items():
            if valor is None:
                saida.pop(chave, None)
            elif chave in saida:
                saida[chave] = mesclar(saida[chave], valor)
            else:
                saida[chave] = copy.deepcopy(valor)
        return saida
    return copy.deepcopy(sobre)


def _numero(v: Any) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool)


# --------------------------------------------------------------------------- travas

def carregar_regras(dir_nucleo: Path) -> list[dict]:
    dados = carregar_yaml(dir_nucleo / "travas.yaml")
    regras = dados.get("travas", [])
    for r in regras:
        if r.get("regra") not in REGRAS:
            raise ErroComposicao([Violacao("nucleo", r.get("caminho", "?"), f"regra de trava desconhecida: {r.get('regra')!r}")])
        if r["regra"] == "ordem" and r["valor"] not in r.get("ordem", []):
            raise ErroComposicao([Violacao("nucleo", r["caminho"], "valor do nucleo fora da propria ordem")])
    return regras


def carregar_nucleo(dir_nucleo: Path) -> tuple[dict, list[dict]]:
    """Retorna (camada do nucleo, regras). A camada junta padroes e valores de trava."""
    regras = carregar_regras(dir_nucleo)
    padroes = carregar_yaml(dir_nucleo / "padroes.yaml") or {}
    arq_perfis = dir_nucleo / "perfis.yaml"
    if arq_perfis.is_file():
        catalogo = carregar_yaml(arq_perfis) or {}
        for chave in ("perfis", "modulos"):
            if chave in padroes and chave in catalogo:
                raise ErroComposicao([Violacao("nucleo", chave, "definido em padroes.yaml e em perfis.yaml; use so perfis.yaml")])
            if chave in catalogo:
                padroes[chave] = catalogo[chave]
    problemas = []
    camada = copy.deepcopy(padroes)
    for r in regras:
        if obter(padroes, r["caminho"]) is not _AUSENTE:
            problemas.append(Violacao("nucleo", r["caminho"], "e trava e nao pode aparecer em padroes.yaml"))
        partes = r["caminho"].split(".")
        no = camada
        for p in partes[:-1]:
            no = no.setdefault(p, {})
        no[partes[-1]] = copy.deepcopy(r["valor"])
    if problemas:
        raise ErroComposicao(problemas)
    return camada, regras


def versao_nucleo(dir_nucleo: Path) -> str:
    return (dir_nucleo / "VERSAO").read_text(encoding="utf-8").strip()


def hash_nucleo(dir_nucleo: Path) -> str:
    """sha256 deterministico do conteudo do nucleo (caminhos relativos + bytes)."""
    h = hashlib.sha256()
    for arq in sorted(p for p in dir_nucleo.rglob("*") if p.is_file() and "__pycache__" not in p.parts):
        h.update(arq.relative_to(dir_nucleo).as_posix().encode())
        h.update(b"\0")
        h.update(arq.read_bytes())
        h.update(b"\0")
    return h.hexdigest()


def _afrouxou(regra: dict, anterior: Any, novo: Any) -> str | None:
    """Devolve a explicacao se `novo` afrouxa `anterior`; None se for igual ou mais rigido."""
    tipo = regra["regra"]
    if tipo == "fixo":
        if novo != anterior:
            return "o valor e fixo e nao pode mudar"
    elif tipo == "ordem":
        ordem = regra["ordem"]
        if novo not in ordem:
            return f"valor desconhecido; aceitos, do mais frouxo ao mais rigido: {', '.join(map(str, ordem))}"
        if ordem.index(novo) < ordem.index(anterior):
            return f"{novo!r} e mais frouxo que {anterior!r} (ordem: {' < '.join(map(str, ordem))})"
    elif tipo in ("numero_minimo", "numero_maximo"):
        if not _numero(novo):
            return "o valor precisa ser numero"
        if tipo == "numero_minimo" and novo < anterior:
            return f"o minimo permitido e {anterior}"
        if tipo == "numero_maximo" and novo > anterior:
            return f"o maximo permitido e {anterior}"
    elif tipo in ("conjunto_minimo", "conjunto_maximo"):
        if not isinstance(novo, list):
            return "o valor precisa ser lista"
        faltam = [x for x in anterior if x not in novo]
        sobram = [x for x in novo if x not in anterior]
        if tipo == "conjunto_minimo" and faltam:
            return f"a lista nao pode perder itens: faltam {faltam}"
        if tipo == "conjunto_maximo" and sobram:
            return f"a lista nao pode ganhar itens: sobram {sobram}"
    return None


def verificar_travas(camada: str, anterior: dict, novo: dict, regras: list[dict]) -> list[Violacao]:
    achados = []
    for r in regras:
        a = obter(anterior, r["caminho"])
        if a is _AUSENTE:
            continue
        n = obter(novo, r["caminho"])
        if n is _AUSENTE:
            achados.append(Violacao(camada, r["caminho"], f"a camada '{camada}' removeu uma trava do nucleo. {r['motivo']}"))
            continue
        motivo = _afrouxou(r, a, n)
        if motivo:
            achados.append(Violacao(
                camada, r["caminho"],
                f"a camada '{camada}' tentou afrouxar a trava (de {a!r} para {n!r}): {motivo}. "
                f"Uma trava so pode ser reforcada. Motivo da trava: {r['motivo']} (ADR {r['adr']})",
            ))
    return achados


def verificar_escopo(camada: str, fragmento: dict) -> list[Violacao]:
    permitido = ESCOPO_POR_CAMADA.get(camada)
    if permitido is None:
        return []
    return [
        Violacao(camada, chave, f"a camada '{camada}' nao pode alterar este campo; permitidos: {', '.join(sorted(permitido))}")
        for chave in fragmento if chave not in permitido
    ]


# --------------------------------------------------------------------------- composicao

def compor(camadas: list[tuple[str, dict]], regras: list[dict]) -> dict:
    """Compoe as camadas, na ordem de CAMADAS. A primeira deve ser o nucleo."""
    nomes = [n for n, _ in camadas]
    if not nomes or nomes[0] != "nucleo":
        raise ErroComposicao([Violacao("composicao", "-", "a primeira camada deve ser o nucleo")])
    indices = [CAMADAS.index(n) if n in CAMADAS else -1 for n in nomes]
    if -1 in indices or indices != sorted(set(indices)):
        raise ErroComposicao([Violacao("composicao", "-", f"camadas fora de ordem ou repetidas: {nomes}; ordem correta: {list(CAMADAS)}")])

    acumulado: dict = {}
    achados: list[Violacao] = []
    for nome, dados in camadas:
        if not isinstance(dados, dict):
            raise ErroComposicao([Violacao(nome, "-", "a camada precisa ser um mapa YAML")])
        achados += verificar_escopo(nome, dados)
        novo = mesclar(acumulado, dados)
        if nome != "nucleo":
            achados += verificar_travas(nome, acumulado, novo, regras)
        acumulado = novo
    if achados:
        raise ErroComposicao(achados)
    return acumulado


@dataclass
class Composicao:
    orgao: dict
    secretarias: dict[str, dict]
    maquinas: dict[str, dict]
    nucleo_versao: str
    nucleo_hash: str
    regras: list[dict]
    avisos: list[str]


def compor_tenant(dir_tenant: Path, dir_nucleo: Path, consorcio: Path | None = None) -> Composicao:
    """Compoe orgao, cada secretaria e cada maquina do repositorio de um tenant."""
    nucleo, regras = carregar_nucleo(dir_nucleo)
    tenant = carregar_yaml(dir_tenant / "tenant.yaml")
    avisos: list[str] = []

    base: list[tuple[str, dict]] = [("nucleo", nucleo)]
    uf = tenant.get("uf")
    if uf and (dir_nucleo / "estados" / f"{uf}.yaml").is_file():
        base.append(("estado", carregar_yaml(dir_nucleo / "estados" / f"{uf}.yaml")))
    if consorcio is not None:
        base.append(("consorcio", carregar_yaml(consorcio)))
    elif tenant.get("consorcio"):
        avisos.append(f"o tenant declara o consorcio '{tenant['consorcio']}', mas nenhum arquivo de consorcio foi informado (--consorcio)")
    base.append(("orgao", tenant))
    orgao = compor(base, regras)

    secretarias_decl = orgao.get("secretarias", {}) or {}
    arquivos_sec = {p.stem: p for p in sorted((dir_tenant / "secretarias").glob("*.yaml"))} if (dir_tenant / "secretarias").is_dir() else {}
    extras = sorted(set(arquivos_sec) - set(secretarias_decl))
    if extras:
        raise ErroComposicao([Violacao("secretaria", f"secretarias/{e}.yaml", "arquivo sem entrada correspondente em tenant.yaml (secretarias)") for e in extras])

    secretarias: dict[str, dict] = {}
    camadas_sec: dict[str, tuple[str, dict]] = {}
    achados: list[Violacao] = []
    for slug, decl in sorted(secretarias_decl.items()):
        fragmento = {"perfil": decl.get("perfil"), "grupos": [decl.get("grupo")]}
        if slug in arquivos_sec:
            fragmento = mesclar(fragmento, carregar_yaml(arquivos_sec[slug]))
        camada = ("secretaria", fragmento)
        camadas_sec[slug] = camada
        try:
            doc = compor(base + [camada], regras)
            doc["contexto"] = {"secretaria": slug}
            secretarias[slug] = doc
        except ErroComposicao as e:
            achados += [Violacao(f"secretaria:{slug}", v.caminho, v.mensagem) if v.camada == "secretaria" else v for v in e.violacoes]

    maquinas: dict[str, dict] = {}
    inventario = dir_tenant / "maquinas" / "inventario.yaml"
    if inventario.is_file():
        itens = (carregar_yaml(inventario) or {}).get("maquinas", [])
        vistos: set[str] = set()
        for item in itens:
            mid = item.get("id", "?")
            if mid in vistos:
                achados.append(Violacao("maquina", mid, "identificador de maquina repetido no inventario"))
                continue
            vistos.add(mid)
            sec = item.get("secretaria")
            if sec not in camadas_sec:
                achados.append(Violacao("maquina", mid, f"secretaria desconhecida: {sec!r}"))
                continue
            try:
                doc = compor(base + [camadas_sec[sec], ("maquina", item.get("config") or {})], regras)
                doc["contexto"] = {"secretaria": sec, "maquina": mid}
                maquinas[mid] = doc
            except ErroComposicao as e:
                achados += [Violacao(f"maquina:{mid}", v.caminho, v.mensagem) if v.camada == "maquina" else v for v in e.violacoes]
    if achados:
        raise ErroComposicao(achados)
    return Composicao(orgao, secretarias, maquinas, versao_nucleo(dir_nucleo), hash_nucleo(dir_nucleo), regras, avisos)


# --------------------------------------------------------------------------- CLI

def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Compoe as camadas de configuracao de um tenant.")
    ap.add_argument("--tenant", type=Path, help="pasta do repositorio do tenant")
    ap.add_argument("--nucleo", type=Path, default=raiz_config() / "nucleo", help="pasta do nucleo Beta")
    ap.add_argument("--consorcio", type=Path, help="arquivo YAML da camada de consorcio")
    ap.add_argument("--secretaria", help="mostra a composicao desta secretaria")
    ap.add_argument("--maquina", help="mostra a composicao desta maquina")
    ap.add_argument("--formato", choices=["json", "yaml"], default="yaml")
    ap.add_argument("--hash-nucleo", action="store_true", help="imprime versao e sha256 do nucleo (para nucleo.lock)")
    ap.add_argument("--atualizar-lock", action="store_true", help="reescreve nucleo.lock do --tenant com a versao e o hash do nucleo local")
    a = ap.parse_args(argv)

    if a.atualizar_lock:
        if not a.tenant:
            ap.error("--atualizar-lock exige --tenant")
        (a.tenant / "nucleo.lock").write_text(
            "# Fixa a versao e o hash do nucleo Beta usado por este tenant (R1).\n"
            "# Em producao o bot de atualizacao abre o PR que muda este arquivo, a partir de tag assinada.\n"
            f'versao: "{versao_nucleo(a.nucleo)}"\nsha256: "{hash_nucleo(a.nucleo)}"\n', encoding="utf-8")
        return 0
    if a.hash_nucleo:
        print(f"versao: {versao_nucleo(a.nucleo)}\nsha256: {hash_nucleo(a.nucleo)}")
        return 0
    if not a.tenant:
        ap.error("informe --tenant")
    try:
        c = compor_tenant(a.tenant, a.nucleo, a.consorcio)
    except ErroComposicao as e:
        print("Composicao rejeitada:", file=sys.stderr)
        for v in e.violacoes:
            print(f"  - {v}", file=sys.stderr)
        return 1
    if a.maquina:
        doc = c.maquinas.get(a.maquina)
    elif a.secretaria:
        doc = c.secretarias.get(a.secretaria)
    else:
        doc = c.orgao
    if doc is None:
        print("Alvo nao encontrado.", file=sys.stderr)
        return 1
    if a.formato == "json":
        print(json.dumps(doc, ensure_ascii=False, indent=2, sort_keys=True))
    else:
        print(yaml.safe_dump(doc, allow_unicode=True, sort_keys=True), end="")
    return 0


if __name__ == "__main__":
    sys.exit(main())
