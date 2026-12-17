#!/bin/bash
# Gera a IMAGEM DE DISCO do pendrive de 8 GB (so Debian Lite e Debian Comum) para quem usa Windows: grava-se o arquivo
# com o Rufus (modo DD) ou o balenaEtcher, sem o gravador Linux/macOS.
# A imagem sai do proprio gravador (preparar-pendrive.sh --alvo-arquivo), em MODO LABORATORIO: sem assinatura do manifesto.
# NUNCA e produto: o nome do arquivo diz isso, e o gravador oficial continua recusando manifesto sem assinatura.
#
# Uso:
#   imagem-8gb.sh --versao TAG [--saida DIR] [--pasta DIR]    baixa os ativos do release (rascunho ou publicado) com o gh
#   imagem-8gb.sh --pasta DIR  [--saida DIR]                  usa uma pasta que ja tem os ativos (ex.: lote do construir-local.sh)
#   imagem-8gb.sh --simular ...                               so mostra o plano do gravador (nada e criado no disco virtual)
# Opcoes:
#   --versao TAG        release de onde baixar manifesto.json, beta-esp.tar.zst, debian-lite.* e debian-comum.* (precisa do gh e de GH_REPO
#                       ou de --repo)
#   --repo DONO/REPO    repositorio do release (padrao: o da variavel GH_REPO)
#   --pasta DIR         pasta dos ativos (padrao com --versao: SAIDA/ativos)
#   --saida DIR         onde ficam a imagem e os arquivos finais (padrao: ./saida-imagem-8gb)
#   --tamanho-mib N     tamanho do disco da imagem (padrao 7168 = 7,0 GiB: cabe nos pendrives de "8 GB", que rendem 7,2 a 7,5 GiB)
#   --simular           nao grava
#   -h, --help
# Saidas (em --saida):
#   beta-pendrive-8gb-debian-LAB-sem-assinatura.img        imagem bruta (usada no teste de boot; pode ser apagada depois)
#   beta-pendrive-8gb-debian-LAB-sem-assinatura.img.xz     o que o testador baixa (Rufus e balenaEtcher leem .xz)
#   beta-pendrive-8gb-debian-LAB-sem-assinatura.img.xz.sha256   "<sha256>  <nome>"
# Contem: BETA-BOOT (ESP + menu + debian-lite + debian-comum; entrada padrao: debian-lite) e BETA-RES (o espaco que sobra).
# Nada e apagado por este script. No Linux precisa de root (losetup); no macOS usa sudo onde precisa (hdiutil, newfs_msdos).
# Precisa de: bash, python3, zstd, xz, tar, dd e o que o gravador pede (ver preparar-pendrive.sh); gh so com --versao.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
NOME=beta-pendrive-8gb-debian-LAB-sem-assinatura
IDS=debian-lite,debian-comum
PADRAO=debian-lite
VERSAO=""; REPO=${GH_REPO:-}; PASTA=""; SAIDA=./saida-imagem-8gb; MIB=7168; SIM=0

die() { echo "ERRO: $*" >&2; exit "${2:-1}"; }
uso() { sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//'; }
while [ $# -gt 0 ]; do
  case "$1" in
    --versao) VERSAO=${2:-}; shift 2 ;;
    --repo) REPO=${2:-}; shift 2 ;;
    --pasta) PASTA=${2:-}; shift 2 ;;
    --saida) SAIDA=${2:-}; shift 2 ;;
    --tamanho-mib) MIB=${2:-}; shift 2 ;;
    --simular) SIM=1; shift ;;
    -h|--help) uso; exit 0 ;;
    *) uso >&2; die "opcao desconhecida: $1" 2 ;;
  esac
done
[ -n "$VERSAO" ] || [ -n "$PASTA" ] || { uso >&2; die "informe --versao ou --pasta" 2; }
case "$MIB" in ''|*[!0-9]*) die "--tamanho-mib precisa ser inteiro" 2 ;; esac
[ "$MIB" -ge 1 ] || die "--tamanho-mib precisa ser maior que zero" 2   # se nao couber, o gravador recusa com a conta do layout
[ "$MIB" -le 7424 ] || die "--tamanho-mib maior que 7424 (7,25 GiB) nao cabe em todo pendrive de 8 GB" 2

for c in python3 zstd xz tar dd; do command -v "$c" >/dev/null 2>&1 || die "falta o comando: $c" 2; done
if command -v sha256sum >/dev/null 2>&1; then SHA="sha256sum"; else SHA="shasum -a 256"; fi

mkdir -p "$SAIDA" || die "nao consegui criar $SAIDA"
SAIDA=$(cd "$SAIDA" && pwd)
IMG="$SAIDA/$NOME.img"; XZ="$IMG.xz"

# --- 1. ativos -----------------------------------------------------------------------------------------------
if [ -n "$VERSAO" ]; then
  command -v gh >/dev/null 2>&1 || die "falta o gh (necessario com --versao)" 2
  [ -n "$REPO" ] || die "informe --repo DONO/REPO ou defina GH_REPO" 2
  PASTA=${PASTA:-$SAIDA/ativos}
  mkdir -p "$PASTA"
  echo "== Baixando de $REPO, release $VERSAO, para $PASTA"
  gh release download "$VERSAO" -R "$REPO" --dir "$PASTA" --clobber \
    -p manifesto.json -p beta-esp.tar.zst -p 'debian-lite.*' -p 'debian-comum.*' || die "falha ao baixar o release $VERSAO"
fi
PASTA=$(cd "$PASTA" && pwd)
for f in manifesto.json beta-esp.tar.zst; do [ -s "$PASTA/$f" ] || die "falta $PASTA/$f"; done
for i in debian-lite debian-comum; do
  ls "$PASTA/$i".vmlinuz "$PASTA/$i".initrd.img >/dev/null 2>&1 || die "faltam os arquivos de $i em $PASTA"
  { [ -s "$PASTA/$i.raiz.squashfs" ] || ls "$PASTA/$i".raiz.squashfs.parte-* >/dev/null 2>&1; } || die "falta a raiz de $i em $PASTA"
done
[ ! -e "$IMG" ] || die "ja existe $IMG: remova (ou escolha outra --saida) para nao misturar imagens. Este script nao apaga nada." 2

# --- 2. gravar a imagem (modo laboratorio, so em arquivo) ---------------------------------------------------------
echo "== Gravando a imagem $IMG ($MIB MiB, modo laboratorio, SEM assinatura)"
if [ "$SIM" = 1 ]; then modo=--simular; else modo=--executar; fi
bash "$AQUI/preparar-pendrive.sh" --pasta "$PASTA" --sem-assinatura --alvo-arquivo "$IMG" --tamanho-alvo-mib "$MIB" \
  --ids "$IDS" --entrada-padrao "$PADRAO" "$modo" || die "o gravador falhou (veja acima). Nada foi publicado." 7
if [ "$SIM" = 1 ]; then echo "Simulacao concluida: nenhuma imagem criada."; exit 0; fi
[ -f "$IMG" ] && [ "$(wc -c < "$IMG" | tr -d ' ')" = "$((MIB * 1048576))" ] || die "a imagem nao tem o tamanho esperado ($MIB MiB)"

# --- 3. comprimir e publicar o hash -------------------------------------------------------------------------------
echo "== Comprimindo (xz; o Rufus e o balenaEtcher leem .xz)"
# -T1: um unico bloco, o formato mais simples para os descompressores embutidos do Rufus. Sai de um pipe para nao
# depender de -k nem apagar o .img.
xz -6 -T1 -c < "$IMG" > "$XZ" || die "falha ao comprimir"
xz -t "$XZ" || die "o .xz gerado nao passou no xz -t"
( cd "$SAIDA" && $SHA "$NOME.img.xz" > "$NOME.img.xz.sha256" )
chmod a+r "$IMG" "$XZ" "$XZ.sha256"   # o build roda como root; o gh roda como outro usuario
if [ -n "${SUDO_UID:-}" ] && [ "$(id -u)" = 0 ]; then chown "$SUDO_UID:${SUDO_GID:-$SUDO_UID}" "$IMG" "$XZ" "$XZ.sha256" 2>/dev/null || true; fi
RAW_SHA=$($SHA "$IMG" | awk '{print $1}')

echo
echo "PRONTO (laboratorio, sem assinatura; nao e produto)."
echo "  imagem comprimida: $XZ ($(wc -c < "$XZ" | tr -d ' ') bytes)"
echo "  sha256 do .xz:     $(awk '{print $1}' "$XZ.sha256")"
echo "  sha256 da imagem descomprimida ($MIB MiB): $RAW_SHA"
echo "  a imagem bruta $IMG fica na pasta (usada no teste de boot). Proponha a remocao dela e da pasta de ativos ao dono; nada foi apagado."
