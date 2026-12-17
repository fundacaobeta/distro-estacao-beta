#!/bin/sh
# Gera o painel web (frontend do Fleet, MIT) e compila o servidor sem ee/ com a tag "full" (ESTUDO.md §14).
# Pré-requisito: fleet/build-semee.sh já rodou (fonte em segredos/fleet-src e árvore sem ee/ em segredos/fleet-noee).
# Precisa de node >= 24 e yarn 1.22 (rede; ~1 GB de node_modules em segredos/fleet-ui, que pode ser apagado depois).
set -eu
cd "$(dirname "$0")/.."
S=segredos/fleet-src; U=segredos/fleet-ui; D=segredos/fleet-noee
export GOCACHE="$PWD/segredos/gocache" GOMODCACHE="$PWD/segredos/gomod" GOFLAGS=-mod=mod
# 1. o frontend não importa nada de ee/ (conferido no fonte da tag)
if grep -rlE "fleet/v4/ee/|from \"ee/|'ee/" $S/frontend >/dev/null 2>&1; then echo "ERRO: frontend referencia ee/" >&2; exit 1; fi
mkdir -p $U/pkg/file
( cd $S && rsync -a package.json yarn.lock .npmrc .yarnrc babel.config.json webpack.config.js tsconfig.json frontend assets schema ../fleet-ui/ \
  && rsync -a pkg/file/scripts ../fleet-ui/pkg/file/ )
( cd $U
  yarn install --frozen-lockfile --ignore-scripts --non-interactive
  yarn -s generate:osquery-sql-parser
  NODE_ENV=production yarn -s run webpack )
# 2. entrega assets e templates à árvore sem ee/ e embute com go-bindata (como o "make generate-go" do Fleet)
rsync -a $U/assets/ $D/assets/
mkdir -p $D/frontend && rsync -a $U/frontend/templates $D/frontend/
( cd $D
  go run github.com/kevinburke/go-bindata/go-bindata -pkg=bindata -tags full -o=server/bindata/generated.go frontend/templates/ assets/... server/mail/templates
  go list -tags fts5,netgo,full -deps ./cmd/fleet | grep 'fleet/v4/ee/' && { echo "ERRO: pacote ee/ no grafo (tag full)" >&2; exit 1; }
  CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build -tags fts5,netgo,full -trimpath -o ../fleet-noee-full-linux-arm64 ./cmd/fleet )
shasum -a 256 segredos/fleet-noee-full-linux-arm64
