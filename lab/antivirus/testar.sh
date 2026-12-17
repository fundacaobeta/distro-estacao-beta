#!/bin/sh
# Testes curtos de lab/antivirus: sem rede e sem Docker por padrão.
# BETA_COM_DOCKER=1 refaz as medições em contêiner (rede, ~1,5 GB de disco, ~10 min).
set -eu
export BETA_AV_SAIDA=jsonl  # o teste lê o JSONL; no runner do GitHub há journald
cd "$(dirname "$0")"
F=0; falha() { echo "FALHA: $*"; F=$((F+1)); }
for s in estacao/beta-av-evento estacao/beta-av-pendrive testar.sh rodar-lab.sh; do sh -n "$s" || falha "sintaxe $s"; done
for s in medir-clamav.sh medir-onaccess.sh medir-reload.sh espelho.sh provar-pendrive.sh provar-smb.sh; do bash -n "$s" || falha "sintaxe $s"; done
for r in clamd.txt reload.txt espelho.txt pendrive.txt smb.txt clamonacc-prevencao-no.txt clamonacc-prevencao-yes.txt; do
  test -s "resultados/$r" || falha "resultado ausente: $r"
done
grep -q 'Verification OK' resultados/espelho.txt || falha "espelho sem verificação de assinatura"
grep -q "Can't verify database integrity" resultados/espelho.txt || falha "adulteração não detectada"
grep -q '"acao":"quarentena"' resultados/pendrive.txt || falha "pendrive sem quarentena"
# nada de caminho absoluto de máquina nem segredo nos arquivos versionados
if grep -rIl -E '/Users/|/home/[a-z]+/' --exclude=testar.sh . >/dev/null 2>&1; then falha "caminho absoluto"; fi
# tratador de evento: quarentena, escape de nome hostil (aspas, barra, quebra de linha) e JSON válido
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
NOME_HOSTIL="$T/a\"b\\c
BETA_AV_ACAO=forjado"
printf 'x' > "$NOME_HOSTIL"
CLAM_VIRUSEVENT_FILENAME="$NOME_HOSTIL" CLAM_VIRUSEVENT_VIRUSNAME='Teste.Assinatura' \
  BETA_AV_QUARENTENA="$T/q" BETA_AV_LOG_FALLBACK="$T/ev.jsonl" sh estacao/beta-av-evento
test ! -e "$NOME_HOSTIL" || falha "arquivo não saiu do lugar"
[ "$(find "$T/q" -mindepth 1 -maxdepth 1 ! -name '.*' ! -name '*meta*' | wc -l | tr -d ' ')" = 1 ] || falha "quarentena vazia"
[ "$(wc -l < "$T/ev.jsonl" | tr -d ' ')" = 1 ] || falha "evento quebrou em mais de uma linha"
python3 -c 'import json,sys; e=json.loads(open(sys.argv[1]).read()); assert e["acao"]=="quarentena", e; assert "\n" not in e["arquivo"]' "$T/ev.jsonl" || falha "JSON do evento"
# arquivo sumido: só registra
CLAM_VIRUSEVENT_FILENAME="$T/naoexiste" BETA_AV_LOG_FALLBACK="$T/ev2.jsonl" BETA_AV_QUARENTENA="$T/q" sh estacao/beta-av-evento
grep -q '"acao":"registrado"' "$T/ev2.jsonl" || falha "evento sem arquivo"
# ramo sem clamd: clamscan falso acha um arquivo; o script deve pôr em quarentena e sair com 1
mkdir -p "$T/bin" "$T/usb"; printf 'x' > "$T/usb/ruim.exe"
printf '#!/bin/sh\necho "%s: Eicar-Test-Signature FOUND"; exit 1\n' "$T/usb/ruim.exe" > "$T/bin/clamscan"
printf '#!/bin/sh\nexit 2\n' > "$T/bin/clamdscan"; chmod +x "$T/bin/clamscan" "$T/bin/clamdscan"
rc=0; PATH="$T/bin:$PATH" BETA_AV_EVENTO="$PWD/estacao/beta-av-evento" BETA_AV_QUARENTENA="$T/q3" \
  BETA_AV_LOG_FALLBACK="$T/ev3.jsonl" sh estacao/beta-av-pendrive "$T/usb" >/dev/null || rc=$?
[ "$rc" = 1 ] || falha "pendrive rc=$rc"
test ! -e "$T/usb/ruim.exe" && grep -q '"acao":"quarentena"' "$T/ev3.jsonl" || falha "pendrive sem quarentena no ramo clamscan"
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then sh ./rodar-lab.sh || falha "rodar-lab"; fi
[ $F -eq 0 ] && echo "lab/antivirus: ok" || { echo "lab/antivirus: $F falha(s)"; exit 1; }
