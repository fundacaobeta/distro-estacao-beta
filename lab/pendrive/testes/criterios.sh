#!/usr/bin/env bash
# Criterios de aceite de laboratorio/pendrives-de-teste que dao para provar sem contêiner, sem rede e sem gravar em disco.
# Uso: testes/criterios.sh   (precisa de zstd para gerar as fixtures)
set -u
AQUI=$(cd "$(dirname "$0")/.." && pwd)
M="python3 $AQUI/lib/manifesto.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/beta-pendrive-criterios.XXXXXX"); trap 'rm -rf "$T"' EXIT
falhas=0
ok() { echo "  ok    $*"; }
falha() { echo "  FALHA $*"; falhas=$((falhas + 1)); }

mkdir -p "$T/p"
bash "$AQUI/testes/gerar-fixtures.sh" "$T/p" >/dev/null || { echo "falha ao gerar fixtures"; exit 1; }

# CA7 laboratorio/pendrives-de-teste (parcial)
# Parcial: `grub-script-check` e `udevadm verify` so existem em Linux; aqui rodam quando estao no PATH e,
# sem eles, o teste diz que nao rodaram. O que vale em qualquer sistema: o menu gerado tem uma entrada por candidata
# com todos os argumentos de isolamento, e o validador do manifesto exige cada um deles.
echo "== CA7: menu GRUB, regra udev e argumentos de isolamento"
$M validar "$T/p/manifesto.json" --pasta "$T/p" >/dev/null 2>&1 && ok "manifesto de teste valido" || falha "manifesto de teste deveria ser valido"
$M grub "$T/p/manifesto.json" --ids debian-lite,alma-atomic-lite > "$T/grub.cfg" 2>/dev/null || falha "gerar menu"
[ "$(grep -c '^menuentry' "$T/grub.cfg")" = 2 ] && ok "uma entrada de menu por candidata" || falha "entradas do menu"
for arg in systemd.gpt_auto=0 fstab=no noresume systemd.mask=swap.target; do
  [ "$(grep -c "^ *linux .*[ ]$arg\([ ]\|\$\)" "$T/grub.cfg")" = 2 ] && ok "menu passa $arg em todas as entradas" || falha "menu sem $arg"
done
if command -v grub-script-check >/dev/null 2>&1; then
  grub-script-check "$T/grub.cfg" && ok "grub-script-check" || falha "grub-script-check reprovou o menu"
else echo "  nao rodou: grub-script-check ausente (so existe em Linux)"; fi
R="$AQUI/imagens/pendrive/rootfs/usr/lib/udev/rules.d/60-beta-isolamento.rules"
[ -s "$R" ] && ok "regra udev de isolamento existe" || falha "regra udev ausente"
if command -v udevadm >/dev/null 2>&1 && udevadm verify --help >/dev/null 2>&1; then
  udevadm verify "$R" >/dev/null 2>&1 && ok "udevadm verify" || falha "udevadm verify reprovou a regra"
else echo "  nao rodou: udevadm verify ausente (so existe em Linux)"; fi
for arg in systemd.gpt_auto=0 fstab=no noresume systemd.mask=swap.target; do
  python3 - "$T/p/manifesto.json" "$T/sem.json" "$arg" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
a = m["candidatas"][0]["boot"]["args"].split()
m["candidatas"][0]["boot"]["args"] = " ".join(x for x in a if x != sys.argv[3])
json.dump(m, open(sys.argv[2], "w"))
PY
  saida=$($M validar "$T/sem.json" 2>&1); rc=$?
  if [ "$rc" != 0 ] && echo "$saida" | grep -q "sem $arg"; then ok "o validador recusa manifesto sem $arg"; else falha "o validador aceitou manifesto sem $arg"; fi
done

[ "$falhas" -eq 0 ] && echo "criterios: ok" || { echo "criterios: $falhas falha(s)" >&2; exit 1; }
