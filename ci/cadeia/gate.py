#!/usr/bin/env python3
"""Gate por linha de base sobre o achados.tsv do varrer.sh.

Uso: gate.py --achados achados.tsv --fonte DIR [--base base/achados.json] [--atualizar-base]

Regras:
  - Segredo (gitleaks) e CVE bloqueante do Grype (crítico/alto com correção) sempre
    bloqueiam e nunca entram na base.
  - Os demais achados 'bloqueia' são comparados com a base. Só o que excede a base
    bloqueia (código 1). O que some da base vira aviso para travar o ganho
    (rode --atualizar-base); não falha.
  - Impressão digital: sha256 de ferramenta | regra | arquivo | trecho normalizado.
    Sem número de linha: o achado sobrevive a edições acima dele. O trecho é a linha
    do arquivo com espaços colapsados. Em regras que valem para o arquivo inteiro
    (Dockerfile do Checkov) o trecho é vazio, para uma troca de FROM não contar
    como achado novo. Achados idênticos no mesmo arquivo contam como um multiconjunto.
  - --atualizar-base regrava a base com os bloqueios atuais (exceto os sempre bloqueantes).
Código de saída: 0 sem achado novo; 1 com achado novo ou bloqueio permanente; 2 erro.
"""
import argparse
import collections
import hashlib
import json
import os
import re
import sys

SEMPRE = {"gitleaks", "gitleaks-historico", "grype"}
AQUI = os.path.dirname(os.path.abspath(__file__))
BASE_PADRAO = os.path.join(AQUI, "base", "achados.json")


def trecho(fonte, arq, lin, ferr, regra):
    if ferr == "checkov" and regra.startswith("CKV_DOCKER_"):
        return ""
    try:
        n = int(lin)
        with open(os.path.join(fonte, arq), encoding="utf-8", errors="replace") as f:
            for i, l in enumerate(f, 1):
                if i == n:
                    return re.sub(r"\s+", " ", l).strip()[:200]
    except (ValueError, OSError):
        pass
    return ""


def ler(achados, fonte):
    """Devolve (permanentes, lista de dicts de bloqueios comparáveis)."""
    perm, comp = [], []
    with open(achados, encoding="utf-8") as f:
        for linha in f:
            c = linha.rstrip("\n").split("\t")
            if len(c) < 5 or c[1] != "bloqueia":
                continue
            ferr, _, loc, regra = c[0], c[1], c[2], c[3]
            if ferr in SEMPRE:
                perm.append(c)
                continue
            m = re.match(r"^(.*):(\d+)$", loc)
            arq, lin = (m.group(1), m.group(2)) if m else (loc, "")
            t = trecho(fonte, arq, lin, ferr, regra)
            ident = hashlib.sha256("|".join((ferr, regra, arq, t)).encode()).hexdigest()[:16]
            comp.append({"id": ident, "ferramenta": ferr, "regra": regra, "arquivo": arq,
                         "trecho": t, "linha": lin, "detalhe": c[5] if len(c) > 5 else ""})
    return perm, comp


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--achados", required=True)
    ap.add_argument("--fonte", required=True)
    ap.add_argument("--base", default=BASE_PADRAO)
    ap.add_argument("--atualizar-base", action="store_true")
    a = ap.parse_args()

    perm, comp = ler(a.achados, a.fonte)
    atual = collections.Counter(x["id"] for x in comp)
    info = {x["id"]: x for x in comp}

    if a.atualizar_base:
        itens = [{"id": i, "ferramenta": info[i]["ferramenta"], "regra": info[i]["regra"],
                  "arquivo": info[i]["arquivo"], "trecho": info[i]["trecho"], "n": n}
                 for i, n in atual.items()]
        itens.sort(key=lambda x: (x["ferramenta"], x["arquivo"], x["regra"], x["id"]))
        os.makedirs(os.path.dirname(a.base), exist_ok=True)
        with open(a.base, "w", encoding="utf-8") as f:
            json.dump({"versao": 1, "total": sum(atual.values()), "achados": itens}, f,
                      ensure_ascii=False, indent=1, sort_keys=True)
            f.write("\n")
        print(f"base regravada: {a.base} ({len(itens)} impressões, {sum(atual.values())} achados)")
    else:
        if not os.path.isfile(a.base):
            print(f"sem base: {a.base} (use --atualizar-base)", file=sys.stderr)
            return 2
        with open(a.base, encoding="utf-8") as f:
            base = json.load(f)
        antes = {x["id"]: x for x in base["achados"]}
        novos = []
        for i, n in atual.items():
            exc = n - antes.get(i, {"n": 0})["n"]
            if exc > 0:
                novos += [x for x in comp if x["id"] == i][-exc:]
        sumiram = []
        for i, x in antes.items():
            falta = x["n"] - atual.get(i, 0)
            if falta > 0:
                sumiram.append((x, falta))
        if sumiram:
            total = sum(f for _, f in sumiram)
            print(f"AVISO: {total} achado(s) da base não existem mais; rode "
                  f"'sh ci/cadeia/varrer.sh --atualizar-base .' e confirme a base para travar o ganho:", file=sys.stderr)
            for x, f in sumiram[:10]:
                print(f"  - {x['ferramenta']} {x['regra']} {x['arquivo']} (x{f})", file=sys.stderr)
            if len(sumiram) > 10:
                print(f"  ... e mais {len(sumiram) - 10}", file=sys.stderr)
        print(f"gate: {sum(atual.values())} bloqueio(s) na varredura, {sum(x['n'] for x in antes.values())} na base, "
              f"{len(novos)} novo(s), {len(perm)} sem base")
        for x in novos:
            print(f"  NOVO {x['ferramenta']} {x['arquivo']}:{x['linha']} {x['regra']} {x['detalhe']}", file=sys.stderr)
        if novos:
            sys.stdout.flush()
    for c in perm:
        print(f"  BLOQUEIO PERMANENTE {c[0]} {c[2]} {c[3]} {c[4]}", file=sys.stderr)
    if perm or (not a.atualizar_base and novos):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
