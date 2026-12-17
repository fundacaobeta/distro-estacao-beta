#!/bin/sh
# Teste de mutacao das baterias de travas (R4). So avisa: sobrevivente e achado, nao bloqueia.
# Saida: ferramentas/avaliacao/saida/mutacao.json. Variaveis: MUTACAO_AMOSTRA=N limita por bateria.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
SAIDA="$AQUI/../saida"; mkdir -p "$SAIDA"
PY=python3; [ -x "$RAIZ/.venv/bin/python" ] && PY="$RAIZ/.venv/bin/python"
set +e
"$PY" "$AQUI/mutar.py" --raiz "$RAIZ" --saida "$SAIDA/mutacao.json" ${MUTACAO_AMOSTRA:+--amostra "$MUTACAO_AMOSTRA"}
rc=$?
set -e
[ "$rc" -eq 0 ] || { echo "mutacao: a ferramenta falhou (codigo $rc)" >&2; exit 1; }
"$PY" - "$SAIDA/mutacao.json" <<'P'
import json, sys
d = json.load(open(sys.argv[1]))
for b in d["baterias"]:
    if b["base"] != "base-ok":
        print(f"AVISO mutacao: bateria {b['nome']} falha sem mutacao; nao avaliada")
    elif b["mortas"] == 0:
        print(f"AVISO mutacao: bateria {b['nome']} nao tem mutacao morta (CA4 nao atendido)")
    elif b["sobreviventes"]:
        print(f"AVISO mutacao: {b['nome']} com {b['sobreviventes']} mutacao(oes) sobrevivente(s)")
P
exit 0
