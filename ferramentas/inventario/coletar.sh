#!/usr/bin/env bash
# coletar.sh - inventario de hardware de uma maquina Linux, esquema beta.inventario/v1.
#
# Uso:
#   ./coletar.sh [--saida DIR] [--hostname] [--sem-mac] [--stdout]
#   BETA_INVENTARIO_SAIDA=/mnt/pendrive/inv ./coletar.sh
#
# Grava DIR/<id_maquina>.json (padrao: ./inventario-saida). Roda sem root; como
# root le tambem o serial da placa (/sys/class/dmi/id/product_serial).
# Depende de bash, coreutils, sed, awk, grep. Usa lspci, lpstat, lpoptions e
# mokutil se existirem. Nao coleta usuario nem hostname (hostname so com --hostname).
#
# Nivel x86-64: primeiro `ld.so --help` (glibc 2.33+ lista "x86-64-vN (supported,
# searched)"); se nao der, deriva de /proc/cpuinfo flags com a definicao do
# psABI (mesma lista do glibc). Ver README.md.
#
# Variaveis so para teste:
#   BETA_CPUINFO=arquivo   usa este arquivo no lugar de /proc/cpuinfo
#   BETA_SEM_LDSO=1        nao consulta ld.so (forca o metodo por flags)
#   BETA_LDSO_SAIDA=arq    usa o texto deste arquivo no lugar da saida de ld.so --help
set -u
export LC_ALL=C

VERSAO_COLETOR="1.0.0"
SAIDA="${BETA_INVENTARIO_SAIDA:-./inventario-saida}"
COM_HOSTNAME=0
SEM_MAC=0
PARA_STDOUT=0

while [ $# -gt 0 ]; do
  case "$1" in
    --saida) SAIDA="${2:?--saida pede um diretorio}"; shift 2 ;;
    --hostname) COM_HOSTNAME=1; shift ;;
    --sem-mac) SEM_MAC=1; shift ;;
    --stdout) PARA_STDOUT=1; shift ;;
    -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "opcao desconhecida: $1" >&2; exit 2 ;;
  esac
done

AVISOS=()
aviso() { AVISOS+=("$1"); }

# ---------- JSON ----------
# js "texto": string JSON escapada, ou null se vazio.
js() {
  if [ -z "${1:-}" ]; then printf 'null'; return; fi
  local s
  s=$(printf '%s' "$1" | tr '\n\r' '  ' | tr -d '\000-\010\013\014\016-\037' |
      { iconv -f UTF-8 -t UTF-8 -c 2>/dev/null || cat; } |
      sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/\t/\\t/g')
  printf '"%s"' "$s"
}
# jn "numero": inteiro ou null.
jn() { case "${1:-}" in ''|*[!0-9]*) printf 'null' ;; *) printf '%s' "$1" ;; esac; }
# jb "true|false|": booleano ou null.
jb() { case "${1:-}" in true|false) printf '%s' "$1" ;; *) printf 'null' ;; esac; }

ler() { [ -r "$1" ] && head -n1 "$1" 2>/dev/null | tr -d '\n' || true; }

# texto util: descarta marcadores de preenchimento de fabricante.
util() {
  local v="${1:-}"
  case "$(printf '%s' "$v" | tr 'A-Z' 'a-z')" in
    ''|'to be filled by o.e.m.'|'default string'|'system serial number'|'not specified'|\
    'none'|'n/a'|'0'|'unknown'|'not applicable'|'system product name'|'o.e.m.'|'oem'|\
    '123456789'|'0123456789'|'*') v='' ;;
  esac
  printf '%s' "$v"
}

# ---------- identificacao ----------
DMI=/sys/class/dmi/id
FABRICANTE=$(util "$(ler $DMI/sys_vendor)")
MODELO=$(util "$(ler $DMI/product_name)")
[ -z "$MODELO" ] && MODELO=$(util "$(ler $DMI/product_version)")
SERIAL=$(util "$(ler $DMI/product_serial)")
UUID_SMBIOS=$(util "$(ler $DMI/product_uuid)")
if [ -z "$SERIAL" ]; then if [ "$(id -u)" = 0 ]; then aviso "serial_indisponivel"; else aviso "serial_indisponivel_sem_root"; fi; fi

# ---------- CPU ----------
CPUINFO="${BETA_CPUINFO:-/proc/cpuinfo}"
ARQ=$(uname -m)
CPU_MODELO=$(awk -F': *' '/^model name/ {print $2; exit}' "$CPUINFO" 2>/dev/null)
[ -z "$CPU_MODELO" ] && CPU_MODELO=$(awk -F': *' '/^(Model|Hardware|cpu model)/ {print $2; exit}' "$CPUINFO" 2>/dev/null)
CPU_VENDOR=$(awk -F': *' '/^vendor_id/ {print $2; exit}' "$CPUINFO" 2>/dev/null)
CPU_LOGICOS=$(grep -c '^processor' "$CPUINFO" 2>/dev/null || true)
# nucleos fisicos = pares unicos (physical id, core id); sem eles, usa "cpu cores".
CPU_FISICOS=$(awk -F': *' '
  /^physical id/ {p=$2} /^core id/ {c=$2; seen[p","c]=1}
  END {n=0; for (k in seen) n++; if (n>0) print n}' "$CPUINFO" 2>/dev/null)
if [ -z "$CPU_FISICOS" ]; then
  CPU_FISICOS=$(awk -F': *' '/^cpu cores/ {print $2; exit}' "$CPUINFO" 2>/dev/null)
fi
FLAGS=" $(awk -F': *' '/^flags/ {print $2; exit}' "$CPUINFO" 2>/dev/null) "
tem_flag() { case "$FLAGS" in *" $1 "*) return 0 ;; *) return 1 ;; esac; }
todas_flags() { local f; for f in "$@"; do tem_flag "$f" || return 1; done; return 0; }

CPU64=null
NIVEL=null
METODO=indisponivel
V1=null; V2=null; V3=null; V4=null

if [ "$ARQ" = "x86_64" ] || [ "$ARQ" = "i686" ] || [ "$ARQ" = "i386" ]; then
  if tem_flag lm; then CPU64=true; else CPU64=false; fi
  # (a) por flags: definicao do psABI x86-64 (mesma do glibc).
  calc_flags() {
    if [ "$CPU64" != true ]; then NIVEL=0; V1=false; V2=false; V3=false; V4=false; METODO=flags; return; fi
    if todas_flags fpu cx8 cmov mmx fxsr sse sse2 syscall; then V1=true; else V1=false; fi
    if [ $V1 = true ] && todas_flags cx16 lahf_lm popcnt pni ssse3 sse4_1 sse4_2; then V2=true; else V2=false; fi
    # abm = LZCNT no /proc/cpuinfo
    if [ $V2 = true ] && todas_flags avx avx2 bmi1 bmi2 f16c fma abm movbe xsave; then V3=true; else V3=false; fi
    if [ $V3 = true ] && todas_flags avx512f avx512bw avx512cd avx512dq avx512vl; then V4=true; else V4=false; fi
    NIVEL=1
    [ $V1 = false ] && NIVEL=1   # 64 bits sem alguma flag basica: ainda conta como v1 (flag ausente no cpuinfo)
    [ $V2 = true ] && NIVEL=2
    [ $V3 = true ] && NIVEL=3
    [ $V4 = true ] && NIVEL=4
    METODO=flags
  }
  # (b) por ld.so --help (glibc 2.33+).
  calc_ldso() {
    local txt="" ld
    if [ -n "${BETA_LDSO_SAIDA:-}" ]; then
      txt=$(cat "$BETA_LDSO_SAIDA" 2>/dev/null)
    else
      for ld in /lib64/ld-linux-x86-64.so.2 /lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 \
                /usr/lib64/ld-linux-x86-64.so.2 /usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2; do
        if [ -x "$ld" ]; then txt=$("$ld" --help 2>&1); break; fi
      done
    fi
    case "$txt" in *"glibc-hwcaps"*) ;; *) return 1 ;; esac
    V1=true; V2=false; V3=false; V4=false
    case "$txt" in *"x86-64-v2 (supported"*) V2=true ;; esac
    case "$txt" in *"x86-64-v3 (supported"*) V3=true ;; esac
    case "$txt" in *"x86-64-v4 (supported"*) V4=true ;; esac
    NIVEL=1
    [ $V2 = true ] && NIVEL=2
    [ $V3 = true ] && NIVEL=3
    [ $V4 = true ] && NIVEL=4
    METODO=ld.so
    return 0
  }
  if [ "${BETA_SEM_LDSO:-0}" = 1 ] || [ "$CPU64" != true ] || ! calc_ldso; then
    calc_flags
    [ "$CPU64" = true ] && [ -z "${BETA_SEM_LDSO:-}" ] && aviso "ld.so_sem_hwcaps_nivel_por_flags"
  else
    # ld.so valeu; confere com as flags e avisa se divergirem (emulacao, VM, kernel antigo).
    SALVO="$NIVEL|$V1|$V2|$V3|$V4"
    calc_flags
    [ "$NIVEL" != "${SALVO%%|*}" ] && aviso "ld.so_e_flags_divergem_ldso_${SALVO%%|*}_flags_$NIVEL"
    IFS='|' read -r NIVEL V1 V2 V3 V4 <<< "$SALVO"
    METODO=ld.so
  fi
else
  aviso "arquitetura_nao_x86_nivel_nao_se_aplica"
fi

# ---------- RAM ----------
RAM_KB=$(awk '/^MemTotal:/ {print $2; exit}' /proc/meminfo 2>/dev/null)
RAM_MB=""
[ -n "$RAM_KB" ] && RAM_MB=$((RAM_KB / 1024))

# ---------- discos ----------
DISCOS_JSON=""
for d in /sys/block/*; do
  [ -d "$d" ] || continue
  n=$(basename "$d")
  case "$n" in loop*|ram*|zram*|sr*|fd*|md*|dm-*|nbd*|nullb*) continue ;; esac
  [ "$(ler "$d/removable")" = "1" ] && continue
  alvo=$(readlink -f "$d" 2>/dev/null)
  case "$alvo" in */usb*) continue ;; esac
  tam_set=$(ler "$d/size")
  [ -z "$tam_set" ] && continue
  tam_gb=$(( tam_set * 512 / 1000000000 ))
  rot=$(ler "$d/queue/rotational")
  case "$n" in
    nvme*) barr=nvme; tipo=SSD ;;
    mmcblk*) barr=mmc; tipo=SSD ;;   # eMMC e memoria flash
    vd*) barr=virtio; tipo=desconhecido ;;
    sd*) barr=sata
         case "$alvo" in *ata*) barr=sata ;; *) barr=scsi ;; esac
         tipo=desconhecido ;;
    *) barr=outro; tipo=desconhecido ;;
  esac
  if [ "$tipo" = desconhecido ]; then
    case "$rot" in 0) tipo=SSD ;; 1) tipo=HDD ;; esac
  fi
  [ -n "$DISCOS_JSON" ] && DISCOS_JSON="$DISCOS_JSON,"
  DISCOS_JSON="$DISCOS_JSON{\"tipo\":\"$tipo\",\"barramento\":\"$barr\",\"tamanho_gb\":$(jn "$tam_gb")}"
done

# ---------- GPU ----------
GPUS_JSON=""
nome_fabricante() {
  case "$1" in
    0x8086) echo Intel ;; 0x1002) echo AMD ;; 0x10de) echo NVIDIA ;;
    0x1af4|0x1b36) echo Virtio ;; 0x15ad) echo VMware ;; 0x1234) echo QEMU ;;
    *) echo "$1" ;;
  esac
}
for c in /sys/class/drm/card[0-9]*; do
  [ -e "$c/device/vendor" ] || continue
  case "$(basename "$c")" in *-*) continue ;; esac   # card0-HDMI-A-1 etc.
  vid=$(ler "$c/device/vendor"); did=$(ler "$c/device/device")
  fab=$(nome_fabricante "$vid")
  modelo=""
  if command -v lspci >/dev/null 2>&1; then
    pci=$(basename "$(readlink -f "$c/device")")
    modelo=$(lspci -s "$pci" -mm 2>/dev/null | awk -F'"' '{print $6}')
  fi
  [ -z "$modelo" ] && modelo="pci ${vid}:${did}"
  drv=""
  if [ -L "$c/device/driver" ]; then drv=$(basename "$(readlink -f "$c/device/driver")"); fi
  drv_ver=""
  [ -n "$drv" ] && drv_ver=$(ler "/sys/module/$drv/version")
  [ -z "$drv_ver" ] && [ "$drv" = nvidia ] && drv_ver=$(awk '/NVRM version/ {for(i=1;i<=NF;i++) if ($i ~ /^[0-9]+\.[0-9]+/) {print $i; exit}}' /proc/driver/nvidia/version 2>/dev/null)
  [ -n "$GPUS_JSON" ] && GPUS_JSON="$GPUS_JSON,"
  GPUS_JSON="$GPUS_JSON{\"fabricante\":$(js "$fab"),\"modelo\":$(js "$modelo"),\"driver\":$(js "$drv"),\"driver_versao\":$(js "$drv_ver")}"
done

# ---------- TPM ----------
TPM_PRES=null; TPM_VER=null; TPM_MET=null
if [ -d /sys/class/tpm/tpm0 ] || [ -e /dev/tpm0 ]; then
  TPM_PRES=true; TPM_MET='"/sys/class/tpm"'
  maj=$(ler /sys/class/tpm/tpm0/tpm_version_major)
  case "$maj" in 2) TPM_VER='"2.0"' ;; 1) TPM_VER='"1.2"' ;; esac
  [ "$TPM_VER" = null ] && [ -e /dev/tpmrm0 ] && TPM_VER='"2.0"'
else
  TPM_PRES=false; TPM_MET='"/sys/class/tpm"'
fi

# ---------- firmware e Secure Boot ----------
SB=null
if [ -d /sys/firmware/efi ]; then
  FIRMWARE='"UEFI"'
  sbvar=$(ls /sys/firmware/efi/efivars/SecureBoot-* 2>/dev/null | head -n1)
  if [ -n "$sbvar" ] && [ -r "$sbvar" ]; then
    b=$(od -An -t u1 -j4 -N1 "$sbvar" 2>/dev/null | tr -d ' ')
    case "$b" in 1) SB=true ;; 0) SB=false ;; esac
  elif command -v mokutil >/dev/null 2>&1; then
    case "$(mokutil --sb-state 2>/dev/null)" in *enabled*) SB=true ;; *disabled*) SB=false ;; esac
  fi
  [ "$SB" = null ] && aviso "secure_boot_nao_lido"
else
  FIRMWARE='"BIOS"'
fi

# ---------- sistema operacional ----------
SO_NOME=""; SO_VER=""
if [ -r /etc/os-release ]; then
  SO_NOME=$(. /etc/os-release 2>/dev/null; printf '%s' "${PRETTY_NAME:-${NAME:-}}")
  SO_VER=$(. /etc/os-release 2>/dev/null; printf '%s' "${VERSION_ID:-}")
fi
KERNEL=$(uname -r)

# ---------- impressoras ----------
IMPR_JSON=""
if command -v lpstat >/dev/null 2>&1; then
  while IFS= read -r linha; do
    # "device for NOME: uri"
    nome=$(printf '%s' "$linha" | sed -n 's/^device for \(.*\): .*/\1/p')
    uri=$(printf '%s' "$linha" | sed -n 's/^device for [^:]*: //p')
    [ -z "$nome" ] && continue
    drv=""
    if command -v lpoptions >/dev/null 2>&1; then
      drv=$(lpoptions -p "$nome" 2>/dev/null | sed -n "s/.*printer-make-and-model='\([^']*\)'.*/\1/p")
    fi
    virt=false
    case "$uri" in cups-pdf:*|file:*|*PDF*|*pdf*) virt=true ;; esac
    # a porta guarda so o esquema e o tipo (usb, ipp, socket); credenciais e IPs saem.
    porta=$(printf '%s' "$uri" | sed -e 's#^\([a-zA-Z0-9+.-]*\)://.*#\1#' -e 's#^\([a-zA-Z0-9+.-]*\):.*#\1#')
    [ -n "$IMPR_JSON" ] && IMPR_JSON="$IMPR_JSON,"
    IMPR_JSON="$IMPR_JSON{\"nome\":$(js "$nome"),\"driver\":$(js "$drv"),\"porta\":$(js "$porta"),\"virtual\":$virt}"
  done < <(lpstat -v 2>/dev/null)
fi

# ---------- rede ----------
REDE_JSON=""
PRIMEIRO_MAC=""
for i in /sys/class/net/*; do
  n=$(basename "$i")
  [ "$n" = lo ] && continue
  [ -e "$i/device" ] || continue          # ignora virtuais (docker, veth, bridge)
  mac=$(ler "$i/address" | tr 'A-Z' 'a-z')
  case "$mac" in ??:??:??:??:??:??) ;; *) continue ;; esac
  [ "$mac" = "00:00:00:00:00:00" ] && continue
  tipo=ethernet
  [ -d "$i/wireless" ] && tipo=wifi
  [ -z "$PRIMEIRO_MAC" ] && PRIMEIRO_MAC="$mac"
  m="$(js "$mac")"
  [ "$SEM_MAC" = 1 ] && m=null
  [ -n "$REDE_JSON" ] && REDE_JSON="$REDE_JSON,"
  REDE_JSON="$REDE_JSON{\"tipo\":\"$tipo\",\"mac\":$m}"
done

# ---------- id da maquina ----------
if [ -n "$SERIAL" ]; then ORIGEM=serial; BASE="$SERIAL"
elif [ -n "$UUID_SMBIOS" ]; then ORIGEM=uuid; BASE="$UUID_SMBIOS"
elif [ -n "$PRIMEIRO_MAC" ]; then ORIGEM=mac; BASE="$PRIMEIRO_MAC"
else ORIGEM=machine-id; BASE=$(ler /etc/machine-id); [ -z "$BASE" ] && BASE="sem-id-$$-$(date +%s)"
fi
ID=$(printf '%s' "$BASE" | tr 'A-Z' 'a-z' | sha256sum | cut -c1-16)

# ---------- montagem ----------
HOST_JSON=""
if [ "$COM_HOSTNAME" = 1 ]; then HOST_JSON="\"hostname\":$(js "$(hostname 2>/dev/null)"),"; fi
ADMIN=false; [ "$(id -u)" = 0 ] && ADMIN=true

AV_JSON=""
for a in "${AVISOS[@]:-}"; do
  [ -z "$a" ] && continue
  [ -n "$AV_JSON" ] && AV_JSON="$AV_JSON,"
  AV_JSON="$AV_JSON$(js "$a")"
done

JSON=$(cat <<EOF
{
"esquema":"beta.inventario/v1",
"id_maquina":"$ID",
"id_origem":"$ORIGEM",
"coletado_em":"$(date -u +%Y-%m-%dT%H:%M:%SZ)",
"coletor":{"nome":"coletar.sh","versao":"$VERSAO_COLETOR","plataforma":"linux","executou_como_admin":$ADMIN},
$HOST_JSON
"fabricante":$(js "$FABRICANTE"),
"modelo":$(js "$MODELO"),
"serial":$(js "$SERIAL"),
"cpu":{"modelo":$(js "$CPU_MODELO"),"fabricante":$(js "$CPU_VENDOR"),"nucleos_fisicos":$(jn "$CPU_FISICOS"),"nucleos_logicos":$(jn "$CPU_LOGICOS"),"arquitetura":$(js "$ARQ"),"cpu_64bits":$CPU64,"nivel_x86_64":$NIVEL,"nivel_metodo":"$METODO","flags_nivel":{"v1":$V1,"v2":$V2,"v3":$V3,"v4":$V4}},
"ram_mb":$(jn "$RAM_MB"),
"discos":[$DISCOS_JSON],
"gpus":[$GPUS_JSON],
"tpm":{"presente":$TPM_PRES,"versao":$TPM_VER,"metodo":$TPM_MET},
"firmware":$FIRMWARE,
"secure_boot":$SB,
"so":{"familia":"linux","nome":$(js "$SO_NOME"),"versao":$(js "$SO_VER"),"build":$(js "$KERNEL"),"arquitetura":$(js "$ARQ")},
"impressoras":[$IMPR_JSON],
"rede":[$REDE_JSON],
"avisos":[$AV_JSON]
}
EOF
)

if [ "$PARA_STDOUT" = 1 ]; then
  printf '%s\n' "$JSON"
  exit 0
fi
mkdir -p "$SAIDA" || { echo "nao consegui criar $SAIDA" >&2; exit 1; }
DEST="$SAIDA/$ID.json"
printf '%s\n' "$JSON" > "$DEST" || { echo "nao consegui gravar $DEST" >&2; exit 1; }
echo "$DEST"
