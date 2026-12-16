#!/bin/sh
# Testes em conteiner dos eventos (precisa de Docker). Tres partes:
#   1. Wazuh: wazuh-logtest-legacy contra decoders e regras locais com as amostras (imagem ~2,2 GB, pacote oficial 4.14.11).
#   2. Bateria de contornos em conteiner privilegiado (noexec real, sudoers, polkit, syslog).
#   3. Sintaxe das regras do auditd com auditctl.
# Imagens (prefixo beta-eventos-): beta-eventos-wazuh e beta-eventos-ferramentas. REMOVER_IMAGEM=1 apaga as duas no fim.
set -eu
AQUI=$(cd "$(dirname "$0")/.." && pwd)
POL=$(cd "$AQUI/.." && pwd)
IW=${BETA_IMAGEM_WAZUH:-beta-eventos-wazuh}; IF=${BETA_IMAGEM_FERRAMENTAS:-beta-eventos-ferramentas}
docker image inspect "$IW" >/dev/null 2>&1 || docker build -q -t "$IW" -f "$AQUI/testes/Dockerfile.wazuh" "$AQUI/testes" >/dev/null
docker image inspect "$IF" >/dev/null 2>&1 || docker build -q -t "$IF" -f "$AQUI/testes/Dockerfile.ferramentas" "$AQUI/testes" >/dev/null
RES=$(mktemp -d); rc=0
echo "== 1. Wazuh logtest"
docker run --rm -v "$AQUI":/e:ro "$IW" /var/ossec/framework/python/bin/python3 /e/testes/rodar_logtest.py /e/amostras /e/wazuh | grep -v '^$' || rc=1
echo "== 2. bateria de contornos"
docker run --rm --privileged -v "$POL":/politicas:ro -v "$AQUI/bateria":/b:ro -v "$RES":/resultados "$IF" bash /b/contornos.sh || rc=1
mkdir -p "$AQUI/bateria/resultados"; cp "$RES/contornos.tsv" "$AQUI/bateria/resultados/contornos.tsv" 2>/dev/null || true
echo "== 3. sintaxe do auditd (EPERM do kernel = sintaxe aceita; qualquer outra resposta = erro)"
docker run --rm --privileged -v "$AQUI/auditd":/a:ro "$IF" bash -c '
  n=0; while IFS= read -r l; do
    case $l in ""|"#"*|"-D"|"-b "*|"-f "*|"-e "*) continue;; esac
    echo "$l" > /tmp/um.rules; out=$(auditctl -R /tmp/um.rules 2>&1)
    case "$out" in *"Operation not permitted"*) n=$((n+1));; *) echo "FALHA sintaxe: $l -> $out"; exit 1;; esac
  done < /a/beta-seguranca.rules; echo "OK    auditctl aceita a sintaxe de $n regras (a carga no kernel nao e possivel em conteiner)"' || rc=1
rm -rf "$RES"
[ "${REMOVER_IMAGEM:-0}" = 1 ] && docker rmi "$IW" "$IF" >/dev/null 2>&1 || true
exit $rc
