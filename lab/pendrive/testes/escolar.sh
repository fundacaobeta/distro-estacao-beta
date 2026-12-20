#!/usr/bin/env bash
# Edicao Escolar no pendrive universal (D33: rotulo de politica mais perfil, sem imagem propria).
# Invariantes provados sem rede, sem Docker e sem gravar em disco:
#   1. a entrada Escolar existe so sobre candidata Lite gravada e usa os MESMOS arquivos (kernel, initrd, raiz);
#   2. ela leva todos os argumentos de isolamento e, no fim, beta.edicao=escolar beta.perfil=escola;
#   3. as entradas das candidatas, a ordem e a entrada padrao nao mudam; Comum e candidata nao gravada sao recusadas;
#   4. o tamanho de BETA-BOOT que o gravador planeja e o mesmo com e sem a Escolar;
#   5. o gravador (simulacao) poe a entrada no menu por padrao e tira com --escolar nenhuma;
#   6. beta-edicao grava /run/beta/edicao e /run/beta/perfil, com falha fechada para aluno;
#   7. o modulo 11 registra a edicao no JSONL (beta.bancada/v1) e o menu da bancada separa a pasta de resultados.
# grub-script-check: roda se estiver no PATH; BETA_COM_DOCKER=1 roda num conteiner Debian (precisa da imagem debian:13).
set -u
AQUI=$(cd "$(dirname "$0")/.." && pwd)
RAIZ=$(cd "$AQUI/../.." && pwd)
M="python3 $AQUI/lib/manifesto.py"
P="$AQUI/imagens/pendrive/rootfs/usr/libexec/beta/pendrive"
T=$(mktemp -d "${TMPDIR:-/tmp}/beta-escolar-pendrive.XXXXXX"); trap 'rm -rf "$T"' EXIT
falhas=0
ok() { echo "  ok    $*"; }
falha() { echo "  FALHA $*"; falhas=$((falhas + 1)); }
mkdir -p "$T/p"; bash "$AQUI/testes/gerar-fixtures.sh" "$T/p" >/dev/null || { echo "falha ao gerar fixtures"; exit 1; }
MAN="$T/p/manifesto.json"
# Uma candidata Comum a mais no manifesto (so para provar a recusa; os arquivos nao importam aqui)
python3 - "$MAN" "$T/m-comum.json" <<'PY'
import copy, json, sys
m = json.load(open(sys.argv[1])); c = copy.deepcopy(m["candidatas"][0]); c["id"] = "debian-comum"; c["edicao"] = "comum"
m["candidatas"].append(c); json.dump(m, open(sys.argv[2], "w"))
PY

echo "== 1-3. menu GRUB com a entrada Escolar"
$M grub "$MAN" --ids debian-lite,alma-atomic-lite > "$T/sem.cfg" || falha "menu sem Escolar"
$M grub "$MAN" --ids debian-lite,alma-atomic-lite --escolar debian-lite > "$T/com.cfg" || falha "menu com Escolar"
[ "$(grep -c '^menuentry' "$T/com.cfg")" = 3 ] && ok "uma entrada a mais (3 = 2 candidatas + 1 Escolar)" || falha "numero de entradas: $(grep -c '^menuentry' "$T/com.cfg")"
grep -q "^menuentry '.*Escolar (aluno).*' --id debian-lite-escolar {" "$T/com.cfg" && ok "entrada debian-lite-escolar com rotulo Escolar (aluno)" || falha "falta a entrada debian-lite-escolar"
bloco() { awk -v id="--id $2 {" 'index($0, id){p=1} p{print} p && /^}/{exit}' "$1"; }
bloco "$T/com.cfg" debian-lite-escolar > "$T/esc.txt"; bloco "$T/com.cfg" debian-lite > "$T/lite.txt"
k_esc=$(awk '$1=="linux"{print $2}' "$T/esc.txt"); k_lite=$(awk '$1=="linux"{print $2}' "$T/lite.txt")
i_esc=$(awk '$1=="initrd"{print $2}' "$T/esc.txt"); i_lite=$(awk '$1=="initrd"{print $2}' "$T/lite.txt")
[ -n "$k_esc" ] && [ "$k_esc" = "$k_lite" ] && [ "$i_esc" = "$i_lite" ] && ok "Escolar usa o mesmo kernel e o mesmo initrd da Lite ($k_esc)" || falha "Escolar com arquivos diferentes da Lite: '$k_esc' '$i_esc'"
a_lite=$(awk '$1=="linux"{$1="";$2="";sub(/^  /,"");print}' "$T/lite.txt"); a_esc=$(awk '$1=="linux"{$1="";$2="";sub(/^  /,"");print}' "$T/esc.txt")
[ "$a_esc" = "$a_lite beta.edicao=escolar beta.perfil=escola" ] && ok "argumentos = os da Lite (raiz e isolamento) + beta.edicao=escolar beta.perfil=escola" || falha "argumentos da Escolar: '$a_esc'"
for arg in systemd.gpt_auto=0 fstab=no noresume systemd.mask=swap.target; do
  echo " $a_esc " | grep -q " $arg " || falha "Escolar sem o argumento de isolamento $arg"
done
grep -c "beta.edicao=escolar" "$T/com.cfg" | grep -qx 1 && ok "so a entrada Escolar leva beta.edicao=escolar" || falha "beta.edicao=escolar vazou para outra entrada"
head -n "$(grep -c '' "$T/sem.cfg")" "$T/com.cfg" | cmp -s - "$T/sem.cfg" && ok "entradas das candidatas, ordem e entrada padrao iguais ao menu sem Escolar" || falha "a Escolar mudou as entradas existentes"
$M grub "$MAN" --ids debian-lite --escolar debian-lite --padrao debian-lite-escolar --extra beta.auto=inventario > "$T/teste.cfg" && grep -q '^set default=debian-lite-escolar$' "$T/teste.cfg" \
  && awk '$1=="linux"' "$T/teste.cfg" | tail -1 | grep -q 'beta.perfil=escola beta.auto=inventario$' && ok "entrada Escolar pode ser a padrao do teste de boot (beta.auto no fim)" || falha "--padrao debian-lite-escolar"
$M grub "$T/m-comum.json" --ids debian-lite,debian-comum --escolar debian-comum >/dev/null 2>&1 && falha "aceitou Escolar sobre a Comum" || ok "Escolar sobre candidata Comum recusada (so Lite)"
$M grub "$MAN" --ids debian-lite --escolar alma-atomic-lite >/dev/null 2>&1 && falha "aceitou Escolar sobre candidata nao gravada" || ok "Escolar sobre candidata nao gravada recusada"
$M grub "$MAN" --ids debian-lite --padrao alma-atomic-lite-escolar >/dev/null 2>&1 && falha "aceitou padrao Escolar inexistente" || ok "entrada padrao Escolar sem --escolar recusada"
if command -v grub-script-check >/dev/null 2>&1; then
  for f in com teste; do grub-script-check "$T/$f.cfg" && ok "grub-script-check ($f.cfg)" || falha "grub-script-check reprovou $f.cfg"; done
elif [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  if docker run --rm -v "$T":/m:ro "${BETA_IMAGEM_DEBIAN:-debian:13}" sh -c 'apt-get update -qq >/dev/null && apt-get install -y -qq --no-install-recommends grub-common >/dev/null 2>&1 && grub-script-check /m/com.cfg && grub-script-check /m/teste.cfg'; then
    ok "grub-script-check em conteiner Debian (com.cfg e teste.cfg)"
  else falha "grub-script-check em conteiner reprovou o menu"; fi
else echo "  nao rodou: grub-script-check ausente (Linux ou BETA_COM_DOCKER=1)"; fi

echo "== 5. gravador (simulacao, fixture)"
SIM="bash $AQUI/preparar-pendrive.sh --pasta $T/p --sem-assinatura --alvo-arquivo $T/alvo.img --tamanho-alvo-mib 200 --ids debian-lite,alma-atomic-lite --simular"
if command -v zstd >/dev/null 2>&1; then
  BETA_PENDRIVE_RESERVA_MIB=40 BETA_PENDRIVE_FOLGA_MIB=3 BETA_PENDRIVE_BOOT_MIN_MIB=40 $SIM > "$T/s1.txt" 2>&1
  grep -q "entrada a mais 'edicao Escolar (aluno)' sobre debian-lite,alma-atomic-lite" "$T/s1.txt" && ok "gravador: Escolar no menu por padrao, sobre toda Lite gravada" || { tail -5 "$T/s1.txt"; falha "gravador sem a Escolar no plano"; }
  grep -q "menu do GRUB gerado: debian-lite,alma-atomic-lite,debian-lite-escolar,alma-atomic-lite-escolar$" "$T/s1.txt" && ok "gravador: menu gerado com as entradas Escolar depois das candidatas" || { grep 'menu do GRUB' "$T/s1.txt"; falha "gravador: menu gerado sem a Escolar"; }
  b1=$(grep -o 'BETA-BOOT *[0-9]* MiB' "$T/s1.txt")
  BETA_PENDRIVE_RESERVA_MIB=40 BETA_PENDRIVE_FOLGA_MIB=3 BETA_PENDRIVE_BOOT_MIN_MIB=40 $SIM --escolar nenhuma > "$T/s2.txt" 2>&1
  grep -q "entrada a mais .edicao Escolar" "$T/s2.txt" && falha "--escolar nenhuma ainda pos a Escolar" || ok "gravador: --escolar nenhuma tira a entrada"
  grep -q "menu do GRUB gerado: debian-lite,alma-atomic-lite$" "$T/s2.txt" && ok "gravador: --escolar nenhuma gera so as candidatas" || falha "gravador: menu com --escolar nenhuma"
  b2=$(grep -o 'BETA-BOOT *[0-9]* MiB' "$T/s2.txt")
  [ -n "$b1" ] && [ "$b1" = "$b2" ] && ok "gravador: BETA-BOOT do mesmo tamanho com e sem Escolar ($b1)" || falha "tamanho de BETA-BOOT mudou: '$b1' x '$b2'"
  bash "$AQUI/preparar-pendrive.sh" --pasta "$T/p" --sem-assinatura --alvo-arquivo "$T/a.img" --escolar 'x;y' --simular >/dev/null 2>&1; [ $? = 2 ] && ok "gravador: --escolar com caractere invalido sai com 2" || falha "gravador aceitou --escolar invalido"
else echo "  nao rodou: sem zstd"; fi

echo "== 6. beta-edicao (no boot)"
ed() { # id_arquivo cmdline -> "edicao perfil"
  printf '%s\n' "$1" > "$T/id"; printf '%s\n' "$2" > "$T/cmd"; rm -rf "${T:?}/run"
  BETA_PENDRIVE_ID_ARQ="$T/id" BETA_PENDRIVE_CMDLINE="$T/cmd" BETA_PENDRIVE_RUN="$T/run" sh "$P/beta-edicao" 2>/dev/null
  echo "$(cat "$T/run/edicao" 2>/dev/null) $(cat "$T/run/perfil" 2>/dev/null)"; }
caso() { r=$(ed "$1" "$2"); [ "$r" = "$3" ] && ok "beta-edicao: '$2' sobre '$1' -> $3" || falha "beta-edicao: '$2' sobre '$1' deu '$r', esperado '$3'"; }
ISO="boot=live systemd.gpt_auto=0 fstab=no noresume"
caso "debian-lite debian lite" "$ISO" "lite -"
caso "debian-lite debian lite" "$ISO beta.edicao=escolar beta.perfil=escola" "escolar escola"
caso "debian-lite debian lite" "$ISO beta.edicao=escolar" "escolar escola"
caso "debian-lite debian lite" "$ISO beta.edicao=escolar beta.perfil=escola-professor" "escolar escola-professor"
caso "debian-lite debian lite" "$ISO beta.edicao=escolar beta.perfil=admin" "escolar escola"
caso "debian-lite debian lite" "$ISO beta.edicao=escolar beta.perfil=\$(reboot)" "escolar escola"
caso "debian-lite debian lite" "$ISO beta.edicao=comum" "lite -"
caso "debian-lite debian lite" "$ISO beta.edicao=lite beta.edicao=escolar" "escolar escola"
caso "debian-comum debian comum" "$ISO beta.edicao=escolar" "escolar escola"
caso "x x invalida" "$ISO beta.edicao=escolar" "desconhecida -"
grep -q 'beta-edicao' "$P/beta-modo-pendrive" && ok "beta-modo-pendrive chama o beta-edicao no boot" || falha "beta-modo-pendrive nao chama o beta-edicao"

echo "== 7. bancada registra a edicao"
printf 'debian-lite debian lite\n' > "$T/id"; printf '%s beta.edicao=escolar beta.perfil=escola\n' "$ISO systemd.mask=swap.target" > "$T/cmd"
mkdir -p "$T/run2"; BETA_PENDRIVE_ID_ARQ="$T/id" BETA_PENDRIVE_CMDLINE="$T/cmd" BETA_PENDRIVE_RUN="$T/run2" sh "$P/beta-edicao"
mkdir -p "$T/sys"
BANCADA_SAIDA_BASE="$T/saida" BETA_PENDRIVE_ID_ARQ="$T/id" BETA_PENDRIVE_CMDLINE="$T/cmd" BETA_PENDRIVE_SYS="$T/sys" BETA_PENDRIVE_RUN="$T/run2" \
  bash "$AQUI/modulos/11-candidata-nativa.sh" > "$T/m11.txt" 2>&1
J=$(find "$T/saida" -name '11-candidata-nativa.jsonl' | head -1)
[ -n "$J" ] && grep -q '"teste":"debian-lite.edicao".*"obtido":"edicao=escolar perfil=escola"' "$J" && ok "modulo 11: JSONL registra edicao=escolar perfil=escola" || falha "modulo 11 nao registrou a edicao"
[ -n "$J" ] && grep -q '"teste":"debian-lite.escolar.cmdline".*"resultado":"ok"' "$J" && ok "modulo 11: confere beta.edicao=escolar na linha de comando" || falha "modulo 11 nao conferiu a linha de comando da Escolar"
[ -n "$J" ] && grep -q '"nome":"firmware-faltando".*"edicao":"escolar"' "$J" && ok "modulo 11: medidas levam edicao no contexto" || falha "medida sem edicao no contexto"
if [ -n "$J" ] && [ -f "$RAIZ/lab/bancada-x86/validar_bancada.py" ]; then
  python3 "$RAIZ/lab/bancada-x86/validar_bancada.py" --privacidade "$T/saida" >"$T/val.txt" 2>&1 && ok "JSONL no esquema beta.bancada/v1" || { tail -5 "$T/val.txt"; falha "JSONL fora do esquema beta.bancada/v1"; }
fi
grep -q '= escolar \] && ID=\$ID-escolar' "$P/beta-menu" && ok "menu da bancada: resultados da Escolar em bancada/<id>-escolar" || falha "menu da bancada mistura resultados da Escolar com os da Lite"

[ "$falhas" -eq 0 ] && echo "escolar no pendrive: ok" || { echo "escolar no pendrive: $falhas falha(s)"; exit 1; }
