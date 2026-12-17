#!/bin/sh
# Inscreve uma estação Debian 13 no OpenUEM da PoC (executado em 2026-12-17, ESTUDO.md §2).
# O pacote 0.11.0 pergunta por debconf, pré-depende de crudini e o postinst chama sudo: sem preseed e sem sudo a
# instalação trava ou falha. A admissão ("WaitingForAdmission" -> "Enabled") é feita no console; aqui, por SQL, só no laboratório.
set -eu
cd "$(dirname "$0")/.."
C=beta-control-est-uem-debian-1; V=0.11.0; P=segredos/pacotes/openuem-agent_${V}_arm64.deb; K=segredos/openuem-docker/certificates
[ -f $P ] || curl -fsSL -o $P https://apt.openuem.eu/pool/main/openuem-agent_${V}_arm64.deb
docker ps -a --format '{{.Names}}' | grep -qx $C || docker run -d --name $C --hostname $C --privileged --cgroupns=host \
  --network beta-control-openuem_openuem -v /sys/fs/cgroup:/sys/fs/cgroup:rw --tmpfs /run --tmpfs /tmp beta-control-estacao-debian >/dev/null
sleep 5
docker exec $C mkdir -p /etc/openuem-agent/certificates
docker cp $K/ca/ca.cer $C:/etc/openuem-agent/certificates/ca.cer
docker cp $K/console/sftp.cer $C:/etc/openuem-agent/certificates/sftp.cer
docker cp $K/agents/agent.cer $C:/etc/openuem-agent/certificates/agent.cer
docker cp $K/agents/agent.key $C:/etc/openuem-agent/certificates/agent.key
docker cp $P $C:/root/a.deb
docker exec $C sh -c 'printf "%s\n" "openuem-agent openuem-agent/nats-server string nats.openuem.example:4433" \
  "openuem-agent openuem-agent/sftp-port string 2022" "openuem-agent openuem-agent/vnc-proxy-port string 1433" \
  "openuem-agent openuem-agent/org string" "openuem-agent openuem-agent/site string" | debconf-set-selections
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq sudo /root/a.deb && systemctl restart openuem-agent'
sleep 30
docker exec openuem-db sh -c "PGPORT=5434 psql -U openuem -d openuem -c \"update agents set agent_status='Enabled' where hostname ilike '%uem-debian%'; select hostname,os,agent_status from agents\""
