#!/usr/bin/env bash
# Prova os CA do módulo perguntas com fixtures próprias. Sem rede, sem tocar no repositório real.
set -u
cd "$(dirname "$0")/../../.." || exit 1
PY=.venv/bin/python
[ -x "$PY" ] || PY=python3
out=$("$PY" -m unittest discover -s ferramentas/avaliacao/perguntas -p 'test_*.py' 2>&1)
rc=$?
echo "$out" | tail -n 15
total=$(echo "$out" | sed -n 's/^Ran \([0-9]*\) tests\{0,1\}.*/\1/p' | tail -1)
pulado=$(echo "$out" | sed -n 's/.*skipped=\([0-9]*\).*/\1/p' | tail -1)
total=${total:-0}; pulado=${pulado:-0}
if [ "$rc" -eq 0 ]; then
  echo "RESUMO ok=$((total - pulado)) falhou=0 pulado=$pulado"
  echo "OK"
else
  echo "RESUMO ok=0 falhou=$total pulado=$pulado"
  echo "FALHOU"
fi
exit "$rc"
