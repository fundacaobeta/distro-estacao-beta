#!/usr/bin/env python3
"""Golden set de perguntas (R7).

Modos:
  (padrão)            checagem determinística, sem rede: fontes existem e contêm o
                      trecho literal, ids únicos, no mínimo 50 perguntas, regex válidas,
                      resposta_esperada coerente com deve_conter e nao_deve_conter.
  --responder CMD     executa CMD por pergunta (pergunta no stdin, resposta no stdout) e pontua.
  --respostas ARQ     pontua respostas já coletadas (JSONL com {"id", "resposta"}).

Saídas JSON em ferramentas/avaliacao/saida/: perguntas.json (checagem) e
perguntas-nota.json (pontuação). Códigos de saída: 0 ok, 1 falha, 2 uso incorreto.
"""
import argparse
import json
import re
import shlex
import subprocess
import sys
from pathlib import Path

import yaml

AQUI = Path(__file__).resolve().parent
RAIZ_PADRAO = AQUI.parents[2]
MINIMO_PERGUNTAS = 50
TIPOS = {"decisao", "contrato", "numero", "processo"}
STATUS = {"Aceito", "Proposto", "Substituído"}
DOMINIOS = {"produto", "estacao", "identidade", "gestao", "aplicativos",
            "servidores", "seguranca", "hardware", "setores", "laboratorio"}
CAMPOS = ["id", "dominio", "tipo", "status_fonte", "pergunta", "resposta_esperada",
          "deve_conter", "nao_deve_conter", "fonte"]


def normaliza(texto):
    return re.sub(r"\s+", " ", texto).strip()


def carrega(caminho):
    with open(caminho, encoding="utf-8") as f:
        dados = yaml.safe_load(f)
    if not isinstance(dados, list):
        raise ValueError("o arquivo de perguntas deve ser uma lista")
    return dados


def casa(padrao, texto):
    return re.search(padrao, texto, re.IGNORECASE | re.DOTALL) is not None


def pontua_resposta(p, resposta):
    """Devolve a lista de falhas de uma resposta; vazia significa acerto."""
    falhas = []
    for padrao in p.get("deve_conter", []):
        if not casa(padrao, resposta):
            falhas.append({"tipo": "faltou", "padrao": padrao})
    for padrao in p.get("nao_deve_conter", []):
        if casa(padrao, resposta):
            falhas.append({"tipo": "proibido", "padrao": padrao})
    return falhas


def status_da_adr(texto):
    m = re.search(r"^- \*\*Status:\*\*\s*(.+)$", texto, re.MULTILINE)
    return m.group(1).strip() if m else None


def checa(perguntas, raiz):
    """Devolve (erros, avisos) de estrutura e de fonte."""
    erros = []
    ids = set()
    dominios = set()
    if len(perguntas) < MINIMO_PERGUNTAS:
        erros.append({"id": None, "erro": f"há {len(perguntas)} perguntas; o mínimo é {MINIMO_PERGUNTAS}"})
    cache = {}
    for i, p in enumerate(perguntas):
        pid = p.get("id") if isinstance(p, dict) else None
        rotulo = pid or f"#{i + 1}"

        def erro(msg):
            erros.append({"id": rotulo, "erro": msg})

        if not isinstance(p, dict):
            erro("item não é um objeto")
            continue
        for campo in CAMPOS:
            if campo not in p:
                erro(f"campo ausente: {campo}")
        if pid in ids:
            erro("id repetido")
        ids.add(pid)
        if p.get("tipo") not in TIPOS:
            erro(f"tipo inválido: {p.get('tipo')!r}")
        if p.get("status_fonte") not in STATUS:
            erro(f"status_fonte inválido: {p.get('status_fonte')!r}")
        if p.get("dominio") not in DOMINIOS:
            erro(f"dominio inválido: {p.get('dominio')!r}")
        else:
            dominios.add(p["dominio"])
        deve = p.get("deve_conter") or []
        nao = p.get("nao_deve_conter") or []
        if not deve:
            erro("deve_conter vazio")
        regex_ok = True
        for padrao in list(deve) + list(nao):
            try:
                re.compile(padrao)
            except (re.error, TypeError) as e:
                erro(f"regex inválida {padrao!r}: {e}")
                regex_ok = False
        resposta = p.get("resposta_esperada") or ""
        if not resposta:
            erro("resposta_esperada vazia")
        elif regex_ok:
            for f in pontua_resposta(p, resposta):
                erro(f"resposta_esperada incoerente ({f['tipo']}: {f['padrao']})")
        fonte = p.get("fonte") or {}
        arquivo, trecho = fonte.get("arquivo"), fonte.get("trecho")
        if not arquivo or not trecho:
            erro("fonte precisa de arquivo e trecho")
            continue
        if Path(arquivo).is_absolute() or ".." in Path(arquivo).parts:
            erro(f"fonte deve ser caminho relativo à raiz: {arquivo}")
            continue
        caminho = raiz / arquivo
        if not caminho.is_file():
            erro(f"fonte não existe: {arquivo}")
            continue
        if arquivo not in cache:
            cache[arquivo] = caminho.read_text(encoding="utf-8")
        texto = cache[arquivo]
        if normaliza(trecho) not in normaliza(texto):
            erro(f"trecho não encontrado em {arquivo}: {trecho!r}")
        if arquivo.startswith("docs/adr/"):
            st = status_da_adr(texto)
            if st is None:
                erro(f"ADR sem linha de Status: {arquivo}")
            elif p.get("status_fonte") and p["status_fonte"] not in st:
                erro(f"status_fonte {p['status_fonte']!r} não consta no Status da ADR ({st!r})")
    for d in sorted(DOMINIOS - dominios):
        erros.append({"id": None, "erro": f"domínio sem pergunta: {d}"})
    return erros


def pontua(perguntas, respostas):
    """respostas: dict id -> texto. Devolve o relatório de nota."""
    itens, por_tipo = [], {}
    acertos = 0
    for p in perguntas:
        resposta = respostas.get(p["id"])
        if resposta is None:
            falhas = [{"tipo": "sem_resposta", "padrao": None}]
        else:
            falhas = pontua_resposta(p, resposta)
        ok = not falhas
        acertos += ok
        t = por_tipo.setdefault(p["tipo"], {"total": 0, "acertos": 0})
        t["total"] += 1
        t["acertos"] += ok
        itens.append({"id": p["id"], "tipo": p["tipo"], "ok": ok, "falhas": falhas})
    total = len(perguntas)
    return {
        "total": total,
        "acertos": acertos,
        "nota": round(acertos / total, 4) if total else 0.0,
        "por_tipo": por_tipo,
        "falhas": [i for i in itens if not i["ok"]],
    }


def executa_cmd(cmd, pergunta, timeout):
    try:
        r = subprocess.run(shlex.split(cmd), input=pergunta, capture_output=True,
                           text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as e:
        return None, f"erro_comando: {e}"
    if r.returncode != 0:
        return None, f"erro_comando: saída {r.returncode}: {r.stderr.strip()[:200]}"
    return r.stdout, None


def le_respostas(caminho):
    respostas = {}
    with open(caminho, encoding="utf-8") as f:
        for n, linha in enumerate(f, 1):
            if not linha.strip():
                continue
            try:
                obj = json.loads(linha)
                respostas[obj["id"]] = str(obj["resposta"])
            except (ValueError, KeyError, TypeError) as e:
                raise ValueError(f"{caminho}:{n}: linha inválida ({e})")
    return respostas


def grava(saida, nome, dados):
    saida.mkdir(parents=True, exist_ok=True)
    (saida / nome).write_text(json.dumps(dados, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--perguntas", default=str(AQUI / "perguntas.yaml"))
    ap.add_argument("--raiz", default=str(RAIZ_PADRAO), help="raiz onde as fontes são procuradas")
    ap.add_argument("--saida", default=str(RAIZ_PADRAO / "ferramentas/avaliacao/saida"))
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--responder", metavar="CMD", help="comando que lê a pergunta no stdin e responde no stdout")
    g.add_argument("--respostas", metavar="ARQ", help="JSONL com {id, resposta}")
    ap.add_argument("--timeout", type=int, default=120, help="segundos por pergunta em --responder")
    ap.add_argument("--minimo", type=float, default=None, help="nota mínima (0 a 1); abaixo dela sai com 1")
    a = ap.parse_args(argv)
    saida = Path(a.saida)

    try:
        perguntas = carrega(a.perguntas)
    except (OSError, ValueError, yaml.YAMLError) as e:
        print(f"ERRO: {e}", file=sys.stderr)
        return 2

    if not a.responder and not a.respostas:
        erros = checa(perguntas, Path(a.raiz))
        grava(saida, "perguntas.json", {"modo": "checagem", "perguntas": len(perguntas),
                                        "ok": not erros, "erros": erros})
        for e in erros:
            print(f"FALHA {e['id'] or '-'}: {e['erro']}")
        print(f"perguntas: {len(perguntas)}; erros: {len(erros)}")
        return 1 if erros else 0

    respostas, erros_cmd = {}, {}
    try:
        if a.respostas:
            respostas = le_respostas(a.respostas)
        else:
            for p in perguntas:
                texto, erro = executa_cmd(a.responder, p["pergunta"], a.timeout)
                if erro:
                    erros_cmd[p["id"]] = erro
                else:
                    respostas[p["id"]] = texto
    except (OSError, ValueError) as e:
        print(f"ERRO: {e}", file=sys.stderr)
        return 2
    rel = pontua(perguntas, respostas)
    for f in rel["falhas"]:
        if f["id"] in erros_cmd:
            f["falhas"] = [{"tipo": "erro_comando", "padrao": erros_cmd[f["id"]]}]
    rel["modo"] = "responder" if a.responder else "respostas"
    grava(saida, "perguntas-nota.json", rel)
    print(f"nota: {rel['nota']:.2%} ({rel['acertos']}/{rel['total']})")
    for tipo, t in sorted(rel["por_tipo"].items()):
        print(f"  {tipo}: {t['acertos']}/{t['total']}")
    for f in rel["falhas"][:20]:
        print(f"  falhou {f['id']}: " + "; ".join(f"{x['tipo']} {x['padrao']}" for x in f["falhas"]))
    if a.minimo is not None and rel["nota"] < a.minimo:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
