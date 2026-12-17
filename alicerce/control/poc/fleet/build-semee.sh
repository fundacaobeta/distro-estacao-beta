#!/bin/sh
# Compila o servidor Fleet a partir do fonte da tag, SEM o diretório ee/ (decisão D5, ESTUDO.md §11).
# 1. baixa fleet-v5.0.0; 2. copia sem ee/ e sem frontend/; 3. reescreve os imports .../v4/ee/... para .../v4/semee/...;
# 4. põe os substitutos da Beta (fleet/semee, 20 pacotes, só o que o código MIT chama); 5. go build linux/arm64 e nativo.
# Também compila o orbit (agente) sem ee/. Rede e ~4 GB (fonte, módulos Go e cache em segredos/). Sem a tag "full": API completa, sem painel web (ver §11).
set -eu
cd "$(dirname "$0")/.."
TAG=fleet-v5.0.0; S=segredos/fleet-src; D=segredos/fleet-noee
export GOCACHE="$PWD/segredos/gocache" GOMODCACHE="$PWD/segredos/gomod" GOFLAGS=-mod=mod
[ -f $S/go.mod ] || { mkdir -p $S; curl -fsSL "https://github.com/fleetdm/fleet/archive/refs/tags/$TAG.tar.gz" | tar xz -C $S --strip-components=1; }
[ -d $D ] || rsync -a --exclude node_modules --exclude frontend/ --exclude ee/ $S/ $D/
[ ! -d $D/ee ] || { echo "ERRO: $D/ee existe" >&2; exit 1; }
grep -rl '"github.com/fleetdm/fleet/v4/ee/' --include='*.go' $D | xargs sed -i.orig 's#"github.com/fleetdm/fleet/v4/ee/#"github.com/fleetdm/fleet/v4/semee/#' || true
find $D -name '*.go.orig' -exec rm {} +
rsync -a --delete fleet/semee/ $D/semee/
# Telemetria: sem patch. No Free, enable_analytics=false já vale (IsAllowDisableTelemetry é !IsPremium || ...; provado em resultados/saida-de-rede-*.txt, ESTUDO.md §16.5).
rm -rf $D/orbit/cmd/fetch_cert   # só emite certificado SCEP de identidade de host (ee/orbit/pkg/scep)
( cd $D
  go list -tags fts5,netgo -deps ./cmd/fleet | grep 'fleet/v4/ee/' && { echo "ERRO: pacote ee/ no grafo" >&2; exit 1; }
  CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -tags fts5,netgo -trimpath -o ../fleet-noee-linux-arm64 ./cmd/fleet
  CGO_ENABLED=1 go build -tags fts5,netgo -o ../fleet-noee.bin ./cmd/fleet
  # agente (fleetd/orbit) sem ee/, Linux arm64 e amd64 (ESTUDO.md §14)
  go list -tags fts5,netgo -deps ./orbit/cmd/orbit | grep 'fleet/v4/ee/' && { echo "ERRO: pacote ee/ no grafo do orbit" >&2; exit 1; }
  OV=${ORBIT_VERSAO:-1.65.0}
  for A in arm64 amd64; do
    CGO_ENABLED=0 GOOS=linux GOARCH=$A go build -trimpath -ldflags "-s -w -X github.com/fleetdm/fleet/v4/orbit/pkg/build.Version=$OV" \
      -o ../orbit-noee-linux-$A ./orbit/cmd/orbit
  done )
shasum -a 256 segredos/fleet-noee-linux-arm64 segredos/fleet-noee.bin segredos/orbit-noee-linux-*
