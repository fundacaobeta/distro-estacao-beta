#!/usr/bin/env bash
# bancada-titulo: Agente Wazuh lendo o journald e o manager de teste em conteiner (regras locais da Beta)
# bancada-tempo: 15-25 min (a primeira vez, com download do manager)
# bancada-risco: altera-etc
# bancada-requer: root systemd motor rede nao-conteiner
# bancada-comandos: curl gpg journalctl logger systemd-cat python3 useradd runuser
# bancada-pacotes-debian: curl gnupg systemd python3 passwd util-linux podman
# bancada-pacotes-fedora: curl gnupg2 systemd python3 shadow-utils util-linux podman
# bancada-nota: instala o pacote wazuh-agent (repositorio oficial da Wazuh) e liga o servico na maquina; o manager roda em contêiner (imagem construida de estacao/politicas/eventos/testes/Dockerfile.wazuh, cerca de 2 GB). SO EM VM OU MAQUINA DESCARTAVEL. Desfazer: modulos/04-wazuh.sh --desfazer
#
# Uso: sudo lab/bancada-x86/modulos/04-wazuh.sh [--desfazer]
#   BETA_WAZUH_VERSAO=4.14.11-1   versao do pacote (a mesma do manager de teste do repositorio)
# Quanto mais do modulo 02 estiver instalado (polkit, sudoers, fapolicyd, auditd), mais eventos REAIS o teste gera;
# o que faltar vira "pulado" ou evento sintetico (marcado como tal). Nao rode 02 --desfazer antes deste modulo.
set -u
AQUI=$(cd "$(dirname "$0")" && pwd)
. "$AQUI/../lib/bancada.sh"
VER=${BETA_WAZUH_VERSAO:-4.14.11-1}
CTR=beta-bancada-wazuh
IMG=beta-bancada-wazuh-manager

if [ "${1:-}" = --desfazer ]; then
  amb_detectar
  M=docker; [ "$AMB_PODMAN" = 1 ] && [ "$AMB_DOCKER" = 0 ] && M=podman
  echo "Sera feito (somente o que este modulo criou):"
  echo "  1. parar e remover o conteiner '$CTR' (o manager de teste)"
  echo "  2. parar e remover o pacote wazuh-agent (apt-get purge / dnf remove), o que apaga /var/ossec desta maquina"
  echo "  3. remover /etc/apt/sources.list.d/wazuh.list e /usr/share/keyrings/wazuh.gpg (Debian) ou /etc/yum.repos.d/wazuh.repo (Fedora)"
  echo "  4. a imagem '$IMG' fica (remova com: $M rmi $IMG)"
  if [ "${BETA_BANCADA_CONFIRMO:-}" != SIM-DESCARTAVEL ]; then printf 'Digite DESFAZER para continuar: '; read -r r; [ "$r" = DESFAZER ] || { echo cancelado; exit 1; }; fi
  "$M" rm -f "$CTR" 2>/dev/null
  systemctl disable --now wazuh-agent 2>/dev/null
  if command -v apt-get >/dev/null; then apt-get purge -y wazuh-agent; rm -f /etc/apt/sources.list.d/wazuh.list /usr/share/keyrings/wazuh.gpg; else dnf remove -y wazuh-agent; rm -f /etc/yum.repos.d/wazuh.repo; fi
  id betawazuh >/dev/null 2>&1 && echo "o usuario betawazuh continua (userdel -r betawazuh para remover)"
  exit 0
fi

b_inicio "04-wazuh" "$0"
EVT=$(b_repo estacao/politicas/eventos)
[ -f "$EVT/wazuh/local_rules.xml" ] || { b_teste repo-eventos falha "estacao/politicas/eventos existe" "" "ausente"; b_fim; exit $?; }

if ! b_confirmar_descartavel "instala o pacote wazuh-agent e o repositorio da Wazuh (apt/dnf), liga o servico wazuh-agent, acrescenta trechos ao ossec.conf, cria o usuario betawazuh, sobe um conteiner com o manager de teste nas portas 1514 e 1515"; then
  b_teste confirmacao pulado "Confirmacao de maquina descartavel" "" "" "a pessoa nao confirmou (ou nao ha terminal); nada foi alterado"
  b_fim 0; exit 0
fi

M=docker; [ "$AMB_DOCKER" = 0 ] && M=podman
W=$(mktemp -d /var/tmp/beta-bancada-04.XXXXXX)
trap 'rm -rf "$W"' EXIT

# ---------- 1. manager de teste em conteiner
if ! "$M" image inspect "$IMG" >/dev/null 2>&1; then
  echo "construindo $IMG (baixa o pacote wazuh-manager $VER; demora alguns minutos)"
  if "$M" build -q -t "$IMG" --build-arg "WAZUH_VERSAO=$VER" -f "$EVT/testes/Dockerfile.wazuh" "$EVT/testes" >"$W/build.log" 2>&1; then b_teste manager.imagem ok "Imagem do manager construida (Dockerfile.wazuh, pacote $VER)"
  else b_teste manager.imagem falha "Construir a imagem do manager" "build ok" "$(tail -n 2 "$W/build.log")"; b_fim; exit $?; fi
else b_teste manager.imagem ok "Imagem do manager ja existe ($IMG)"; fi
"$M" rm -f "$CTR" >/dev/null 2>&1
"$M" create --name "$CTR" -p 1514:1514 -p 1515:1515 "$IMG" sh -c '/var/ossec/bin/wazuh-control start; sleep 5; tail -F /var/ossec/logs/ossec.log' >/dev/null 2>"$W/create.log" \
  || { b_teste manager.criar falha "Criar o conteiner do manager" "criado" "$(head -c 300 "$W/create.log")"; b_fim; exit $?; }
"$M" cp "$EVT/wazuh/local_rules.xml" "$CTR":/var/ossec/etc/rules/local_rules.xml
"$M" cp "$EVT/wazuh/local_decoder.xml" "$CTR":/var/ossec/etc/decoders/local_decoder.xml
"$M" start "$CTR" >/dev/null
sleep 20
if "$M" exec "$CTR" /var/ossec/bin/wazuh-control status 2>/dev/null | grep -q "wazuh-analysisd is running"; then b_teste manager.sobe ok "Manager de teste ativo com as regras e decoders locais da Beta"
else b_teste manager.sobe falha "Manager de teste ativo" "wazuh-analysisd running" "$("$M" logs --tail 5 "$CTR" 2>&1 | tr '\n' ' ' | head -c 300)"; b_fim; exit $?; fi
"$M" exec "$CTR" sh -c 'grep -c "rule id=\"1005" /var/ossec/etc/rules/local_rules.xml' >"$W/nregras" 2>/dev/null
b_teste manager.regras info "Regras 1005xx presentes no manager" "" "$(cat "$W/nregras")"

# ---------- 2. agente na maquina
if command -v apt-get >/dev/null 2>&1; then
  curl -fsSL https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --dearmor -o /usr/share/keyrings/wazuh.gpg 2>"$W/gpg.log"
  echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
  apt-get update -qq >"$W/apt.log" 2>&1
  WAZUH_MANAGER=127.0.0.1 DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "wazuh-agent=$VER" >>"$W/apt.log" 2>&1; rc=$?
elif command -v dnf >/dev/null 2>&1; then
  rpm --import https://packages.wazuh.com/key/GPG-KEY-WAZUH
  printf '[wazuh]\ngpgcheck=1\ngpgkey=https://packages.wazuh.com/key/GPG-KEY-WAZUH\nenabled=1\nname=Wazuh repository\nbaseurl=https://packages.wazuh.com/4.x/yum/\nprotect=1\n' > /etc/yum.repos.d/wazuh.repo
  WAZUH_MANAGER=127.0.0.1 dnf install -y "wazuh-agent-${VER%-*}" >"$W/apt.log" 2>&1; rc=$?
else rc=1; echo "sem apt nem dnf" > "$W/apt.log"; fi
if [ $rc -ne 0 ] || [ ! -x /var/ossec/bin/wazuh-control ]; then b_teste agente.instalar falha "Instalar o pacote wazuh-agent $VER" "instalado" "$(tail -n 2 "$W/apt.log")"; b_fim; exit $?; fi
b_teste agente.instalar ok "Pacote wazuh-agent $VER instalado do repositorio oficial"
# Trechos da Beta no ossec.conf do agente (localfile do journal e syscheck). Cada um traz o seu <ossec_config>.
cp -n /var/ossec/etc/ossec.conf /var/ossec/etc/ossec.conf.antes-da-bancada
cat "$EVT/wazuh/ossec-localfile.conf" "$EVT/wazuh/ossec-syscheck.conf" >> /var/ossec/etc/ossec.conf
systemctl enable --now wazuh-agent >/dev/null 2>"$W/ag.err"; sleep 25
if /var/ossec/bin/wazuh-control status 2>/dev/null | grep -q "wazuh-agentd is running"; then b_teste agente.sobe ok "wazuh-agent roda com o ossec.conf da Beta"
else b_teste agente.sobe falha "wazuh-agent roda" "wazuh-agentd running" "$(tail -n 3 /var/ossec/logs/ossec.log | tr '\n' ' ' | head -c 300)"; b_fim; exit $?; fi
grep -q "journald" /var/ossec/logs/ossec.log && b_teste agente.journald ok "O agente abriu a leitura do journald (log_format journald)" || b_teste agente.journald falha "O agente abriu a leitura do journald" "linha 'journald' no ossec.log" "ausente (versao do agente sem suporte?)"
i=0; until "$M" exec "$CTR" /var/ossec/bin/agent_control -l 2>/dev/null | grep -q "Active"; do sleep 3; i=$((i+1)); [ $i -lt 20 ] || break; done
"$M" exec "$CTR" /var/ossec/bin/agent_control -l 2>/dev/null | grep -q "Active" && b_teste agente.conecta ok "O agente se registrou e esta Active no manager (1514/1515)" || b_teste agente.conecta falha "O agente fica Active no manager" "Active" "$("$M" exec "$CTR" /var/ossec/bin/agent_control -l 2>&1 | tail -n 2 | tr '\n' ' ')"

# ---------- 3. eventos: reais quando a camada 02 esta presente
id betawazuh >/dev/null 2>&1 || useradd -m -s /bin/bash betawazuh
como() { runuser -u betawazuh -- "$@"; }
alerta() { # numero-da-regra: 0 se apareceu em alerts.json
  "$M" exec "$CTR" sh -c "grep -c '\"id\":\"$1\"' /var/ossec/logs/alerts/alerts.json" 2>/dev/null | awk '{exit !($1>0)}'
}
espera_alerta() { local r=$1 i=0; while [ $i -lt 20 ]; do alerta "$r" && return 0; sleep 3; i=$((i+1)); done; return 1; }

como sudo -n /usr/bin/id >/dev/null 2>&1
if espera_alerta 100531; then b_teste evento.sudo-negado ok "REAL: sudo negado vira alerta 100531 no manager"; else b_teste evento.sudo-negado falha "REAL: sudo negado vira alerta 100531" "alerta no manager" "ausente em 60 s"; fi

if [ -f /etc/polkit-1/rules.d/49-beta-travas.rules ]; then
  como pkexec /bin/true >/dev/null 2>&1
  espera_alerta 100541 && b_teste evento.pkexec-negado ok "REAL: pkexec negado vira alerta 100541" || b_teste evento.pkexec-negado falha "REAL: pkexec negado vira alerta 100541" "alerta" "ausente em 60 s"
  espera_alerta 100545 && b_teste evento.polkit-negado ok "REAL: negacao do polkit vira alerta 100545" || b_teste evento.polkit-negado falha "REAL: negacao do polkit vira alerta 100545" "alerta" "ausente em 60 s (o drop-in 10-beta-log.conf esta ativo?)"
else
  b_teste evento.pkexec-negado pulado "REAL: pkexec negado vira alerta 100541" "" "" "as regras polkit da Beta nao estao instaladas (rode o modulo 02 antes)"
  echo "beta-trava negada acao=org.freedesktop.policykit.exec usuario=betawazuh" | systemd-cat -t polkitd -p notice
  espera_alerta 100545 && b_teste evento.polkit-sintetico ok "SINTETICO: linha 'beta-trava negada' no journal vira alerta 100545 (prova decoder e leitura do journald, nao o polkit)" || b_teste evento.polkit-sintetico falha "SINTETICO: linha polkitd no journal vira alerta 100545" "alerta" "ausente em 60 s"
fi
if systemctl is-active --quiet fapolicyd 2>/dev/null; then
  b_teste evento.fapolicyd pulado "REAL: negacao do fapolicyd vira alerta 100510" "" "" "fapolicyd ativo mas sem usuario de teste de /home; rode o modulo 02 e confira os alertas manualmente"
else
  b_teste evento.fapolicyd pulado "REAL: negacao do fapolicyd vira alerta 100510" "" "" "fapolicyd parado (o modulo 02 o desliga no fim); ligue-o e execute um binario de /home para gerar o evento"
fi
if auditctl -l 2>/dev/null | grep -q beta-politica; then
  echo "# bancada" > /etc/sudoers.d/zz-bancada-04; rm -f /etc/sudoers.d/zz-bancada-04
  espera_alerta 100560 && b_teste evento.audit-politica ok "REAL: alteracao em /etc/sudoers.d vira alerta 100560 (audit.log)" || b_teste evento.audit-politica falha "REAL: alteracao em /etc/sudoers.d vira alerta 100560" "alerta" "ausente em 60 s"
else
  b_teste evento.audit-politica pulado "REAL: alteracao em arquivo de politica vira alerta 100560" "" "" "regras do auditd nao carregadas (rode o modulo 02)"
fi

# ---------- 4. custo do agente (RAM ociosa)
sleep 60
RSS=$(ps -eo rss,comm | awk '/wazuh|ossec/ {s+=$1} END {print s+0}')
PSS=0; for p in $(pgrep -f '/var/ossec/bin/wazuh-(agentd|logcollector|syscheckd|execd|modulesd)'); do v=$(awk '/^Pss:/ {print $2}' /proc/$p/smaps_rollup 2>/dev/null); PSS=$((PSS + ${v:-0})); done
b_medida wazuh-agente-rss "$RSS" KiB "estado=ocioso;versao=$VER"
b_medida wazuh-agente-pss "$PSS" KiB "estado=ocioso;versao=$VER"
b_humano 1 wazuh.painel "Opcional: abra o painel do Wazuh de uma instalacao completa e confira a ordem de severidade dos alertas 1005xx com a tabela de estacao/politicas/eventos/README.md." "Os niveis (3 a 12) dos alertas vistos batem com a tabela do README de eventos."
echo; echo "Para DESFAZER: sudo $0 --desfazer"
b_fim
