"""Pre-cadastro da TI: numero de serie -> perfil. Formatos CSV e JSON, sem dado pessoal.

CSV: cabecalho `serial,perfil[,modulos_extra][,edicao_forcada][,justificativa]`;
modulos_extra separados por `;`. JSON: {"esquema":"beta.precadastro/v1","maquinas":[{...}]}.
Serie duplicada derruba o arquivo inteiro (nao se escolhe um dos dois em silencio).
A integridade do arquivo vem de fora: sha256 informado pela TI ou assinatura (so descrita).
"""
import csv
import hashlib
import io
import json

from .erros import ErroPrecadastro


def normalizar_serial(s):
    return (s or "").strip().upper()


def _entrada(l):
    modulos = l.get("modulos_extra") or []
    if isinstance(modulos, str):
        modulos = [m.strip() for m in modulos.split(";") if m.strip()]
    return {
        "serial": normalizar_serial(l.get("serial")),
        "perfil": (l.get("perfil") or "").strip(),
        "modulos_extra": sorted(set(modulos)),
        "edicao_forcada": (l.get("edicao_forcada") or "").strip() or None,
        "justificativa": (l.get("justificativa") or "").strip() or None,
    }


def carregar(caminho, sha256_esperado=None, seriais_invalidos=()):
    with open(caminho, "rb") as f:
        bruto = f.read()
    if sha256_esperado and hashlib.sha256(bruto).hexdigest() != sha256_esperado.lower():
        raise ErroPrecadastro("sha256 do pre-cadastro nao confere: arquivo adulterado ou errado", "precadastro_adulterado")
    texto = bruto.decode("utf-8")
    if str(caminho).lower().endswith(".json"):
        doc = json.loads(texto)
        if doc.get("esquema") != "beta.precadastro/v1":
            raise ErroPrecadastro("esquema de pre-cadastro desconhecido", "precadastro_invalido")
        linhas = doc.get("maquinas") or []
    else:
        linhas = list(csv.DictReader(io.StringIO(texto)))
    tabela = {}
    for l in linhas:
        e = _entrada(l)
        if not e["serial"] or e["serial"].lower() in seriais_invalidos:
            raise ErroPrecadastro("linha do pre-cadastro com serie vazia ou generica: %r" % e["serial"], "serie_invalida")
        if not e["perfil"]:
            raise ErroPrecadastro("serie %s sem perfil" % e["serial"], "precadastro_invalido")
        if e["serial"] in tabela:
            raise ErroPrecadastro("serie duplicada no pre-cadastro: %s" % e["serial"], "serie_duplicada")
        tabela[e["serial"]] = e
    return tabela


def buscar(tabela, serial, seriais_invalidos=()):
    s = normalizar_serial(serial)
    if not s or s.lower() in seriais_invalidos:
        raise ErroPrecadastro("a maquina nao tem numero de serie utilizavel: use a pergunta ou o token", "serie_invalida")
    if s not in tabela:
        raise ErroPrecadastro("serie nao esta no pre-cadastro: use a pergunta", "serie_ausente")
    return tabela[s]
