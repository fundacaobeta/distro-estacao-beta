#!/bin/sh
# Modulo opcional vscodium da Estacao Beta (ADR estacao/vscodium-modulo-opcional).
# Instala o VSCodium (MIT) a partir do .deb ou .rpm do release oficial, com sha256 fixado por arquitetura.
# Sem repositorio de terceiros: nada de apt source, yum.repos.d, chave GPG importada ou dnf config-manager.
# Roda como root, DENTRO do build da imagem (camada propria, Containerfile.vscodium) e nao em maquina em uso
# (estacao/nenhuma-instalacao-sem-ti). Passos: baixa, confere o sha256, instala, remove extensionsGallery do
# product.json (sem marketplace) e confere o chrome-sandbox setuid.
#
# Uso:  sh instalar-vscodium.sh            instala
#       sh instalar-vscodium.sh --mostrar  imprime formato, URL e sha256 da maquina atual (sem rede, sem instalar)
# Ambiente (so para teste de laboratorio): BETA_VSCODIUM_ARQ (arm64|amd64|aarch64|x86_64) e BETA_VSCODIUM_FORMATO (deb|rpm).
set -eu

CODIUM_VERSAO=${CODIUM_VERSAO:-1.143.17232}
# Fonte: https://github.com/VSCodium/vscodium/releases/tag/1.143.17232 (campo digest dos assets; LICENSE: MIT).
SHA_DEB_ARM64=7b0c60ea1592287d44669a63ac09092790f05bbd119e3bccc3f94d7722dcef79
SHA_DEB_AMD64=988330df203f4d2dbfb9ee0052a0356a27af7c0a2a7ff606424c531ae4a7b538
SHA_RPM_AARCH64=d8577b91499510db932ebece29953ecc55ab94e248923eabd8b20ca8dec16677
SHA_RPM_X86_64=2e7a6ca072782a22f19deae29d9c6ded3b63c723565264c7d2ea38c295d14323
# A versao so muda junto com os quatro hashes (PR com revisao); sobrescrever a versao sem os hashes falha na conferencia.
BASE_URL=https://github.com/VSCodium/vscodium/releases/download

erro() { echo "instalar-vscodium: $*" >&2; exit 1; }

formato=${BETA_VSCODIUM_FORMATO:-}
if [ -z "$formato" ]; then
  if command -v dpkg >/dev/null 2>&1; then formato=deb
  elif command -v rpm >/dev/null 2>&1; then formato=rpm
  else erro "nem dpkg nem rpm: base sem pacote suportado"; fi
fi

case "$formato" in
  deb)
    arq=${BETA_VSCODIUM_ARQ:-$(dpkg --print-architecture 2>/dev/null || uname -m)}
    case "$arq" in
      arm64|aarch64) arq=arm64; esperado=$SHA_DEB_ARM64 ;;
      amd64|x86_64)  arq=amd64; esperado=$SHA_DEB_AMD64 ;;
      *) erro "arquitetura sem pacote: $arq" ;;
    esac
    arquivo="codium_${CODIUM_VERSAO}_${arq}.deb" ;;
  rpm)
    arq=${BETA_VSCODIUM_ARQ:-$(uname -m)}
    case "$arq" in
      arm64|aarch64) arq=aarch64; esperado=$SHA_RPM_AARCH64 ;;
      amd64|x86_64)  arq=x86_64;  esperado=$SHA_RPM_X86_64 ;;
      *) erro "arquitetura sem pacote: $arq" ;;
    esac
    arquivo="codium-${CODIUM_VERSAO}-el8.${arq}.rpm" ;;
  *) erro "formato desconhecido: $formato" ;;
esac
url="$BASE_URL/${CODIUM_VERSAO}/${arquivo}"

if [ "${1:-}" = "--mostrar" ]; then
  echo "$formato $arq $url $esperado"
  exit 0
fi
[ "$(id -u)" = 0 ] || erro "precisa de root (roda no build da imagem)"

# curl e ca-certificates so para baixar; se nao existiam, saem no fim (a imagem Workstation nao os traz na Debian).
limpar_curl=0
if ! command -v curl >/dev/null 2>&1; then
  [ "$formato" = deb ] || erro "curl ausente na base rpm"
  apt-get update && apt-get install -y --no-install-recommends ca-certificates curl
  limpar_curl=1
fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL -o "$tmp/$arquivo" "$url"
echo "${esperado}  $tmp/$arquivo" | sha256sum -c -

if [ "$formato" = deb ]; then
  apt-get update
  apt-get install -y --no-install-recommends "$tmp/$arquivo"
  [ "$limpar_curl" = 1 ] && { apt-get purge -y curl; apt-get autoremove -y; }
  apt-get clean && rm -rf /var/lib/apt/lists/*
else
  dnf install -y --setopt=install_weak_deps=False "$tmp/$arquivo"
  dnf clean all
fi

# Sem marketplace: remove extensionsGallery (Open VSX) do product.json. Extensoes so pelo catalogo da TI (T9 da spec).
produto=/usr/share/codium/resources/app/product.json
[ -f "$produto" ] || erro "product.json ausente: $produto"
command -v python3 >/dev/null 2>&1 || erro "python3 ausente (necessario para editar o product.json)"
python3 -c "import json,sys;p=sys.argv[1];d=json.load(open(p));d.pop('extensionsGallery',None);json.dump(d,open(p,'w'),indent=2)" "$produto"
if grep -q extensionsGallery "$produto"; then erro "extensionsGallery continua no product.json"; fi

# Electron com user namespaces fechados precisa do helper setuid, como o Chromium (R5 da spec edicao-workstation).
cs=/usr/share/codium/chrome-sandbox
[ -f "$cs" ] || erro "chrome-sandbox ausente: $cs"
chmod 4755 "$cs"
[ -u "$cs" ] || erro "chrome-sandbox sem o bit setuid"

# Marca de modulo presente: o verificar-workstation passa a exigir os itens do VSCodium.
mkdir -p /etc/estacao-beta/modulos
echo "$CODIUM_VERSAO" > /etc/estacao-beta/modulos/vscodium
echo "instalar-vscodium: ok ($arquivo, sha256 conferido)"
