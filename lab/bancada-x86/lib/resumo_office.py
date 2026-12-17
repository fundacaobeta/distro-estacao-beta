#!/usr/bin/env python3
"""Resume o office.jsonl de uma rodada e compara com a rodada-1 nos documentos em comum.

Uso: resumo_office.py NOVO.jsonl [BASE.jsonl]
Saida (TSV, uma linha por item): chave<TAB>valor<TAB>unidade<TAB>contexto  (contexto: k=v;k=v)
So usa campos de medida (codigos de saida, tempos, RSS, similaridade); nao copia conteudo de documento."""
import json
import os
import statistics
import sys


def carrega(p):
    return [json.loads(l) for l in open(p, encoding="utf-8") if l.strip()]


def chave(o):
    return (o.get("app", "").split("-")[0], os.path.basename(o.get("arquivo", "")))


def med(v):
    v = [x for x in v if isinstance(x, (int, float))]
    return round(statistics.median(v), 3) if v else None


def main(a):
    novo = carrega(a[0])
    base = {chave(o): o for o in carrega(a[1])} if len(a) > 1 and os.path.exists(a[1]) else {}
    apps = sorted({o.get("app", "?") for o in novo})
    for app in apps:
        docs = [o for o in novo if o.get("app") == app]
        n = len(docs)
        ok_abre = sum(1 for o in docs if o.get("abre_exit") == 0)
        print(f"docs-{app}\t{n}\tdocs\tapp={app}")
        print(f"abre-ok-{app}\t{ok_abre}\tdocs\tapp={app};total={n}")
        if any("pdf_exit" in o for o in docs):
            print(f"pdf-ok-{app}\t{sum(1 for o in docs if o.get('pdf_exit') == 0)}\tdocs\tapp={app};total={n}")
        for campo, un in (("abre_s", "s"), ("abre_rss_kb", "KiB"), ("pdf_s", "s"), ("texto_sim", "razao")):
            m = med([o.get(campo) for o in docs])
            if m is not None:
                print(f"mediana-{campo.replace('_', '-')}-{app}\t{m}\t{un}\tapp={app};n={n}")
        comuns = [(o, base[chave(o)]) for o in docs if chave(o) in base]
        if comuns:
            dif = 0
            for o, b in comuns:
                if (o.get("abre_exit"), o.get("pdf_exit")) != (b.get("abre_exit"), b.get("pdf_exit")):
                    dif += 1
                elif isinstance(o.get("texto_sim"), (int, float)) and isinstance(b.get("texto_sim"), (int, float)) \
                        and abs(o["texto_sim"] - b["texto_sim"]) > 0.01:
                    dif += 1
            print(f"divergentes-rodada1-{app}\t{dif}\tdocs\tapp={app};em_comum={len(comuns)};base=rodada-1 (arm64, conteiner)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
