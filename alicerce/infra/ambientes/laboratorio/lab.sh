#!/bin/sh
# Prefeitura de laboratório em contêineres locais. Um comando sobe tudo, outro destrói.
#   alicerce/infra/ambientes/laboratorio/lab.sh subir|verificar|planejar|destruir|estado
# Requer Docker. O OpenTofu roda pela imagem oficial (alicerce/infra/tofu.sh).
# Segredos de laboratório ficam em .segredos-lab/ (fora do Git) e o estado é cifrado.
set -eu
AQUI=$(cd "$(dirname "$0")" && pwd)
INFRA=$(cd "$AQUI/../.." && pwd)
SEG="$AQUI/.segredos-lab"
DIR=ambientes/laboratorio
PORTA_KC=${BETA_LAB_PORTA_KEYCLOAK:-18080}
PORTA_DNS=${BETA_LAB_PORTA_DNS:-15353}
PORTA_REG=${BETA_LAB_PORTA_REGISTRO:-15000}

gerar_segredos() {
  mkdir -p "$SEG" "$AQUI/.estado"
  chmod 700 "$SEG"
  [ -s "$SEG/admin" ] || { LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 24 >"$SEG/admin"; chmod 600 "$SEG/admin"; }
  [ -s "$SEG/estado" ] || { LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32 >"$SEG/estado"; chmod 600 "$SEG/estado"; }
  TF_VAR_senha_admin=$(cat "$SEG/admin")
  SENHA_ESTADO=$(cat "$SEG/estado")
  TF_ENCRYPTION=$(cat <<HCL
key_provider "pbkdf2" "lab" {
  passphrase = "$SENHA_ESTADO"
}
method "aes_gcm" "lab" {
  keys = key_provider.pbkdf2.lab
}
state {
  method   = method.aes_gcm.lab
  enforced = true
}
plan {
  method   = method.aes_gcm.lab
  enforced = true
}
HCL
)
  export TF_VAR_senha_admin TF_ENCRYPTION
  export BETA_TOFU_SOCKET=1
}

tofu() { "$INFRA/tofu.sh" "$DIR" "$@"; }

cmd=${1:-ajuda}
case "$cmd" in
  subir)
    gerar_segredos
    inicio=$(date +%s)
    tofu init -input=false
    tofu apply -input=false -auto-approve
    echo "subir: $(( $(date +%s) - inicio )) s"
    ;;
  planejar)
    # Código de saída 0 = sem deriva; 2 = há mudanças pendentes.
    gerar_segredos
    tofu plan -input=false -detailed-exitcode
    ;;
  destruir)
    gerar_segredos
    inicio=$(date +%s)
    tofu destroy -input=false -auto-approve
    echo "destruir: $(( $(date +%s) - inicio )) s"
    ;;
  verificar)
    gerar_segredos
    exec sh "$AQUI/verificar.sh" "$PORTA_KC" "$PORTA_DNS" "$PORTA_REG" "$SEG/admin"
    ;;
  estado)
    # Prova que o estado está cifrado: não pode haver senha em texto claro.
    f="$AQUI/.estado/terraform.tfstate"
    [ -s "$f" ] || { echo "sem estado"; exit 1; }
    grep -q '"encrypted_data"' "$f" && echo "estado cifrado: sim" || { echo "estado cifrado: NAO"; exit 1; }
    if grep -q "$(cat "$SEG/admin")" "$f"; then echo "senha em claro no estado: SIM"; exit 1; else echo "senha em claro no estado: nao"; fi
    ;;
  *)
    echo "uso: lab.sh subir | verificar | planejar | estado | destruir" >&2
    exit 2
    ;;
esac
