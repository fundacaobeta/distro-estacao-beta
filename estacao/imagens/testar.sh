#!/bin/sh
# Teste curto da area imagens. Sem Docker e sem rede por padrao.
# BETA_COM_DOCKER=1 roda tambem a verificacao da camada comum nas imagens ja construidas
# (PREFIXO, ROTULO e BASES configuraveis). Roda de qualquer diretorio.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
cd "$AQUI"
falhas=0
erro() { echo "FALHA: $*" >&2; falhas=$((falhas + 1)); }

# 1. Sintaxe dos scripts (sh -n; os .sh com bash usam bash -n quando existe)
for f in testar.sh comum/rootfs/usr/libexec/beta/verificar-camada-comum comum/rootfs/usr/libexec/beta/noexec-home \
         workstation/rootfs/usr/libexec/beta/verificar-workstation; do
  sh -n "$f" || erro "sintaxe: $f"
done
if command -v bash >/dev/null 2>&1; then
  for f in construir.sh medir.sh; do bash -n "$f" || erro "sintaxe: $f"; done
fi

# 2. Containerfiles nao vazios, com FROM
for b in debian fedora-bootc alma-atomic; do
  [ -s "$b/Containerfile" ] || { erro "Containerfile vazio ou ausente: $b"; continue; }
  grep -q '^FROM ' "$b/Containerfile" || erro "sem FROM: $b"
done

# 2b. Edicao Workstation: parte da Comum (mesmo digest de base), roda os dois verificadores, sem driver NVIDIA proprietario,
#     com chrome-sandbox setuid do Chromium e SEM VSCodium (modulo opcional, ver 2c).
for b in debian fedora-bootc alma-atomic; do
  w="$b/Containerfile.workstation"; c="$b/Containerfile.comum"
  [ -s "$w" ] || { erro "Containerfile.workstation ausente: $b"; continue; }
  [ "$(grep '^ARG BASE=' "$w")" = "$(grep '^ARG BASE=' "$c")" ] || erro "workstation/$b: ARG BASE (digest) difere da Comum"
  grep -q '^FROM \${BASE}$' "$w" || erro "workstation/$b: FROM nao usa \${BASE}"
  grep -q 'verificar-camada-comum' "$w" || erro "workstation/$b: nao roda verificar-camada-comum"
  grep -q 'verificar-workstation' "$w" || erro "workstation/$b: nao roda verificar-workstation"
  grep -q 'COPY comum/rootfs/' "$w" || erro "workstation/$b: sem a camada comum"
  grep -q 'COPY workstation/rootfs/' "$w" || erro "workstation/$b: sem a camada Workstation"
  # lista de instalacao, sem comentarios: nada de NVIDIA proprietario nem Flatpak
  if grep -v '^ *#' "$w" | grep -Eqi 'nvidia|akmod|kmod-nvidia|cuda'; then erro "workstation/$b: driver NVIDIA proprietario nas instrucoes (ADR estacao/workstation-driver-nvidia)"; fi
  if grep -v '^ *#' "$w" | grep -Eq '(install|add)[^|]* flatpak|apt-get install[^|]*flatpak'; then erro "workstation/$b: instala Flatpak"; fi
  # o VSCodium e modulo opcional: nao pode estar na camada Workstation (ADR estacao/vscodium-modulo-opcional)
  if grep -v '^ *#' "$w" | grep -Eqi 'codium'; then erro "workstation/$b: VSCodium na camada Workstation (deve ser o modulo opcional)"; fi
done
for b in fedora-bootc alma-atomic; do
  grep -q 'chmod 4755 /usr/lib64/chromium-browser/chrome-sandbox' "$b/Containerfile.workstation" || erro "workstation/$b: sem chrome-sandbox setuid do Chromium"
  grep -q 'bootc container lint' "$b/Containerfile.workstation" || erro "workstation/$b: sem bootc container lint"
done
grep -q 'chromium-sandbox' debian/Containerfile.workstation || erro "workstation/debian: sem chromium-sandbox (chrome-sandbox setuid)"

# 2c. Modulo opcional vscodium (workstation/modulos/vscodium): .deb/.rpm do release oficial com sha256 fixado por arquitetura,
#     sem repositorio de terceiros, sem marketplace, chrome-sandbox setuid, camada propria sobre a Workstation.
m=workstation/modulos/vscodium; inst="$m/instalar-vscodium.sh"; cf="$m/Containerfile.vscodium"
[ -s "$inst" ] && sh -n "$inst" || erro "vscodium: instalar-vscodium.sh ausente ou com erro de sintaxe"
[ -s "$cf" ] || erro "vscodium: Containerfile.vscodium ausente"
if [ -s "$inst" ]; then
  [ "$(grep -v '^ *#' "$inst" | grep -Ec '^SHA_(DEB|RPM)_[A-Z0-9_]+=[0-9a-f]{64}$')" -eq 4 ] || erro "vscodium: sha256 ausente ou mal formado (4: deb arm64/amd64, rpm aarch64/x86_64)"
  grep -v '^ *#' "$inst" | grep -q 'sha256sum -c' || erro "vscodium: nao confere o sha256"
  grep -v '^ *#' "$inst" | grep -q 'extensionsGallery' || erro "vscodium: nao remove extensionsGallery do product.json"
  grep -v '^ *#' "$inst" | grep -q 'chmod 4755 "\$cs"' || erro "vscodium: sem chmod 4755 no chrome-sandbox"
  grep -v '^ *#' "$inst" | grep -q 'chrome-sandbox sem o bit setuid' || erro "vscodium: nao confere o setuid do chrome-sandbox"
  grep -v '^ *#' "$inst" | grep -q 'github.com/VSCodium/vscodium/releases/download' || erro "vscodium: nao baixa do release oficial"
  # sem repositorio de terceiros
  if grep -v '^ *#' "$inst" | grep -Eqi 'sources\.list|yum\.repos\.d|add-apt-repository|apt-key|rpm --import|config-manager|gpgkey|packages\.vscodium|paulcarroty'; then erro "vscodium: usa repositorio de terceiros"; fi
  # a tabela de URLs e hashes por arquitetura responde sem rede (--mostrar)
  for fa in "deb arm64" "deb amd64" "rpm aarch64" "rpm x86_64"; do
    set -- $fa
    saida=$(BETA_VSCODIUM_FORMATO=$1 BETA_VSCODIUM_ARQ=$2 sh "$inst" --mostrar 2>&1) || { erro "vscodium: --mostrar falhou para $fa"; continue; }
    case "$saida" in
      "$1 $2 https://github.com/VSCodium/vscodium/releases/download/"*" "????????????????????????????????????????????????????????????????) ;;
      *) erro "vscodium: saida de --mostrar invalida para $fa: $saida" ;;
    esac
  done
  # arquitetura sem pacote e recusada
  if BETA_VSCODIUM_FORMATO=deb BETA_VSCODIUM_ARQ=riscv64 sh "$inst" --mostrar >/dev/null 2>&1; then erro "vscodium: aceitou arquitetura sem pacote"; fi
fi
if [ -s "$cf" ]; then
  grep -q '^ARG BASE_WORKSTATION=' "$cf" || erro "vscodium: sem ARG BASE_WORKSTATION"
  grep -q '^FROM \${BASE_WORKSTATION}$' "$cf" || erro "vscodium: FROM nao parte da Workstation"
  grep -q 'instalar-vscodium.sh' "$cf" || erro "vscodium: Containerfile nao roda o instalador"
  grep -q 'verificar-workstation' "$cf" || erro "vscodium: Containerfile nao roda o verificar-workstation"
fi
# o verificador so confere o VSCodium quando o modulo esta presente
vw=workstation/rootfs/usr/libexec/beta/verificar-workstation
grep -q 'modulos/vscodium' "$vw" || erro "verificar-workstation: nao detecta a presenca do modulo vscodium"
grep -q 'modulo-vscodium-ausente' "$vw" || erro "verificar-workstation: sem o caminho do modulo ausente"
# o verificador da Workstation reprova NVIDIA proprietario e exige os perfis; os ausentes conhecidos sao AVISO
grep -q 'nvidia-proprietario-ausente' workstation/rootfs/usr/libexec/beta/verificar-workstation || erro "verificar-workstation sem a checagem de NVIDIA"
grep -q 'ausente-conhecido-na-base' workstation/rootfs/usr/libexec/beta/verificar-workstation || erro "verificar-workstation sem o aviso de ausente conhecido"
[ "$(cat workstation/rootfs/etc/estacao-beta/edicao)" = workstation ] || erro "marca de edicao da Workstation"
[ -x workstation/rootfs/usr/libexec/beta/verificar-workstation ] || erro "verificar-workstation sem permissao de execucao"
grep -q 'workstation) arquivo=' construir.sh || erro "construir.sh nao conhece a edicao workstation"

# 3. JSONL valido (jq, ou python3 como alternativa)
for j in resultados/*.jsonl; do
  [ -f "$j" ] || continue
  if command -v jq >/dev/null 2>&1; then
    jq -e -c 'select(.base != null and .rodada != null and .build != null)' "$j" >/dev/null || erro "JSONL invalido: $j"
    [ "$(jq -c . "$j" | wc -l)" -eq "$(grep -c . "$j")" ] || erro "linha invalida: $j"
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json,sys; [json.loads(l) for l in open(sys.argv[1]) if l.strip()]' "$j" || erro "JSONL invalido: $j"
  else
    echo "aviso: sem jq nem python3, JSONL nao validado" >&2
  fi
done

# 4. Opcional: verificacao da camada comum em contêiner efemero
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  PREFIXO=${PREFIXO:-beta-proto}; ROTULO=${ROTULO:-base}
  BASES=${BASES:-"debian fedora-bootc alma-atomic"}
  for b in $BASES; do
    echo "==> verificar-camada-comum em $PREFIXO/$b:$ROTULO"
    docker run --rm --entrypoint sh \
      -v "$AQUI/comum/rootfs/usr/libexec/beta/verificar-camada-comum:/verificar.sh:ro" \
      "$PREFIXO/$b:$ROTULO" /verificar.sh || erro "camada comum reprovada em $b"
  done
fi

# 5. Opcional: verificacao da Workstation (imagem $PREFIXO/<base>-workstation:$ROTULO), so se a imagem existir
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  for b in $BASES; do
    docker image inspect "$PREFIXO/$b-workstation:$ROTULO" >/dev/null 2>&1 || { echo "sem imagem $PREFIXO/$b-workstation:$ROTULO, pulado"; continue; }
    echo "==> verificar-workstation em $PREFIXO/$b-workstation:$ROTULO"
    ausentes=; case $b in fedora-bootc) ausentes="freecad" ;; alma-atomic) ausentes="freecad librecad inkscape gimp qgis blender" ;; esac
    docker run --rm --entrypoint sh -e BETA_WS_AUSENTES_CONHECIDOS="$ausentes" "$PREFIXO/$b-workstation:$ROTULO" /usr/libexec/beta/verificar-workstation || erro "Workstation reprovada em $b"
  done
fi

[ "$falhas" -eq 0 ] && echo "imagens: ok" || { echo "imagens: $falhas falha(s)" >&2; exit 1; }
