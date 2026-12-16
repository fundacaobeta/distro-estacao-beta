#!/bin/bash
# Verificação estática dos artefatos de lab/ (office, desktop, agentes, corpus, resultados) e de pesquisa/compras:
# compila os .py, checa a sintaxe dos .sh e valida o JSON/JSONL/CSV versionados. Não roda benchmarks nem usa rede.
# Uso:  lab/verificar.sh        (de qualquer diretório; só caminhos relativos a este script)
# Chamada pelo Makefile da raiz:  make test
# Não entra em lab/wine (outro domínio, tem a própria verificação).
set -u
RAIZ=$(cd "$(dirname "$0")/.." && pwd); cd "$RAIZ" || exit 1
ERROS=0
for d in lab/office lab/desktop lab/agentes lab/corpus lab/resultados pesquisa/compras; do
  for f in "$d"/*.py; do [ -e "$f" ] || continue
    python3 - "$f" <<'P' || { echo "FALHA py: $f"; ERROS=$((ERROS+1)); }
import sys
compile(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1], "exec")
P
  done
  for f in "$d"/*.sh; do [ -e "$f" ] || continue; bash -n "$f" || { echo "FALHA sh: $f"; ERROS=$((ERROS+1)); }; done
done
python3 - <<'P' || ERROS=$((ERROS+1))
import csv, glob, json, sys
ok = True
for f in glob.glob("lab/resultados/rodada-*/*.json*"):
    try:
        if f.endswith(".jsonl"):
            [json.loads(l) for l in open(f, encoding="utf-8") if l.strip()]
        else:
            json.load(open(f, encoding="utf-8"))
    except Exception as e:
        ok = False; print("FALHA json:", f, e)
for f in glob.glob("lab/resultados/rodada-*/perda_texto*.json"):
    if any("exemplo_faltam" in r for r in json.load(open(f, encoding="utf-8"))):
        ok = False; print("FALHA: texto de documento em", f)
cab = ["arquivo", "origem_url", "nome_original", "sha256", "bytes", "licenca_nota"]
for f in glob.glob("lab/corpus/manifesto-*.csv"):
    rows = list(csv.DictReader(open(f, encoding="utf-8")))
    if list(rows[0]) != cab or any(len(r["sha256"]) != 64 for r in rows):
        ok = False; print("FALHA manifesto:", f)
sys.exit(0 if ok else 1)
P
find lab/office lab/desktop lab/agentes lab/corpus lab/resultados pesquisa/compras -name __pycache__ -prune -exec echo "aviso: __pycache__ em {}" \;
[ $ERROS -eq 0 ] && echo "verificar: ok" || { echo "verificar: $ERROS falha(s)"; exit 1; }
