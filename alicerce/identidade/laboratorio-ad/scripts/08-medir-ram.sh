#!/bin/sh
# RAM em repouso: PSS do SSSD (todos os processos) na estação; cgroup do DC e do Keycloak. Valores em MiB.
set -eu; . "$(dirname "$0")/lib.sh"
mib() { python3 -c "print('%.1f'%($1/1048576))"; }
cg() { docker exec "$1" sh -c "cat /sys/fs/cgroup/memory.current"; }
anon() { docker exec "$1" sh -c "sed -n 's/^anon //p' /sys/fs/cgroup/memory.stat"; }
echo "## SSSD na estação (PSS por processo, KiB)"
sest sh -c "smem -c 'pid pss uss command' -P '^/usr/(sbin|libexec/sssd)/sssd' | grep -v smem"
t=$(sest sh -c "smem -t -c pss -P '^/usr/(sbin|libexec/sssd)/sssd' | tail -1" | tr -d ' ')
echo "SSSD, soma de PSS: $(python3 -c "print('%.1f'%($t/1024))") MiB"
echo "## DC (Samba AD): cgroup total $(mib $(cg $DC)) MiB, anon $(mib $(anon $DC)) MiB"
echo "## Keycloak 26.4 (start-dev, H2): cgroup total $(mib $(cg $KC)) MiB, anon $(mib $(anon $KC)) MiB; RSS do java $(docker exec $KC sh -c "sed -n 's/^VmRSS:[ \t]*//p' /proc/1/status")"
