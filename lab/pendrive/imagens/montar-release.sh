#!/bin/sh
# Junta os .meta dos ativos num manifesto beta.pendrive/v2, valida, assina (se houver chave) e escreve os
# arquivos de apoio do release. Roda no job final do workflow (sem os ativos grandes: so os .meta).
# Uso: montar-release.sh PASTA_META SAIDA_DIR VERSAO COMMIT
# Assinatura: se MINISIGN_CHAVE (caminho de um arquivo com a chave privada) existir, assina com minisign.
#   A senha vem de MINISIGN_SENHA (variavel de ambiente de um segredo). Sem chave, NAO assina e diz isso.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
M="python3 $AQUI/../lib/manifesto.py"
META=${1:?pasta dos .meta}; OUT=${2:?saida}; VERSAO=${3:?versao}; COMMIT=${4:?commit}
mkdir -p "$OUT"
ESP=$(ls "$META"/beta-esp.meta.json 2>/dev/null | head -1)
[ -n "$ESP" ] || { echo "ERRO: falta beta-esp.meta.json em $META" >&2; exit 1; }
# shellcheck disable=SC2046
$M gerar --versao "$VERSAO" --commit "$COMMIT" --bancada-commit "$COMMIT" "$ESP" $(ls "$META"/*.meta | sort) > "$OUT/manifesto.json"
$M validar "$OUT/manifesto.json"
if [ -n "${MINISIGN_CHAVE:-}" ] && [ -f "$MINISIGN_CHAVE" ]; then
  printf '%s\n' "${MINISIGN_SENHA:-}" | minisign -S -s "$MINISIGN_CHAVE" -m "$OUT/manifesto.json" -x "$OUT/manifesto.json.minisig" -t "beta.pendrive/v1 $VERSAO"
  echo "assinado: manifesto.json.minisig"
else
  echo "SEM-ASSINATURA: nao ha chave minisign configurada. O gravador recusa este manifesto com --executar." > "$OUT/SEM-ASSINATURA.txt"
  echo "AVISO: manifesto NAO assinado (sem chave configurada)." >&2
fi
$M capacidade "$OUT/manifesto.json" > "$OUT/CAPACIDADE.md"
python3 - "$OUT/manifesto.json" > "$OUT/REMONTAR.txt" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
print("Remontar e conferir (Linux, macOS; no Windows use o WSL ou o Git Bash):\n")
ativos = [m["esp"]] + [a for c in m["candidatas"] for a in (c["arquivos"]["kernel"], c["arquivos"]["initrd"], c["arquivos"]["raiz"])]
for a in ativos:
    if a["partes"]:
        print("cat %s.parte-* > %s" % (a["arquivo"], a["arquivo"]))
    print('echo "%s  %s" | shasum -a 256 -c -' % (a["sha256"], a["arquivo"]))
print("\nO gravador (preparar-pendrive.sh --pasta) faz isso sozinho: basta baixar todos os arquivos para uma pasta.")
PY
( cd "$OUT" && for f in manifesto.json CAPACIDADE.md REMONTAR.txt; do sha256sum "$f"; done > SHA256SUMS-APOIO )
ls -la "$OUT"
