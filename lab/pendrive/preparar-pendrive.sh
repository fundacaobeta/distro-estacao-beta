#!/usr/bin/env bash
# Gravador seguro do pendrive universal da bancada x86 da Estacao Beta (macOS e Linux).
# Layout (manifesto beta.pendrive/v2, sem sistema live): GPT com BETA-BOOT (FAT32, ESP: shim e GRUB assinados do Debian, o
# menu e as candidatas em /beta/<id>/{vmlinuz,initrd.img,raiz.squashfs}) e BETA-RES (FAT32: resultados).
#
# Uso:
#   preparar-pendrive.sh --pasta PASTA --chave-publica beta.pub --dispositivo /dev/diskN [opcoes]
#   preparar-pendrive.sh --url https://.../ --chave-publica beta.pub --dispositivo /dev/sdX [opcoes]
#
# PADRAO: SIMULA. Mostra o que faria e nao grava nada. So grava com --executar.
#
# Opcoes:
#   --pasta DIR              pasta com manifesto.json, manifesto.json.minisig e os ativos (ou as partes .parte-NNN)
#   --url URL                base https:// de onde baixar os mesmos arquivos (guardados em --cache)
#   --cache DIR              onde guardar o que baixar (padrao: ${TMPDIR:-/tmp}/beta-pendrive-cache)
#   --chave-publica ARQ      chave publica minisign da Fundacao (obrigatoria)
#   --dispositivo ID         o pendrive, disco inteiro: /dev/diskN (macOS) ou /dev/sdX (Linux)
#   --alvo-arquivo ARQ       grava num arquivo de imagem (teste); o arquivo e criado e anexado como disco virtual
#   --tamanho-alvo-mib N     tamanho do arquivo de --alvo-arquivo (padrao 64)
#   --perfil auto|lite|todas candidatas a gravar: auto = as que couberem, Lite primeiro (padrao); lite = so Lite
#   --ids a,b,c              escolhe as candidatas pelo id (ex.: debian-lite,fedora-bootc-lite)
#   --escolar auto|nenhuma|a,b  entradas "edicao Escolar (aluno)" no menu, sobre candidatas Lite gravadas, com os
#                            mesmos arquivos (D33, sem imagem propria; nao muda o tamanho). auto (padrao) = toda Lite gravada
#   --entrada-padrao ID      (so com --alvo-arquivo, para teste de boot) entrada que o GRUB inicia sozinho, sem menu
#   --arg-extra "args"       (so com --alvo-arquivo) argumentos extras de kernel nessa entrada, ex.: beta.auto=inventario
#   --permitir-disco-grande  aceita dispositivo maior que 128 GiB
#   --sem-assinatura         NAO confere a assinatura (so com --simular ou --alvo-arquivo)
#   --simular / --executar   padrao: --simular
#   -h, --help
#
# Travas: so USB removivel; recusa o disco do sistema, qualquer disco interno, virtual ou montado em / ou /System;
# mostra marca, tamanho e particoes; exige digitar o identificador completo; confere assinatura e sha256 antes
# de gravar e o hash do que foi gravado depois; nunca grava em disco interno.
# Saidas: 0 ok; 2 uso; 3 dispositivo recusado; 4 confirmacao negada; 5 root no macOS sem confirmacao; 6 arquivo ruim; 7 falha na gravacao.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
LIB="$AQUI/lib"
SO=$(uname -s)

SIMULAR=1; PASTA=""; URL=""; CACHE=""; CHAVE=""; DEV=""; ALVO_ARQ=""; TAM_ALVO_MIB=64; PERFIL=auto; IDS=""; PADRAO=""; EXTRA=""; ESCOLAR=auto
GRANDE=0; SEM_ASSIN=0
MAX_BYTES=$((128 * 1024 * 1024 * 1024))

die() { code=$1; shift; echo "ERRO: $*" >&2; exit "$code"; }
msg() { printf '%s\n' "$*"; }
uso() { sed -n '2,34p' "$0" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case "$1" in
    --pasta) PASTA=${2:-}; shift 2 ;;
    --url) URL=${2:-}; shift 2 ;;
    --cache) CACHE=${2:-}; shift 2 ;;
    --chave-publica) CHAVE=${2:-}; shift 2 ;;
    --dispositivo) DEV=${2:-}; shift 2 ;;
    --alvo-arquivo) ALVO_ARQ=${2:-}; shift 2 ;;
    --tamanho-alvo-mib) TAM_ALVO_MIB=${2:-}; shift 2 ;;
    --perfil) PERFIL=${2:-}; shift 2 ;;
    --ids) IDS=${2:-}; shift 2 ;;
    --escolar) ESCOLAR=${2:-}; shift 2 ;;
    --entrada-padrao) PADRAO=${2:-}; shift 2 ;;
    --arg-extra) EXTRA=${2:-}; shift 2 ;;
    --permitir-disco-grande) GRANDE=1; shift ;;
    --sem-assinatura) SEM_ASSIN=1; shift ;;
    --simular) SIMULAR=1; shift ;;
    --executar) SIMULAR=0; shift ;;
    -h|--help) uso; exit 0 ;;
    *) uso >&2; die 2 "opcao desconhecida: $1" ;;
  esac
done

[ -n "$PASTA" ] || [ -n "$URL" ] || { uso >&2; die 2 "informe --pasta ou --url"; }
[ -n "$PASTA" ] && [ -n "$URL" ] && die 2 "use --pasta ou --url, nao os dois"
[ -n "$DEV" ] || [ -n "$ALVO_ARQ" ] || { uso >&2; die 2 "informe --dispositivo (ou --alvo-arquivo para teste)"; }
[ -n "$DEV" ] && [ -n "$ALVO_ARQ" ] && die 2 "use --dispositivo ou --alvo-arquivo, nao os dois"
case "$PERFIL" in auto|lite|todas) ;; *) die 2 "perfil invalido: $PERFIL" ;; esac
case "$ESCOLAR" in auto|nenhuma) ;; *[!a-z0-9,-]*|"") die 2 "--escolar invalido: $ESCOLAR (auto, nenhuma ou ids separados por virgula)" ;; esac
if [ "$SEM_ASSIN" = 1 ] && [ "$SIMULAR" = 0 ] && [ -z "$ALVO_ARQ" ]; then die 2 "--sem-assinatura nao vale com --executar em dispositivo real"; fi
[ "$SEM_ASSIN" = 1 ] || [ -n "$CHAVE" ] || die 2 "informe --chave-publica (a chave publica minisign da Fundacao)"
if [ -n "$PADRAO$EXTRA" ] && [ -z "$ALVO_ARQ" ]; then die 2 "--entrada-padrao e --arg-extra so valem com --alvo-arquivo (teste); o pendrive real sempre mostra o menu"; fi
case "$DEV" in fixture:*) [ "$SIMULAR" = 0 ] && die 2 "fixture so existe para teste e nunca e gravado (use --simular)" ;; esac

# --- ferramentas -------------------------------------------------------------------------------
falta=""
need() { command -v "$1" >/dev/null 2>&1 || falta="$falta $1"; }
need python3; need zstd; need tar; need dd; need head; need cat
if command -v sha256sum >/dev/null 2>&1; then SHA=sha256sum; else SHA="shasum -a 256"; need shasum; fi
[ "$SEM_ASSIN" = 1 ] || need minisign
[ -n "$URL" ] && need curl
case "$SO" in
  Darwin) need diskutil; need newfs_msdos; need plutil; [ -n "$ALVO_ARQ" ] && need hdiutil ;;
  Linux) need lsblk; need mkfs.vfat; need mount; need umount; [ -n "$ALVO_ARQ" ] && need losetup; need partprobe ;;
  *) die 2 "sistema nao suportado: $SO (so macOS e Linux)" ;;
esac
[ -z "$falta" ] || die 2 "faltam comandos:$falta"

sha_de() { $SHA "$1" | awk '{print $1}'; }
sha_stdin() { $SHA | awk '{print $1}'; }

# --- macOS como root: so com confirmacao --------------------------------------------------------
if [ "$SO" = Darwin ] && [ "$(id -u)" = 0 ]; then
  echo "AVISO: voce esta rodando como root no macOS. O script usa sudo so onde precisa; rodar tudo como root aumenta o risco." >&2
  printf 'Para continuar como root, digite exatamente ROOT-NO-MAC: ' >&2
  if [ "$SIMULAR" = 1 ]; then read -r r || r=""; else read -r r </dev/tty || r=""; fi
  [ "$r" = "ROOT-NO-MAC" ] || die 5 "confirmacao de root negada"
fi

# --- 1. manifesto, assinatura e arquivos ---------------------------------------------------------
if [ -n "$URL" ]; then
  case "$URL" in https://*) ;; *) die 2 "--url precisa comecar com https://" ;; esac
  CACHE=${CACHE:-${TMPDIR:-/tmp}/beta-pendrive-cache}
  mkdir -p "$CACHE" || die 6 "nao consegui criar $CACHE"
  PASTA=$CACHE
  baixar() { # nome
    [ "$SIMULAR" = 1 ] && [ -s "$PASTA/$1" ] && return 0
    msg "  baixando $1"
    curl -fL --proto '=https' --tlsv1.2 --retry 3 -C - -o "$PASTA/$1" "${URL%/}/$1" || die 6 "falha ao baixar $1"
  }
  baixar manifesto.json; baixar manifesto.json.minisig
fi
[ -f "$PASTA/manifesto.json" ] || die 6 "falta $PASTA/manifesto.json"
MAN="$PASTA/manifesto.json"

msg "== Manifesto"
if [ "$SEM_ASSIN" = 1 ]; then
  msg "  AVISO: assinatura NAO conferida (--sem-assinatura). So para teste."
else
  [ -f "$CHAVE" ] || die 6 "chave publica nao encontrada: $CHAVE"
  [ -f "$PASTA/manifesto.json.minisig" ] || die 6 "falta manifesto.json.minisig (manifesto sem assinatura e recusado)"
  minisign -V -q -p "$CHAVE" -m "$MAN" -x "$PASTA/manifesto.json.minisig" >/dev/null 2>&1 || die 6 "assinatura minisign INVALIDA para manifesto.json: nao use estes arquivos"
  msg "  assinatura minisign: valida"
fi
python3 "$LIB/manifesto.py" validar "$MAN" >/dev/null || { python3 "$LIB/manifesto.py" validar "$MAN"; die 6 "manifesto invalido"; }
campo() { python3 -c 'import json,sys; print(json.load(sys.stdin)[sys.argv[1]])' "$1"; }
VERSAO=$(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["versao"], m.get("etiqueta",""), sep="|")' "$MAN")
msg "  versao: ${VERSAO%%|*}   etiqueta: ${VERSAO#*|}"

# --- 2. dispositivo -----------------------------------------------------------------------------
if [ -n "$IDS" ]; then MIN_IDS="--ids $IDS"; else MIN_IDS=""; fi
# shellcheck disable=SC2086
MINIMO=$(python3 "$LIB/manifesto.py" minimo "$MAN" $MIN_IDS) || die 6 "ids invalidos: $IDS"

msg "== Dispositivo"
if [ -n "$ALVO_ARQ" ]; then
  [ ! -e "$ALVO_ARQ" ] || [ -f "$ALVO_ARQ" ] || die 3 "--alvo-arquivo precisa ser arquivo comum, nao dispositivo"
  CAP=$((TAM_ALVO_MIB * 1024 * 1024))
  msg "  alvo de teste: arquivo $ALVO_ARQ ($TAM_ALVO_MIB MiB), anexado como disco virtual. Nenhuma trava de USB se aplica."
else
  aval=$(python3 "$LIB/dispositivo.py" avaliar "$DEV" --minimo "$MINIMO" --maximo "$([ "$GRANDE" = 1 ] && echo 0 || echo "$MAX_BYTES")")
  rc=$?
  python3 "$LIB/dispositivo.py" resumo "$DEV"
  if [ "$rc" -ne 0 ]; then
    echo >&2
    echo "$aval" | python3 -c 'import json,sys; [print("  RECUSADO: "+r) for r in json.load(sys.stdin)["recusas"]]' >&2
    die 3 "este dispositivo nao pode ser usado. Nada foi gravado."
  fi
  CAP=$(python3 "$LIB/dispositivo.py" info "$DEV" | campo tamanho_bytes)
  msg "  travas: usb=sim removivel=sim fora do sistema=sim tamanho ok"
fi

# --- 3. candidatas e layout ----------------------------------------------------------------------
if [ -z "$IDS" ]; then
  IDS=$(python3 "$LIB/manifesto.py" selecionar "$MAN" --capacidade-bytes "$CAP" --perfil "$PERFIL")
  [ "$PERFIL" = todas ] && IDS=$(python3 "$LIB/manifesto.py" lista "$MAN" | cut -f1 | paste -sd, -)
fi
[ -n "$IDS" ] || die 3 "nenhuma candidata cabe neste dispositivo"
LAYOUT=$(python3 "$LIB/manifesto.py" layout "$MAN" --capacidade-bytes "$CAP" --ids "$IDS") || die 3 "as candidatas escolhidas ($IDS) nao cabem em $CAP bytes com a reserva de resultados"
P1=$(echo "$LAYOUT" | campo boot); P2=$(echo "$LAYOUT" | campo resultados)
# Escolar: so entrada de menu sobre uma Lite gravada (mesmos arquivos, o layout acima nao muda).
case "$ESCOLAR" in
  nenhuma) ESC_IDS="" ;;
  auto) ESC_IDS=$(python3 "$LIB/manifesto.py" lista "$MAN" | awk -F'\t' -v ids=",$IDS," '$3=="lite" && index(ids, ","$1",") {print $1}' | paste -sd, -) ;;
  *) ESC_IDS=$ESCOLAR ;;
esac

msg "== Plano"
msg "  1. BETA-BOOT  $((P1 / 1048576)) MiB  FAT32 (ESP): shim e GRUB assinados do Debian, menu unico e as candidatas: $IDS"
msg "  2. BETA-RES   $((P2 / 1048576)) MiB  FAT32 (legivel em Windows, macOS e Linux): resultados dos testes"
msg "  Sem sistema live: cada entrada do menu da boot direto numa candidata; a raiz sobe para a RAM e os discos internos ficam intocados."
[ -n "$ESC_IDS" ] && msg "  Menu: entrada a mais 'edicao Escolar (aluno)' sobre $ESC_IDS (mesmos arquivos, beta.edicao=escolar beta.perfil=escola)"

# --- 4. confere os arquivos (antes de qualquer gravacao) ---------------------------------------------
msg "== Conferindo arquivos (sha256)"
PARTES_SHA=$(python3 "$LIB/manifesto.py" partes "$MAN")
conferir_um() { # linha de "manifesto.py arquivos": papel nome tamanho sha partes
  papel=$(echo "$1" | cut -f1); arq=$(echo "$1" | cut -f2); esp=$(echo "$1" | cut -f4); partes=$(echo "$1" | cut -f5)
  if [ "$partes" = "-" ]; then
    [ -f "$PASTA/$arq" ] || { [ -n "$URL" ] && baixar "$arq"; }
    [ -f "$PASTA/$arq" ] || die 6 "arquivo ausente: $PASTA/$arq"
    [ "$(sha_de "$PASTA/$arq")" = "$esp" ] || die 6 "sha256 DIFERENTE em $arq: arquivo adulterado ou corrompido. Nada foi gravado."
  else
    for p in $(echo "$partes" | tr ',' ' '); do
      [ -f "$PASTA/$p" ] || { [ -n "$URL" ] && baixar "$p"; }
      [ -f "$PASTA/$p" ] || die 6 "parte ausente: $PASTA/$p"
      pe=$(echo "$PARTES_SHA" | awk -F'\t' -v p="$p" '$1==p{print $2}')
      [ "$(sha_de "$PASTA/$p")" = "$pe" ] || die 6 "sha256 DIFERENTE em $p. Nada foi gravado."
    done
  fi
  msg "  ok  $arq"
}
conferir_ativo() { # id (ou esp)
  python3 "$LIB/manifesto.py" arquivos "$MAN" "$1" > "${TMPDIR:-/tmp}/beta-pendrive-arq.$$" || die 6 "ativo ausente do manifesto: $1"
  while IFS= read -r linha; do conferir_um "$linha"; done < "${TMPDIR:-/tmp}/beta-pendrive-arq.$$"
  rm -f "${TMPDIR:-/tmp}/beta-pendrive-arq.$$"
}
conferir_ativo esp
for i in $(echo "$IDS" | tr ',' ' '); do conferir_ativo "$i"; done

# O menu e gerado aqui a partir do manifesto (uma entrada por candidata gravada).
GRUBCFG=$(mktemp "${TMPDIR:-/tmp}/beta-pendrive-grub.XXXXXX"); trap 'rm -f "$GRUBCFG"' EXIT
GRUB_ARGS=""; [ -n "$PADRAO" ] && GRUB_ARGS="--padrao $PADRAO"
python3 "$LIB/manifesto.py" grub "$MAN" --ids "$IDS" ${ESC_IDS:+--escolar "$ESC_IDS"} $GRUB_ARGS ${EXTRA:+--extra "$EXTRA"} > "$GRUBCFG" || die 6 "nao consegui gerar o menu do GRUB"
msg "  menu do GRUB gerado: $(sed -n "s/^menuentry .* --id \([a-z0-9-]*\) {$/\1/p" "$GRUBCFG" | paste -sd, -)"

# --- 5. confirmacao -------------------------------------------------------------------------------
if [ -n "$DEV" ]; then
  echo
  echo "TUDO NO DISPOSITIVO ABAIXO SERA APAGADO:"
  python3 "$LIB/dispositivo.py" resumo "$DEV"
  printf 'Para continuar, digite o identificador completo do dispositivo (%s): ' "$DEV" >&2
  if [ "$SIMULAR" = 1 ]; then read -r resp || resp=""; else read -r resp </dev/tty || resp=""; fi
  [ "$resp" = "$DEV" ] || die 4 "identificador digitado nao confere. Cancelado, nada foi gravado."
fi

run() {
  if [ "$SIMULAR" = 1 ]; then printf '  [simulado]'; printf ' %q' "$@"; printf '\n'; return 0; fi
  "$@"
}
falhar() { echo "ERRO: $*" >&2; exit 7; }

if [ "$SIMULAR" = 1 ]; then
  msg "== SIMULACAO (padrao): nada sera gravado. Comandos que --executar rodaria:"
fi

# --- 6. alvo de teste: cria e anexa o arquivo ------------------------------------------------------------
ANEXADO=0
if [ -n "$ALVO_ARQ" ]; then
  if [ "$SIMULAR" = 1 ]; then
    msg "  [simulado] criar $ALVO_ARQ ($TAM_ALVO_MIB MiB) e anexar como disco virtual"
    DEV="/dev/ALVO-DE-TESTE"
  else
    python3 -c 'import sys; f=open(sys.argv[1],"wb"); f.truncate(int(sys.argv[2])); f.close()' "$ALVO_ARQ" "$CAP" || falhar "nao consegui criar $ALVO_ARQ"
    if [ "$SO" = Darwin ]; then
      DEV=$(hdiutil attach -nomount -imagekey diskimage-class=CRawDiskImage "$ALVO_ARQ" 2>/dev/null | awk 'NR==1{print $1}')
    else
      DEV=$(losetup --find --show "$ALVO_ARQ")
    fi
    [ -n "$DEV" ] || falhar "nao consegui anexar $ALVO_ARQ"
    ANEXADO=1
    msg "  anexado como $DEV"
  fi
fi

if [ "$SO" = Darwin ]; then RAW=${DEV/\/dev\/disk//dev/rdisk}; else RAW=$DEV; fi
part() { # n -> caminho do bloco da particao n
  if [ "$SO" = Darwin ]; then printf '%ss%s' "$DEV" "$1"
  else case "$DEV" in *[0-9]) printf '%sp%s' "$DEV" "$1" ;; *) printf '%s%s' "$DEV" "$1" ;; esac; fi
}
rawpart() { if [ "$SO" = Darwin ]; then printf '%ss%s' "$RAW" "$1"; else part "$1"; fi; }

PRIV=""
if [ "$SIMULAR" = 0 ] && [ ! -w "$RAW" ]; then PRIV="sudo"; fi
[ "$SIMULAR" = 1 ] && PRIV="sudo"

desanexar() {
  [ "$ANEXADO" = 1 ] || return 0
  if [ "$SO" = Darwin ]; then hdiutil detach "$DEV" >/dev/null 2>&1; else losetup -d "$DEV" 2>/dev/null; fi
  ANEXADO=0
}
trap 'desanexar; rm -f "$GRUBCFG"' EXIT

MONTADOS=""
montar() { # n -> imprime o ponto de montagem
  if [ "$SO" = Darwin ]; then
    diskutil mount "$(part "$1")" >/dev/null 2>&1 || return 1
    diskutil info -plist "$(part "$1")" | plutil -extract MountPoint raw - 2>/dev/null
  else
    d=$(mktemp -d "${TMPDIR:-/tmp}/beta-pendrive-mnt.XXXXXX") || return 1
    $PRIV mount -t vfat -o "uid=$(id -u),gid=$(id -g),umask=022,flush" "$(part "$1")" "$d" || return 1
    MONTADOS="$MONTADOS $d"
    echo "$d"
  fi
}
desmontar() { # n ponto
  sync
  if [ "$SO" = Darwin ]; then diskutil unmount "$(part "$1")" >/dev/null 2>&1
  else $PRIV umount "$2" && rmdir "$2" 2>/dev/null; fi
}

esperar_particoes() {
  i=0
  while [ $i -lt 20 ]; do
    if [ -b "$(part 2)" ]; then return 0; fi
    if [ "$SO" = Linux ]; then
      $PRIV partprobe "$DEV" >/dev/null 2>&1; command -v udevadm >/dev/null 2>&1 && udevadm settle 2>/dev/null
      # Dentro de contêiner o udev nao cria os nos das particoes do loop: cria a partir do sysfs.
      b=$(basename "$DEV")
      for n in 1 2; do
        pn=$(basename "$(part $n)")
        if [ ! -b "$(part $n)" ] && [ -r "/sys/block/$b/$pn/dev" ]; then
          mm=$(cat "/sys/block/$b/$pn/dev"); $PRIV mknod "$(part $n)" b "${mm%%:*}" "${mm##*:}" 2>/dev/null
        fi
      done
    fi
    sleep 1; i=$((i + 1))
  done
  [ -b "$(part 2)" ]
}

emitir() { # id papel (ou "esp esp"): escreve o conteudo do ativo em stdout (junta as partes)
  linha=$(python3 "$LIB/manifesto.py" arquivos "$MAN" "$1" | awk -F'\t' -v p="$2" '$1==p'); arq=$(echo "$linha" | cut -f2); partes=$(echo "$linha" | cut -f5)
  if [ "$partes" = "-" ]; then cat "$PASTA/$arq"
  else for p in $(echo "$partes" | tr ',' ' '); do cat "$PASTA/$p"; done; fi
}
# nome do arquivo no pendrive (kernel, initrd, raiz) segundo o manifesto
nome_boot() { python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print([c for c in m["candidatas"] if c["id"]==sys.argv[2]][0]["boot"][sys.argv[3]])' "$MAN" "$1" "$2"; }
sha_esperado() { python3 "$LIB/manifesto.py" arquivos "$MAN" "$1" | awk -F'\t' -v p="$2" '$1==p{print $4}'; }

# --- 7. gravacao ------------------------------------------------------------------------------------
msg "== Gravando em $DEV"
if [ "$SO" = Darwin ]; then run diskutil unmountDisk "$DEV"
else for p in $(lsblk -nlo PATH "$DEV" 2>/dev/null | tail -n +2); do run $PRIV umount "$p" 2>/dev/null; done; fi

S1=2048; S2=$((S1 + P1 / 512)); N2=$(( (CAP / 512) - S2 - 34 ))
run $PRIV python3 "$LIB/gpt.py" escrever "$RAW" --tamanho-bytes "$CAP" \
  --particao "BETA-BOOT:esp:$S1:$((P1 / 512))" --particao "BETA-RES:dados:$S2:$N2" || falhar "tabela de particoes"
if [ "$SIMULAR" = 0 ]; then esperar_particoes || falhar "o sistema nao reconheceu as particoes novas"; fi

# FAT32 pede no minimo ~33 MiB com clusters de 512 bytes; em volumes pequenos (so em teste) usa cluster de 1 setor.
if [ "$SO" = Darwin ]; then
  C1=""; [ "$P1" -lt $((260 * 1048576)) ] && C1="-c 1"; C2=""; [ "$P2" -lt $((260 * 1048576)) ] && C2="-c 1"
  # shellcheck disable=SC2086
  run $PRIV newfs_msdos -F 32 $C1 -v BETA-BOOT "$(rawpart 1)" >/dev/null; run $PRIV newfs_msdos -F 32 $C2 -v BETA-RES "$(rawpart 2)" >/dev/null
else
  C1=""; [ "$P1" -lt $((260 * 1048576)) ] && C1="-s 1"; C2=""; [ "$P2" -lt $((260 * 1048576)) ] && C2="-s 1"
  # shellcheck disable=SC2086
  run $PRIV mkfs.vfat -F 32 $C1 -n BETA-BOOT "$(part 1)" >/dev/null; run $PRIV mkfs.vfat -F 32 $C2 -n BETA-RES "$(part 2)" >/dev/null
fi

ETIQ="Estacao Beta, pendrive universal da bancada x86
Versao: ${VERSAO%%|*}
Etiqueta: ${VERSAO#*|}
Candidatas: $IDS
Gravado em (UTC): $(date -u +%Y-%m-%dT%H:%M:%SZ)
Perfil: $PERFIL"

if [ "$SIMULAR" = 1 ]; then
  msg "  [simulado] montar BETA-BOOT; extrair o ESP (shim e GRUB assinados); escrever EFI/debian/grub.cfg e EFI/BOOT/grub.cfg (menu com: $IDS)"
  msg "  [simulado] copiar para beta/<id>/ o kernel, o initramfs e a raiz de cada candidata; copiar manifesto.json, manifesto.json.minisig e a chave publica para beta/"
  msg "  [simulado] montar BETA-RES; criar bancada/, ETIQUETA.txt e LEIA-ME.txt"
  msg "  [simulado] desmontar, remontar e conferir o sha256 de cada arquivo copiado e o menu"
  msg ""
  msg "SIMULACAO CONCLUIDA. Nada foi gravado. Para gravar de verdade: repita o comando com --executar."
  exit 0
fi

MP1=$(montar 1) || falhar "nao consegui montar BETA-BOOT"
msg "  extraindo o ESP (shim e GRUB assinados do Debian)"
emitir esp esp | zstd -dc | tar -xf - -C "$MP1" -o || falhar "extracao do ESP"
mkdir -p "$MP1/EFI/debian" "$MP1/EFI/BOOT" "$MP1/beta" || falhar "mkdir"
cp "$GRUBCFG" "$MP1/EFI/debian/grub.cfg" && cp "$GRUBCFG" "$MP1/EFI/BOOT/grub.cfg" || falhar "grub.cfg"
for i in $(echo "$IDS" | tr ',' ' '); do
  mkdir -p "$MP1/beta/$i" || falhar "mkdir beta/$i"
  for papel in kernel initrd raiz; do
    nome=$(nome_boot "$i" "$papel")
    msg "  copiando $i/$nome"
    emitir "$i" "$papel" > "$MP1/beta/$i/$nome" || falhar "copia de $i/$nome"
  done
done
cp "$MAN" "$MP1/beta/manifesto.json"; [ -f "$PASTA/manifesto.json.minisig" ] && cp "$PASTA/manifesto.json.minisig" "$MP1/beta/"
[ -n "$CHAVE" ] && cp "$CHAVE" "$MP1/beta/chave-publica.pub"
printf '%s\n' "$ETIQ" > "$MP1/beta/ETIQUETA.txt"
desmontar 1 "$MP1" || falhar "desmontagem de BETA-BOOT"

MP2=$(montar 2) || falhar "nao consegui montar BETA-RES"
mkdir -p "$MP2/bancada"
printf '%s\n' "$ETIQ" > "$MP2/ETIQUETA.txt"
cat > "$MP2/LEIA-ME.txt" <<'TXT'
Esta particao guarda os resultados dos testes da bancada Estacao Beta (pasta bancada/).
Depois dos testes, devolva a pasta bancada/ inteira. Ela nao contem nome, usuario nem MAC.
Nao ha segredos aqui. Veja o GUIA-DANILO.md.
A particao BETA-BOOT tem o menu de boot e as candidatas: nao mexa nela.
TXT
desmontar 2 "$MP2" || falhar "desmontagem de BETA-RES"

# --- 8. verificacao depois de gravar ---------------------------------------------------------------------------
msg "== Verificando o que foi gravado (remontagem e releitura)"
MP1=$(montar 1) || falhar "nao consegui remontar BETA-BOOT"
for f in EFI/debian/grub.cfg EFI/BOOT/grub.cfg; do
  cmp -s "$GRUBCFG" "$MP1/$f" || falhar "$f gravado difere do menu gerado"
done
msg "  menu do GRUB: confere"
for f in EFI/BOOT/BOOTX64.EFI EFI/BOOT/grubx64.efi; do
  [ -s "$MP1/$f" ] || falhar "o ESP gravado nao tem $f"
done
msg "  ESP: shim e GRUB presentes"
for i in $(echo "$IDS" | tr ',' ' '); do
  for papel in kernel initrd raiz; do
    nome=$(nome_boot "$i" "$papel")
    want=$(sha_esperado "$i" "$papel")
    if [ "$(python3 "$LIB/manifesto.py" arquivos "$MAN" "$i" | awk -F'\t' -v p="$papel" '$1==p{print $5}')" != "-" ]; then
      w2=$(emitir "$i" "$papel" | sha_stdin); [ "$w2" = "$want" ] || falhar "juncao das partes de $i/$papel nao bate com o manifesto"
    fi
    [ "$(sha_de "$MP1/beta/$i/$nome")" = "$want" ] || falhar "gravado de $i/$nome NAO bate com o sha256"
    msg "  $i/$nome: sha256 confere"
  done
done
desmontar 1 "$MP1"
desanexar
msg ""
msg "PRONTO. Pendrive gravado e verificado."
msg "Etiqueta para colar no pendrive: ${VERSAO%%|*} | ${VERSAO#*|} | $IDS"
exit 0
