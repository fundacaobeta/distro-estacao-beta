#!/bin/sh
# Avaliação "regras": decisões das ADRs como regras (R1) e testes pulados contra a base (R3).
# Sem rede e sem chave. Sai com 0 (ok ou só avisos) ou 1 (alguma regra bloqueia).
# Saída JSON: ferramentas/avaliacao/saida/proibidos.json e pulados.json.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
if [ -n "${PY:-}" ]; then PYC=$PY
elif [ -x "$RAIZ/.venv/bin/python" ]; then PYC="$RAIZ/.venv/bin/python"
else PYC=python3; fi
rc=0
echo "--- regras: proibidos (R1)"
"$PYC" "$AQUI/proibidos.py" || rc=1
echo "--- regras: pulados (R3)"
"$PYC" "$AQUI/pulados.py" --comparar || rc=1
exit "$rc"
