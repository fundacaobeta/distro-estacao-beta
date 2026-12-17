#!/bin/sh
# Gera o .deb arm64 do agente com o orbit compilado pela Beta sem ee/ (ESTUDO.md §14, achado L9).
# 1. fleetctl package monta o .deb com --disable-updates (o orbit não troca de binário nem consulta o TUF em execução);
# 2. este script troca /opt/orbit/bin/orbit/linux-arm64/stable/orbit pelo binário de segredos/orbit-noee-linux-arm64
#    (fleet/build-semee.sh) e fixa ORBIT_UPDATE_URL em endereço inválido, para qualquer tentativa de atualização falhar fechada.
# A trava de tabelas vai no pacote (--osquery-flagfile=tabelas/trava/osquery.flags); o GitOps do tenant precisa repeti-la (tabelas/conferir-trava.sh, T12).
# O osqueryd embutido vem do canal TUF oficial da Fleet no momento do pacote (binário do osquery, Apache-2.0/GPL-2.0).
# Pré-requisitos: bin/fleetctl, segredos/fleet-enroll-secret, segredos/orbit-noee-linux-arm64, Docker (imagem debian:13).
# Uso: empacotar-orbit-semee.sh [URL_DO_FLEET]   (padrão http://beta-control-fleet-server:8080)
set -eu
cd "$(dirname "$0")/.."
URL=${1:-http://beta-control-fleet-server:8080}
export FLEETCTL_CONFIG="$PWD/segredos/fleetctl.yml"
bin/fleetctl package --type=deb --arch=arm64 --fleet-url="$URL" --enroll-secret="$(cat segredos/fleet-enroll-secret)" \
  --insecure --disable-open-folder --disable-updates --enable-scripts --osquery-flagfile=tabelas/trava/osquery.flags --outfile=segredos/pacotes/fleet-base-arm64.deb >/dev/null
docker run --rm -v "$PWD/segredos:/s" debian:13 sh -ec '
  rm -rf /w && mkdir /w && dpkg-deb -R /s/pacotes/fleet-base-arm64.deb /w
  install -m 755 /s/orbit-noee-linux-arm64 /w/opt/orbit/bin/orbit/linux-arm64/stable/orbit
  sed -i "s#^ORBIT_UPDATE_URL=.*#ORBIT_UPDATE_URL=https://atualizacoes.beta.invalid#" /w/etc/default/orbit
  sed -i "s/^Version: .*/Version: 1.65.0+beta1/" /w/DEBIAN/control
  dpkg-deb -b /w /s/pacotes/fleet-semee-linux-arm64.deb >/dev/null'
shasum -a 256 segredos/pacotes/fleet-semee-linux-arm64.deb
