#!/bin/sh
# Avaliação "rastreio": rastreabilidade de CA para teste (R2), números com evidência (R5) e validade
# de fatos externos (R6). Sem rede e sem chave. Tudo é aviso: sai sempre com 0 (a spec só bloqueia R1 e R3).
# Saída JSON: ferramentas/avaliacao/saida/rastreio.json, evidencias.json e validade.json.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(cd "$AQUI/../../.." && pwd)
if [ -n "${PY:-}" ]; then PYC=$PY
elif [ -x "$RAIZ/.venv/bin/python" ]; then PYC="$RAIZ/.venv/bin/python"
else PYC=python3; fi
cd "$RAIZ" || exit 1
echo "--- rastreio: CA das specs contra os testes (R2)"
"$PYC" "$AQUI/rastreio.py" || echo "AVISO: rastreio.py falhou (não bloqueia)"
echo "--- rastreio: números com evidência (R5)"
"$PYC" "$AQUI/evidencias.py" || echo "AVISO: há números que divergem do resultado versionado (não bloqueia)"
echo "--- rastreio: validade de fatos externos (R6)"
"$PYC" "$AQUI/validade.py" || echo "AVISO: validade.py falhou (não bloqueia)"
exit 0
