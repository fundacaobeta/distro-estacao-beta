#!/usr/bin/env bash
# bancada-titulo: Inventario de hardware (coletar.sh, validacao e consolidacao) e conferencia do nivel x86-64
# bancada-tempo: 1-2 min
# bancada-risco: leitura
# bancada-requer:
# bancada-comandos: python3 awk sed grep sha256sum
# bancada-pacotes-debian: python3 gawk sed grep coreutils pciutils
# bancada-pacotes-fedora: python3 gawk sed grep coreutils pciutils
# bancada-nota: nao altera nada. Rode tambem como root (sudo) para o coletor ver o serial da placa (o serial NAO vai no relatorio). coletar.ps1 fica no modulo 10.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"
b_inicio "01-inventario" "$0"

INV=$(b_repo ferramentas/inventario)
[ -f "$INV/coletar.sh" ] || { b_teste repo-inventario falha "ferramentas/inventario existe no repositorio" "" "ausente"; b_fim; exit $?; }
SAIDA_INV=$B_DIR/inventario
rm -rf "$SAIDA_INV"; mkdir -p "$SAIDA_INV"

# 1. coletar.sh nesta maquina (sem MAC, sem hostname)
if bash "$INV/coletar.sh" --saida "$SAIDA_INV" --sem-mac >"$B_DIR/coletar.log" 2>&1; then
  b_teste coletar-sh ok "coletar.sh termina com sucesso e grava um JSON"
else
  b_teste coletar-sh falha "coletar.sh termina com sucesso" "saida 0" "$(tail -n 3 "$B_DIR/coletar.log")"
fi
ARQ=$(ls "$SAIDA_INV"/*.json 2>/dev/null | head -1)
if [ -z "$ARQ" ]; then b_teste coletar-json falha "coletar.sh grava <id>.json" "1 arquivo" "nenhum"; b_fim; exit $?; fi

# 2. validar.py (esquema beta.inventario/v1)
if python3 "$INV/validar.py" -q "$SAIDA_INV" >"$B_DIR/validar.log" 2>&1; then
  b_teste validar ok "validar.py aceita o JSON no esquema beta.inventario/v1"
else
  b_teste validar falha "validar.py aceita o JSON" "sem erros" "$(tail -n 3 "$B_DIR/validar.log")"
fi

# 3. consolidar.py (CSV, resumo e relatorio) com esta unica maquina
if python3 "$INV/consolidar.py" "$SAIDA_INV" --saida "$B_DIR/consolidado" >"$B_DIR/consolidar.log" 2>&1 \
   && [ -s "$B_DIR/consolidado/maquinas.csv" ] && [ -s "$B_DIR/consolidado/resumo.json" ]; then
  b_teste consolidar ok "consolidar.py gera maquinas.csv, resumo.json e relatorio.md"
else
  b_teste consolidar falha "consolidar.py gera maquinas.csv e resumo.json" "arquivos gerados" "$(tail -n 3 "$B_DIR/consolidar.log")"
fi

# 4. Conferencia: o inventario concorda com a detecao do preparar.sh (CPU, RAM, UEFI, TPM, Secure Boot)?
python3 - "$ARQ" "$B_DIR/inventario-anonimo.json" > "$B_DIR/comparacao.tsv" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
print("nivel_x86_64\t%s" % d["cpu"].get("nivel_x86_64"))
print("nivel_metodo\t%s" % d["cpu"].get("nivel_metodo"))
print("ram_mb\t%s" % d.get("ram_mb"))
print("tpm\t%s" % (d["tpm"].get("versao") if d["tpm"].get("presente") else "ausente"))
print("secure_boot\t%s" % d.get("secure_boot"))
print("firmware\t%s" % d.get("firmware"))
print("cpu_modelo\t%s" % d["cpu"].get("modelo"))
# Copia sem o que identifica a maquina ou a pessoa: serial, rede, impressoras, origem do id.
for k in ("serial", "rede", "impressoras", "id_origem"):
    d.pop(k, None)
json.dump(d, open(sys.argv[2], "w"), indent=1, ensure_ascii=False)
PY
campo() { awk -F'\t' -v k="$1" '$1==k {print $2}' "$B_DIR/comparacao.tsv"; }
NIV=$(campo nivel_x86_64); RAM=$(campo ram_mb)
case "$NIV" in ""|None) NIV=0 ;; esac   # fora de x86 o coletor nao calcula nivel (0)
b_teste inventario-resumo info "Resumo do inventario (sem serial, rede nem impressoras)" "" \
  "cpu=$(campo cpu_modelo); nivel=$NIV (metodo $(campo nivel_metodo)); ram_mb=$RAM; firmware=$(campo firmware); tpm=$(campo tpm); secure_boot=$(campo secure_boot)"
if [ "$NIV" = "$AMB_X86_NIVEL" ]; then b_teste nivel-x86-confere ok "Nivel x86-64 do coletar.sh igual ao do preparar.sh" "v$AMB_X86_NIVEL" "v$NIV"
else b_teste nivel-x86-confere falha "Nivel x86-64 do coletar.sh igual ao do preparar.sh" "v$AMB_X86_NIVEL" "v$NIV"; fi
if [ -n "$RAM" ] && [ "$RAM" != None ]; then
  DIF=$(( RAM > AMB_RAM_MB ? RAM - AMB_RAM_MB : AMB_RAM_MB - RAM ))
  # o coletor arredonda; aceitamos ate 6% de diferenca
  if [ $((DIF * 100)) -le $((AMB_RAM_MB * 6)) ]; then b_teste ram-confere ok "RAM do coletar.sh bate com /proc/meminfo (ate 6%)" "~${AMB_RAM_MB} MB" "${RAM} MB"
  else b_teste ram-confere falha "RAM do coletar.sh bate com /proc/meminfo (ate 6%)" "~${AMB_RAM_MB} MB" "${RAM} MB"; fi
else
  b_teste ram-confere falha "coletar.sh informa a RAM" "numero" "ausente"
fi
b_medida nivel-x86-64 "${NIV:-0}" nivel
b_medida ram-total "${RAM:-0}" MB

# 5. Logica do nivel com cpuinfo de referencia (independe desta maquina): v1, v2 e v3 conhecidos
FIX=$INV/testes/fixtures
# O coletar.sh decide "e x86?" por uname -m. Em maquina arm, um uname de mentira so para estes testes deixa a logica rodar.
mkdir -p "$B_DIR/shim"; printf '#!/bin/sh\ncase "$1" in -m) echo x86_64 ;; *) exec /bin/uname "$@" ;; esac\n' > "$B_DIR/shim/uname"; chmod +x "$B_DIR/shim/uname"
[ -x /bin/uname ] || sed -i 's|/bin/uname|/usr/bin/uname|' "$B_DIR/shim/uname"
for par in core2-v1:1 nehalem-v2:2 haswell-v3:3; do
  arq=$FIX/cpuinfo-${par%%:*}.txt; esp=${par##*:}
  [ -f "$arq" ] || { b_teste "fixture-${par%%:*}" pulado "Fixture de cpuinfo ${par%%:*}" "" "" "arquivo ausente"; continue; }
  obt=$(PATH="$B_DIR/shim:$PATH" BETA_CPUINFO=$arq BETA_SEM_LDSO=1 bash "$INV/coletar.sh" --stdout --sem-mac 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin)["cpu"]["nivel_x86_64"])' 2>/dev/null)
  b_confere "coletar-fixture-${par%%:*}" "coletar.sh: cpuinfo ${par%%:*} vira nivel v$esp" "$esp" "$obt"
  # o mesmo arquivo pelo detector do preparar.sh (dois codigos independentes devem concordar)
  obt2=$( (BETA_CPUINFO=$arq BETA_SEM_LDSO=1 BETA_AMB_RAPIDO=1; export BETA_CPUINFO BETA_SEM_LDSO BETA_AMB_RAPIDO; amb_detectar >/dev/null 2>&1; echo "$AMB_X86_NIVEL") )
  b_confere "preparar-fixture-${par%%:*}" "lib/ambiente.sh: cpuinfo ${par%%:*} vira nivel v$esp" "$esp" "$obt2"
done

b_humano 1 inventario-envio "Se esta maquina e uma das 36 do laboratorio, anote no relatorio a faixa do experimento (E1 a E5, ver spec do laboratorio) fora dos arquivos, para o dono." "O dono sabe a qual faixa (RAM de 2 GB, 4 GB, 8 GB ou mais, portaria, usuarios) esta maquina pertence."
b_fim
