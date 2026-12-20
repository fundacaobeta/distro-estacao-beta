# shellcheck shell=sh
# Perfil desenvolvimento (Estacao Beta, Workstation): caches de linguagem na area com execucao permitida,
# porque /home e noexec. Sem isto, cargo, go e npm gravam binarios em /home e o fapolicyd os nega.
if [ -d /srv/dev ] && [ -n "${USER:-}" ]; then
  d="/srv/dev/$USER"
  [ -d "$d" ] || mkdir -m 0700 "$d" 2>/dev/null || :
  if [ -d "$d" ] && [ -n "$(find "$d" -prune -user "$(id -u)" 2>/dev/null)" ]; then
    export CARGO_HOME="$d/cargo" GOPATH="$d/go" GOBIN="$d/go/bin" npm_config_prefix="$d/npm" PIP_USER=0
    PATH="$d/cargo/bin:$d/go/bin:$d/npm/bin:$PATH"
    export PATH
  fi
  unset d
fi
