#!/usr/bin/env bash
# Roda o OpenSCAP com o perfil CIS Nível 1 Servidor do Debian 13 contra a imagem do servidor, já inicializada com systemd.
# Uso: ./varrer-scap.sh [rotulo]   (precisa da imagem beta-servidor/debian-varredura:<rotulo>, ALVO=varredura ./construir.sh debian)
# Variáveis: PERFIL (cis_level1_server), SAIDA (/tmp/beta-servidor/scap, fora do repositório: o XML e o HTML são grandes).
# Resumo versionado: resultados/scap-debian-<rotulo>.txt. O contêiner beta-servidor-varredura é PARADO no fim, não removido.
set -uo pipefail
aqui=$(cd "$(dirname "$0")" && pwd)
rot=${1:-base}; PERFIL=${PERFIL:-cis_level1_server}; SAIDA=${SAIDA:-/tmp/beta-servidor/scap}
IMG=beta-servidor/debian-varredura:$rot
ID=$(docker image inspect -f '{{.Id}}' "$IMG" | sed 's/^sha256://' | cut -c1-8); C=beta-servidor-varredura-$rot-$ID
mkdir -p "$SAIDA" "$aqui/resultados"
grep -qx "$C" <<<"$(docker ps -a --format '{{.Names}}')" || docker run -d --name "$C" --privileged --cgroupns=host --tmpfs /run --tmpfs /run/lock --memory 2g "$IMG" >/dev/null
docker start "$C" >/dev/null 2>&1
i=0; until grep -Eq 'running|degraded' <<<"$(docker exec "$C" systemctl is-system-running 2>/dev/null)"; do i=$((i+1)); [ $i -lt 45 ] || break; sleep 2; done
DS=/usr/share/xml/scap/ssg/content/ssg-debian13-ds.xml
# O conteúdo SSG trata o sistema como "contêiner" se existir /.dockerenv e marca como notapplicable as regras de máquina.
# MAQUINA=1 renomeia esse marcador durante a varredura (e o devolve no fim) para avaliar essas regras também.
SUF=""
if [ "${MAQUINA:-0}" = 1 ]; then SUF="-maquina"; docker exec "$C" sh -c 'mv /.dockerenv /.dockerenv.beta 2>/dev/null; true'; fi
rot_arq="$rot$SUF"
docker exec "$C" oscap xccdf eval --profile "xccdf_org.ssgproject.content_profile_$PERFIL" \
  --results /var/tmp/resultado.xml --report /var/tmp/relatorio.html "$DS" >"$SAIDA/oscap-$rot_arq.out" 2>&1
echo "oscap terminou com código $? (2 = houve regras reprovadas, esperado)"
docker cp "$C":/var/tmp/resultado.xml "$SAIDA/resultado-$rot_arq.xml"; docker cp "$C":/var/tmp/relatorio.html "$SAIDA/relatorio-$rot_arq.html"
{ echo "# OpenSCAP $(docker exec "$C" oscap --version | head -1), conteúdo SSG $(docker exec "$C" sh -c "oscap info $DS | grep -i 'Generated' | head -1")"
  echo "# imagem $IMG, executado em $(date -u +%FT%TZ), modo ${SUF:-contêiner (regras de máquina ficam notapplicable)}"
  python3 "$aqui/resumir-scap.py" "$SAIDA/resultado-$rot_arq.xml"; } | tee "$aqui/resultados/scap-debian-$rot_arq.txt"
[ -n "$SUF" ] && docker exec "$C" sh -c 'mv /.dockerenv.beta /.dockerenv 2>/dev/null; true'
docker stop -t 20 "$C" >/dev/null
