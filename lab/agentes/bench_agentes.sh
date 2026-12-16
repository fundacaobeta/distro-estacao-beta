#!/bin/bash
# Mede PSS e CPU do osquery e do agente Wazuh (sem manager) por 5 minutos, uma linha JSON por minuto.
# Uso:  bench_agentes.sh        (como root, dentro do contêiner da imagem Dockerfile.agentes)
# Env:  WORK  diretório de trabalho (padrão: temporário)
# Exemplo (contexto = lab/agentes): docker build -t beta-lab:agentes -f Dockerfile.agentes . &&
#   docker run --rm -v "$PWD:/lab:ro" beta-lab:agentes /lab/bench_agentes.sh >> agentes.jsonl
WORK=${WORK:-$(mktemp -d)}
# osquery com a configuração padrão do Fleet (pacotes de consultas periódicas modestos), Wazuh sem manager.
mkdir -p /etc/osquery
cat > /etc/osquery/osquery.conf <<'J'
{"options":{"schedule_splay_percent":10,"logger_plugin":"filesystem","disable_events":false,"events_expiry":3600},
 "schedule":{
  "processos":{"query":"SELECT pid,name,path FROM processes;","interval":60},
  "pacotes":{"query":"SELECT name,version FROM deb_packages;","interval":300},
  "usuarios":{"query":"SELECT * FROM logged_in_users;","interval":60},
  "portas":{"query":"SELECT * FROM listening_ports;","interval":120},
  "so":{"query":"SELECT * FROM os_version;","interval":3600}}}
J
osqueryd --config_path=/etc/osquery/osquery.conf --database_path=$WORK/osq.db --pidfile=$WORK/osq.pid --logger_path=$WORK --daemonize >/dev/null 2>&1
/var/ossec/bin/wazuh-control start >/dev/null 2>&1
for t in 60 120 180 240 300; do sleep 60
 O=$(smem -P "osqueryd" -c pss -H | awk '{s+=$1}END{print s+0}')
 W=$(smem -P "wazuh|ossec" -c pss -H | awk '{s+=$1}END{print s+0}')
 OC=$(ps -C osqueryd -o %cpu= | awk '{s+=$1}END{print s+0}'); WC=$(ps -eo comm,%cpu | awk '/wazuh/{s+=$2}END{print s+0}')
 echo "{\"t\":$t,\"osquery_pss_kib\":$O,\"wazuh_pss_kib\":$W,\"osquery_cpu\":$OC,\"wazuh_cpu\":$WC}"
done
