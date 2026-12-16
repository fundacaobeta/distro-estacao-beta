#!/bin/sh
# Testes do BETA Agente (Rust) para `make test-alicerce`. Sem rede externa: so loopback (127.0.0.1).
# Requer cargo. As dependencias vem do cache do cargo; use BETA_OFFLINE=1 para proibir qualquer download.
# CARGO_TARGET_DIR muda a pasta de build (padrao: alicerce/agente/target).
set -eu
cd "$(dirname "$0")"
if ! command -v cargo >/dev/null 2>&1; then
  echo "agente: cargo nao encontrado (instale o Rust, https://rustup.rs)" >&2
  exit 1
fi
exec cargo test --workspace --locked ${BETA_OFFLINE:+--offline} "$@"
