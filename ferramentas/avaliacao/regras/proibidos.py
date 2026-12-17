#!/usr/bin/env python3
"""Varre os arquivos de produto atrás do que as ADRs proíbem (spec laboratorio/avaliacao-de-qualidade, R1).

Regras em config/proibidos.yaml. Sem rede. Sai com 0 (limpo ou só avisos e exceções) ou
1 (violação de item que bloqueia, ou regra mal formada). Toda exceção usada aparece na saída.
"""
import argparse
import json
import os
import re
import sys

import yaml

RAIZ_PADRAO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
PODAR = {".git", ".venv", "target", "node_modules", "__pycache__", ".terraform"}
LIMITE_BYTES = 1_000_000


def glob_regex(glob):
    """Glob com `**`, `*`, `?` e `{a,b}` para expressão regular sobre caminhos com `/`."""
    saida, i = [], 0
    while i < len(glob):
        c = glob[i]
        if glob.startswith("**/", i):
            saida.append("(?:.*/)?")
            i += 3
            continue
        if glob.startswith("**", i):
            saida.append(".*")
            i += 2
            continue
        if c == "*":
            saida.append("[^/]*")
        elif c == "?":
            saida.append("[^/]")
        elif c == "{":
            fim = glob.index("}", i)
            saida.append("(?:" + "|".join(re.escape(p) for p in glob[i + 1:fim].split(",")) + ")")
            i = fim
        else:
            saida.append(re.escape(c))
        i += 1
    return re.compile("^" + "".join(saida) + "$")


def casa(globs, caminho):
    return any(glob_regex(g).match(caminho) for g in globs)


def linhas_logicas(texto):
    """Junta linhas terminadas em barra invertida. Devolve (numero da primeira linha, texto)."""
    saida, atual, inicio = [], None, 0
    for n, linha in enumerate(texto.splitlines(), 1):
        if atual is None:
            atual, inicio = linha, n
        else:
            atual += " " + linha.lstrip()
        if atual.endswith("\\"):
            atual = atual[:-1].rstrip()
            continue
        saida.append((inicio, atual))
        atual = None
    if atual is not None:
        saida.append((inicio, atual))
    return saida


def regexes_do_item(item):
    """Lista de regex de conteúdo do item (instala + padrao)."""
    regs = []
    if item.get("instala"):
        alt = "|".join(item["instala"])
        nome = r"(?<![\w/.-])(?:%s)(?![\w-])" % alt
        regs.append(re.compile(r"(?<![-\w])install\b[^&;|]*?" + nome, re.I))
        regs.append(re.compile(r"^\s*(?:-\s*)?" + nome + r"\s*(?:[=<>][^#]*)?(?:#.*)?$", re.I))
        if item.get("executa"):
            # O programa chamado como comando: início da linha, depois de ; & | ( ou aspas, then, do.
            regs.append(re.compile(r"(?:^\s*|[;&|(\"']\s*|\bthen\s+|\bdo\s+)" + nome + r"(?=\s|$)", re.I))
    if item.get("padrao"):
        regs.append(re.compile(item["padrao"], re.I))
    return regs


FROM = re.compile(r"^\s*FROM\s+(?:--\S+\s+)*(\S+)(?:\s+AS\s+(\S+))?", re.I)
DIGEST = re.compile(r"@sha256:[0-9a-f]{64}")


def achados_from(linhas):
    estagios, achados = set(), []
    for n, texto in linhas:
        m = FROM.match(texto)
        if not m:
            continue
        imagem, nome = m.group(1), m.group(2)
        if nome:
            estagios.add(nome.lower())
        if imagem.lower() == "scratch" or imagem.lower() in estagios or "$" in imagem or DIGEST.search(imagem):
            continue
        achados.append((n, texto))
    return achados


def carregar_regras(caminho):
    with open(caminho, encoding="utf-8") as f:
        dados = yaml.safe_load(f)
    erros = []
    ids = set()
    for item in dados.get("itens", []):
        iid = item.get("id", "?")
        if iid in ids:
            erros.append(f"{iid}: id repetido")
        ids.add(iid)
        for campo in ("id", "descricao", "adr"):
            if not item.get(campo):
                erros.append(f"{iid}: falta {campo}")
        if not any(item.get(k) for k in ("instala", "padrao", "arquivo", "tipo")):
            erros.append(f"{iid}: sem instala, padrao, arquivo nem tipo")
        if item.get("nivel", "bloqueia") not in ("bloqueia", "aviso"):
            erros.append(f"{iid}: nivel invalido")
        for exc in item.get("excecoes", []) or []:
            if not exc.get("caminho") or not str(exc.get("motivo", "")).strip():
                erros.append(f"{iid}: excecao sem caminho ou sem motivo")
        for chave in ("padrao", "arquivo"):
            if item.get(chave):
                try:
                    re.compile(item[chave])
                except re.error as e:
                    erros.append(f"{iid}: {chave} invalido ({e})")
    return dados, erros


def listar_arquivos(raiz, produto, ignorar):
    regs_ignorar = [glob_regex(g) for g in ignorar]
    for base, dirs, nomes in os.walk(raiz):
        rel_base = os.path.relpath(base, raiz).replace(os.sep, "/")
        # Poda o diretório inteiro quando um glob de `ignorar` cobre tudo dentro dele (evita descer em terceiros).
        dirs[:] = sorted(
            d for d in dirs
            if d not in PODAR
            and not any(r.match(d if rel_base == "." else f"{rel_base}/{d}/_") for r in regs_ignorar)
        )
        for nome in sorted(nomes):
            rel = os.path.relpath(os.path.join(base, nome), raiz).replace(os.sep, "/")
            if casa(produto, rel) and not casa(ignorar, rel):
                yield rel


def varrer(raiz, dados):
    produto, ignorar = dados["produto"], dados.get("ignorar", [])
    itens = dados.get("itens", [])
    pre = {i["id"]: regexes_do_item(i) for i in itens}
    arq_re = {i["id"]: re.compile(i["arquivo"], re.I) for i in itens if i.get("arquivo")}
    achados, usadas = [], set()

    def registrar(item, rel, linha, trecho):
        excecao = next((e for e in item.get("excecoes", []) or [] if casa([e["caminho"]], rel)), None)
        if excecao:
            usadas.add((item["id"], excecao["caminho"]))
        achados.append({
            "id": item["id"], "nivel": item.get("nivel", "bloqueia"), "arquivo": rel, "linha": linha,
            "trecho": trecho.strip()[:160], "adr": item["adr"], "descricao": item["descricao"],
            "estado": "excecao" if excecao else "violacao", "motivo": excecao["motivo"] if excecao else None,
        })

    for rel in listar_arquivos(raiz, produto, ignorar):
        escopo = [i for i in itens if not i.get("onde") or casa(i["onde"], rel)]
        if not escopo:
            continue
        for item in escopo:
            if item["id"] in arq_re and arq_re[item["id"]].search(rel):
                registrar(item, rel, 0, rel)
        caminho = os.path.join(raiz, rel)
        if os.path.getsize(caminho) > LIMITE_BYTES:
            continue
        try:
            with open(caminho, encoding="utf-8") as f:
                texto = f.read()
        except (UnicodeDecodeError, OSError):
            continue
        linhas = linhas_logicas(texto)
        for item in escopo:
            if item.get("tipo") == "from-sem-digest":
                for n, t in achados_from(linhas):
                    registrar(item, rel, n, t)
            for n, t in linhas:
                if any(r.search(t) for r in pre[item["id"]]):
                    registrar(item, rel, n, t)
    vencidas = [
        {"id": i["id"], "caminho": e["caminho"]}
        for i in itens for e in i.get("excecoes", []) or [] if (i["id"], e["caminho"]) not in usadas
    ]
    return achados, vencidas


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--raiz", default=RAIZ_PADRAO)
    ap.add_argument("--regras")
    ap.add_argument("--json", dest="saida_json")
    a = ap.parse_args(argv)
    raiz = os.path.abspath(a.raiz)
    regras = a.regras or os.path.join(raiz, "config/proibidos.yaml")
    saida_json = a.saida_json or os.path.join(raiz, "ferramentas/avaliacao/saida/proibidos.json")

    dados, erros = carregar_regras(regras)
    for item in dados.get("itens", []):
        if not os.path.isfile(os.path.join(raiz, "docs/adr", item.get("adr", "?") + ".md")):
            erros.append(f"{item.get('id')}: ADR inexistente: {item.get('adr')}")
    if erros:
        for e in erros:
            print(f"ERRO regra: {e}", file=sys.stderr)
        return 1

    achados, vencidas = varrer(raiz, dados)
    viol = [x for x in achados if x["estado"] == "violacao"]
    bloqueiam = [x for x in viol if x["nivel"] == "bloqueia"]
    avisos = [x for x in viol if x["nivel"] == "aviso"]
    excecoes = [x for x in achados if x["estado"] == "excecao"]

    for x in bloqueiam:
        print(f"BLOQUEIA {x['id']}: {x['arquivo']}:{x['linha']}  {x['trecho']}\n         ADR {x['adr']}: {x['descricao']}")
    for x in avisos:
        print(f"aviso    {x['id']}: {x['arquivo']}:{x['linha']}  {x['trecho']}")
    for x in excecoes:
        print(f"excecao  {x['id']}: {x['arquivo']}:{x['linha']}  ({x['motivo']})")
    for v in vencidas:
        print(f"aviso    excecao sem uso: {v['id']} {v['caminho']}")
    resumo = {"bloqueiam": len(bloqueiam), "avisos": len(avisos), "excecoes": len(excecoes),
              "excecoes_sem_uso": len(vencidas), "itens": len(dados.get("itens", []))}
    print("RESUMO proibidos " + " ".join(f"{k}={v}" for k, v in resumo.items()))

    os.makedirs(os.path.dirname(saida_json), exist_ok=True)
    with open(saida_json, "w", encoding="utf-8") as f:
        json.dump({"modulo": "proibidos", "resumo": resumo, "achados": achados, "excecoes_sem_uso": vencidas},
                  f, ensure_ascii=False, indent=2)
        f.write("\n")
    return 1 if bloqueiam else 0


if __name__ == "__main__":
    sys.exit(main())
