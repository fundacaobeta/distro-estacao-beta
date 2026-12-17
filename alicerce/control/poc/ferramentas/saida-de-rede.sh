#!/bin/sh
# T3, estatísticas de uso e vulnerabilidades: prova o que o servidor Fleet tenta mandar para fora e o que nenhuma configuração deixa sair (ESTUDO.md §16.5).
# Sobe um Fleet NOVO (MySQL em tmpfs, Valkey, banco vazio, sem os hosts da PoC) numa rede Docker --internal (sem rota para fora) com
# HTTP_PROXY/HTTPS_PROXY apontando para um proxy que só registra e recusa (ferramentas/proxy-registro.py). Toda tentativa de saída
# de um cliente que respeita o proxy (o Go respeita) vira uma linha TENTATIVA no log do proxy. O resto falha na rede interna.
# Uso: saida-de-rede.sh MODO [MINUTOS]     (MINUTOS padrão 4; o ciclo das duas tarefas é de 1 h: o script recua o relógio delas em cron_stats e reinicia o Fleet para que rodem já)
#   controle   padrão do Fleet Free: nada desligado.
#   config     só configuração: enable_analytics=false pela API e FLEET_VULNERABILITIES_DISABLE_SCHEDULE=true.
#   patch      como "config", com o binário da Beta que respeita enable_analytics também no Free (BETA_FLEET_BIN=caminho do binário).
#   dados      como "patch", mas sem desligar a agenda de vulnerabilidades: só FLEET_VULNERABILITIES_DISABLE_DATA_SYNC=true (sem baixar nada).
# BETA_SAIDA_SUFIXO=x repete o modo com contêineres novos (beta-control-int-MODO-x-*). Cria beta-control-int (rede) e beta-control-int-MODO-{mysql,valkey,proxy,fleet}; NÃO apaga nada (para tudo no fim, com docker stop).
# Grava resultados/saida-de-rede-MODO.txt. Senhas geradas na hora, só na memória deste processo.
set -eu
cd "$(dirname "$0")/.."
modo=${1:?uso: saida-de-rede.sh controle|config|patch|dados [min]}; min=${2:-4}
case $modo in controle|config|patch|dados) ;; *) echo "modo inválido: $modo" >&2; exit 2;; esac
bin=${BETA_FLEET_BIN:-segredos/fleet-noee-full-linux-arm64}
[ -f "$bin" ] || { echo "binário ausente: $bin" >&2; exit 2; }
SUF=${BETA_SAIDA_SUFIXO:+-$BETA_SAIDA_SUFIXO}   # outra rodada do mesmo modo (os contêineres antigos não são apagados)
P=beta-control-int-$modo$SUF; REDE=beta-control-int
for c in mysql valkey proxy fleet; do docker inspect $P-$c >/dev/null 2>&1 && { echo "contêiner $P-$c já existe: use outro modo ou renomeie" >&2; exit 2; }; done
docker network inspect $REDE >/dev/null 2>&1 || docker network create --internal $REDE >/dev/null
sen=$(openssl rand -hex 12); adm=$(openssl rand -hex 10)Aa1!
out=resultados/saida-de-rede-$modo$SUF.txt
curl_i() { docker run --rm --network $REDE curlimages/curl:latest -sS -m 15 "$@"; }

docker run -d --name $P-mysql --network $REDE --tmpfs /var/lib/mysql -e MYSQL_ROOT_PASSWORD=$sen -e MYSQL_DATABASE=fleet \
  mysql:8.0 --innodb-buffer-pool-size=128M >/dev/null
docker run -d --name $P-valkey --network $REDE valkey/valkey:8.1.13-alpine3.25 >/dev/null
docker run -d --name $P-proxy --network $REDE -v "$PWD/ferramentas/proxy-registro.py:/p.py:ro" python:3.13-alpine python /p.py 3128 >/dev/null
until docker exec -e MYSQL_PWD=$sen $P-mysql mysqladmin ping -h 127.0.0.1 -uroot >/dev/null 2>&1; do sleep 2; done; sleep 5
env_fleet="-e FLEET_MYSQL_ADDRESS=$P-mysql:3306 -e FLEET_MYSQL_DATABASE=fleet -e FLEET_MYSQL_USERNAME=root -e FLEET_MYSQL_PASSWORD=$sen \
  -e FLEET_REDIS_ADDRESS=$P-valkey:6379 -e FLEET_SERVER_ADDRESS=0.0.0.0:8080 -e FLEET_SERVER_TLS=false -e FLEET_LOGGING_JSON=true \
  -e HTTP_PROXY=http://$P-proxy:3128 -e HTTPS_PROXY=http://$P-proxy:3128 -e NO_PROXY=$P-mysql,$P-valkey,localhost,127.0.0.1"
case $modo in config|patch) env_fleet="$env_fleet -e FLEET_VULNERABILITIES_DISABLE_SCHEDULE=true";; dados) env_fleet="$env_fleet -e FLEET_VULNERABILITIES_DISABLE_DATA_SYNC=true";; esac
# shellcheck disable=SC2086
docker run --rm --network $REDE -v "$PWD/$bin:/usr/bin/fleet:ro" $env_fleet debian:13 /usr/bin/fleet prepare db --no-prompt >/dev/null 2>&1
# shellcheck disable=SC2086
docker run -d --name $P-fleet --network $REDE -v "$PWD/$bin:/usr/bin/fleet:ro" $env_fleet debian:13 /usr/bin/fleet serve >/dev/null
F=http://$P-fleet:8080
until curl_i -o /dev/null -f $F/healthz 2>/dev/null; do sleep 2; done
t0=$(date -u +%H:%M:%S)
curl_i -o /dev/null -X POST $F/api/v1/setup -H 'Content-Type: application/json' \
  -d "{\"admin\":{\"admin\":true,\"email\":\"lab@beta.invalid\",\"name\":\"lab\",\"password\":\"$adm\",\"password_confirmation\":\"$adm\"},\"org_info\":{\"org_name\":\"lab\"},\"server_url\":\"$F\"}"
tok=$(curl_i -X POST $F/api/v1/fleet/login -H 'Content-Type: application/json' -d "{\"email\":\"lab@beta.invalid\",\"password\":\"$adm\"}" | tr -d ' \n' | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
[ -n "$tok" ] || { echo "login falhou" >&2; exit 1; }
inicial=$(curl_i $F/api/latest/fleet/config -H "Authorization: Bearer $tok" | tr -d ' \n' | sed -n 's/.*"enable_analytics":\([a-z]*\).*/\1/p')
ok_patch=sim
case $modo in config|patch|dados)
  curl_i -o /dev/null -X PATCH $F/api/latest/fleet/config -H "Authorization: Bearer $tok" -H 'Content-Type: application/json' -d '{"server_settings":{"enable_analytics":false}}' || ok_patch=nao;;
esac
echo "PATCH enable_analytics aplicado: $ok_patch"
depois=$(curl_i $F/api/latest/fleet/config -H "Authorization: Bearer $tok" | tr -d ' \n' | sed -n 's/.*"enable_analytics":\([a-z]*\).*/\1/p')
# As duas agendas (usage_statistics e vulnerabilities) esperam 1 h antes da primeira rodada ("wait remaining interval 59m49s" no log).
# Para ver a tentativa em minutos, dispara as duas pela API (POST /fleet/trigger?name=...), que roda a mesma tarefa da agenda.
# Com a agenda desligada (vulnerabilities.disable_schedule) o disparo falha e não há o que observar.
disparos=
for nome in usage_statistics vulnerabilities; do
  r=$(curl_i -o /dev/null -w '%{http_code}' -X POST "$F/api/latest/fleet/trigger?name=$nome" -H "Authorization: Bearer $tok" || true)
  disparos="$disparos${disparos:+
}disparo $nome: HTTP $r"
done
sleep 20
# teste da rede: de dentro da rede interna, nada chega à internet
rede_ext=$(docker run --rm --network $REDE curlimages/curl:latest -sS -m 8 -o /dev/null -w '%{http_code}' https://fleetdm.com/ 2>&1 | tail -1)
sleep $((min * 60))
{
  echo "SAÍDA DE REDE [$modo]: Fleet $(basename "$bin") (sha256 $(shasum -a 256 "$bin" | cut -c1-12)…) numa rede Docker --internal, banco novo, $min min de observação a partir de $t0 UTC."
  echo "enable_analytics na API: antes do PATCH=$inicial; depois de PATCH enable_analytics=false (modo $modo)=$depois."
  echo "Rede interna: curl https://fleetdm.com/ de dentro da rede: $rede_ext (esperado: erro de resolução, sem código HTTP)."
  printf '%b\n' "$disparos"
  echo "Tentativas de saída registradas pelo proxy (cada uma foi recusada; nada saiu):"
  docker logs $P-proxy 2>&1 | grep '^TENTATIVA' | sed 's/^TENTATIVA [0-9:]* //' | sort | uniq -c | sed 's/^/  /' || true
  [ "$(docker logs $P-proxy 2>&1 | grep -c '^TENTATIVA')" -gt 0 ] || echo "  nenhuma"
  echo "Linhas do log do Fleet que citam fleetdm.com, github.com, nvd.nist, cisa.gov ou 'dial tcp'/'no such host':"
  docker logs $P-fleet 2>&1 | grep -E 'fleetdm.com|github.com|nvd.nist|cisa.gov|no such host|dial tcp' | grep -v 'NO_PROXY' | cut -c1-260 | sed 's/^/  /' || true
  docker logs $P-fleet 2>&1 | grep -qE 'fleetdm.com|github.com|nvd.nist|cisa.gov|no such host|dial tcp' || echo "  nenhuma"
  echo "Agendas de vulnerabilidades e de estatísticas no log do Fleet:"
  docker logs $P-fleet 2>&1 | grep -E '"cron":"(vulnerabilities|usage_statistics)"|vulnerabilities schedule disabled' | cut -c1-200 | sort | uniq -c | sort -rn | head -6 | sed 's/^/  /' || true
} > $out
docker stop $P-fleet $P-proxy $P-valkey $P-mysql >/dev/null
cat $out
