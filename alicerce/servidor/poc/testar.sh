#!/bin/sh
# Testes curtos da PoC do servidor de aplicação (Dokploy núcleo). Sem rede e sem Docker por padrão.
# BETA_COM_DOCKER=1 também confere o laboratório em pé (subir.sh, git-lab.sh, s3-lab.sh e o roteiro da ESTUDO.md já rodados).
set -eu
cd "$(dirname "$0")"
falhas=0
ok()   { echo "ok   $1"; }
erro() { echo "ERRO $1"; falhas=$((falhas+1)); }

# Sintaxe dos scripts sh e do Python
for s in testar.sh subir.sh git-lab.sh s3-lab.sh medir.sh medir-cenarios.sh restaurar-banco.sh esperar-deploy.sh proxy-subir.sh proxy-testar.sh proxy-medir.sh aplicar-modulo.sh api-dentro.sh nucleo/aplicar-nucleo.sh nucleo/construir-nucleo.sh nucleo/neutralizar-saidas.sh; do
  sh -n "$s" && ok "sintaxe $s" || erro "sintaxe $s"
done
for py in dok.py oidc-teste.py oidc-dentro.py proxy-teste.py proxy-carga.py; do
  python3 -c 'import ast,sys;ast.parse(open(sys.argv[1]).read())' "$py" && ok "sintaxe $py" || erro "sintaxe $py"
done

# T1/R1: os stubs não podem trazer código nem pasta "proprietary"
if find nucleo/stubs -ipath '*proprietary*' | grep -q .; then erro "stubs têm caminho proprietary"; else ok "stubs sem caminho proprietary"; fi
if grep -rIl 'proprietary' nucleo/stubs >/dev/null 2>&1; then erro "stubs citam proprietary"; else ok "stubs sem a palavra proprietary"; fi

# O aplicador reaponta os três caminhos e cada stub tem o arquivo que o root.ts e os imports esperam
for d in services/beta-nucleo routers/beta-nucleo components/beta-nucleo; do
  grep -q "$d" nucleo/aplicar-nucleo.sh && ok "aplicar-nucleo reaponta $d" || erro "aplicar-nucleo sem $d"
done
for f in audit-log cloud-server custom-role forward-auth license-key scim sso whitelabeling; do
  [ -f "nucleo/stubs/apps/dokploy/server/api/routers/beta-nucleo/$f.ts" ] && ok "stub de rota $f" || erro "falta stub de rota $f"
done
for f in audit-log forward-auth license-key sso whitelabeling; do
  [ -f "nucleo/stubs/packages/server/src/services/beta-nucleo/$f.ts" ] && ok "stub de serviço $f" || erro "falta stub de serviço $f"
done
# Nenhum stub consulta licença: a função de licença só devolve false
grep -q 'hasValidLicense = async (_organizationId: string) => false' nucleo/stubs/packages/server/src/services/beta-nucleo/license-key.ts \
  && ok "hasValidLicense sempre falso" || erro "hasValidLicense alterada"

# T31: o aplicador chama a neutralização, e ela cobre a troca de imagem, a checagem de versão, o monitoramento, a licença e o PostHog
grep -q 'neutralizar-saidas.sh' nucleo/aplicar-nucleo.sh && ok "aplicar-nucleo chama neutralizar-saidas" || erro "aplicar-nucleo sem neutralizar-saidas"
for t in 'updateServer: adminProcedure' 'void version;' 'return DEFAULT_UPDATE_DATA;' 'BETA_IMAGEM_MONITORAMENTO' 'licencas.invalid' 'telemetria.invalid' 'pipeline da Beta'; do
  grep -qF -- "$t" nucleo/neutralizar-saidas.sh && ok "neutralizar-saidas cobre: $t" || erro "neutralizar-saidas sem: $t"
done
# a varredura da imagem reprova se a imagem oficial ou um serviço da Dokploy Inc. voltar a ser executável
for t in 'dokploy/dokploy:' 'hub.docker.com/v2/repositories/dokploy' 'licenses-api.dokploy.com' 'dokploy/monitoring:' 'us.i.posthog.com'; do
  grep -qF -- "$t" nucleo/construir-nucleo.sh && ok "varredura procura $t" || erro "varredura sem $t"
done
# nenhum stub nem script do núcleo troca a imagem do painel
if grep -v '^[[:space:]]*#' nucleo/stubs -r | grep -q 'dokploy/dokploy'; then erro "stub com dokploy/dokploy"; else ok "stubs sem dokploy/dokploy"; fi

# Custo zero: Redis 7.4+ (RSALv2/SSPL) e MinIO não entram no laboratório
if grep -v '^[[:space:]]*#' subir.sh git-lab.sh s3-lab.sh | grep -Eqi 'redis:|minio/|elastic'; then erro "imagem fora da política no laboratório"; else ok "laboratório sem Redis 7.4+, MinIO ou Elastic"; fi
# oauth2-proxy (ADR dokploy-nucleo-compilado-pela-beta): só o grupo beta-ti, PKCE e segredo fora dos argumentos
grep -q -- '--allowed-group=beta-ti' proxy-subir.sh && grep -q -- '--code-challenge-method=S256' proxy-subir.sh \
  && ok "proxy com grupo beta-ti e PKCE S256" || erro "proxy sem allowed-group ou PKCE"
grep -q 'OAUTH2_PROXY_CLIENT_SECRET' proxy-subir.sh && ok "segredo do cliente por variável de ambiente" || erro "segredo do cliente"
# Os laboratórios não removem nada (regra de exclusão): nenhum rm, prune ou destroy nos scripts
if grep -v '^[[:space:]]*#' proxy-*.sh aplicar-modulo.sh | grep -Eq 'docker( exec [a-z0-9-]+ docker)? (rm|rmi|system prune|volume rm)|[[:space:]]dx rm|destroy'; then erro "script remove recursos"; else ok "scripts do proxy e do módulo sem remoção"; fi
# O módulo aplicacao: sem Redis, com registry e proxy
m=../../infra/modulos/aplicacao
if grep -v '^[[:space:]]*#' "$m"/main.tf "$m"/variables.tf | grep -qi 'redis:'; then erro "módulo aplicacao ainda usa Redis"; else ok "módulo aplicacao sem Redis"; fi
grep -q 'docker_container" "registry"' "$m/main.tf" && grep -q 'docker_container" "proxy"' "$m/main.tf" \
  && ok "módulo aplicacao com registry e oauth2-proxy" || erro "módulo aplicacao sem registry ou proxy"

# Sem segredo no diretório
if grep -rIEn '(password|secret|api[_-]?key)[[:space:]]*[:=][[:space:]]*["'"'"'][A-Za-z0-9]{16,}' . >/dev/null 2>&1; then erro "possível segredo literal"; else ok "sem segredo literal"; fi
# Caminho absoluto de máquina só pode aparecer em /tmp/beta-dokploy (área de trabalho do laboratório)
if grep -rIn --exclude=testar.sh '/Users/' . >/dev/null 2>&1; then erro "caminho de usuário no código"; else ok "sem caminho de usuário"; fi

if [ "${BETA_COM_DOCKER:-}" = 1 ]; then
  dk() { docker exec beta-dokploy-dind docker "$@"; }
  IMG=${BETA_DOKPLOY_IMG:-beta-dokploy-nucleo:v0.31.12}
  # CA1/R1: varredura da imagem
  if BETA_DOKPLOY_SO_VARRER=1 sh nucleo/construir-nucleo.sh "${IMG#*:}" >/dev/null 2>&1; then ok "imagem $IMG sem /proprietary"; else erro "varredura da imagem $IMG"; fi
  # T31: no laboratório do módulo (beta-dokploy-dind-tofu), a rota de atualização recusa e a imagem do serviço não muda
  if docker ps --format '{{.Names}}' | grep -qx beta-dokploy-dind-tofu && [ -f "${BETA_DOKPLOY_ESTADO:-/tmp/beta-dokploy/estado}/api.key.t31" ]; then
    ant=$(docker exec beta-dokploy-dind-tofu docker service inspect dokploy --format '{{.Spec.TaskTemplate.ContainerSpec.Image}}')
    out=$(sh api-dentro.sh m settings.updateServer 2>&1 || true); sleep 5
    dep=$(docker exec beta-dokploy-dind-tofu docker service inspect dokploy --format '{{.Spec.TaskTemplate.ContainerSpec.Image}}')
    case "$out" in *"pipeline da Beta"*"HTTP 403"*) ok "updateServer recusa com a mensagem da Beta";; *) erro "updateServer não recusou: $out";; esac
    [ "$ant" = "$dep" ] && case "$dep" in dokploy/dokploy*) erro "imagem do painel virou a oficial";; *) ok "imagem do painel não mudou";; esac || erro "imagem do painel mudou: $ant -> $dep"
  else
    echo "pulado: T31 no laboratório (dind-tofu parado ou chave api.key.t31 ausente)"
  fi
  # Laboratório
  n=$(dk service ls --format '{{.Replicas}}' 2>/dev/null | grep -c '^1/1$' || true)
  [ "$n" -ge 3 ] && ok "serviços do Swarm em 1/1 ($n)" || erro "serviços do Swarm ($n em 1/1)"
  out=$(curl -s -H 'Host: app.beta.test' http://127.0.0.1:18080/ || true)
  case "$out" in app-exemplo\ versao=*) ok "app de exemplo responde pelo Traefik: $out";; *) erro "app não respondeu: $out";; esac
  r=$(sh restaurar-banco.sh 2>/dev/null | tail -1 || true)
  case "$r" in "1000 linhas"*) ok "backup no S3 local restaura: $r";; *) erro "restauração do backup: $r";; esac
fi

[ "$falhas" -eq 0 ] && echo "TUDO OK" || { echo "$falhas falha(s)"; exit 1; }
