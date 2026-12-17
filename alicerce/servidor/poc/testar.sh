#!/bin/sh
# Testes curtos da PoC do servidor de aplicação (Dokploy núcleo). Sem rede e sem Docker por padrão.
# BETA_COM_DOCKER=1 também confere o laboratório em pé (subir.sh, git-lab.sh, s3-lab.sh e o roteiro da ESTUDO.md já rodados).
set -eu
cd "$(dirname "$0")"
falhas=0
ok()   { echo "ok   $1"; }
erro() { echo "ERRO $1"; falhas=$((falhas+1)); }

# Sintaxe dos scripts sh e do Python
for s in testar.sh subir.sh git-lab.sh s3-lab.sh medir.sh medir-cenarios.sh restaurar-banco.sh esperar-deploy.sh nucleo/aplicar-nucleo.sh nucleo/construir-nucleo.sh; do
  sh -n "$s" && ok "sintaxe $s" || erro "sintaxe $s"
done
for py in dok.py oidc-teste.py oidc-dentro.py; do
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

# Custo zero: Redis 7.4+ (RSALv2/SSPL) e MinIO não entram no laboratório
if grep -v '^[[:space:]]*#' subir.sh git-lab.sh s3-lab.sh | grep -Eqi 'redis:|minio/|elastic'; then erro "imagem fora da política no laboratório"; else ok "laboratório sem Redis 7.4+, MinIO ou Elastic"; fi
# Sem segredo no diretório
if grep -rIEn '(password|secret|api[_-]?key)[[:space:]]*[:=][[:space:]]*["'"'"'][A-Za-z0-9]{16,}' . >/dev/null 2>&1; then erro "possível segredo literal"; else ok "sem segredo literal"; fi
# Caminho absoluto de máquina só pode aparecer em /tmp/beta-dokploy (área de trabalho do laboratório)
if grep -rIn --exclude=testar.sh '/Users/' . >/dev/null 2>&1; then erro "caminho de usuário no código"; else ok "sem caminho de usuário"; fi

if [ "${BETA_COM_DOCKER:-}" = 1 ]; then
  dk() { docker exec beta-dokploy-dind docker "$@"; }
  IMG=${BETA_DOKPLOY_IMG:-beta-dokploy-nucleo:v0.31.12}
  # CA1/R1: varredura da imagem
  if BETA_DOKPLOY_SO_VARRER=1 sh nucleo/construir-nucleo.sh "${IMG#*:}" >/dev/null 2>&1; then ok "imagem $IMG sem /proprietary"; else erro "varredura da imagem $IMG"; fi
  # Laboratório
  n=$(dk service ls --format '{{.Replicas}}' 2>/dev/null | grep -c '^1/1$' || true)
  [ "$n" -ge 3 ] && ok "serviços do Swarm em 1/1 ($n)" || erro "serviços do Swarm ($n em 1/1)"
  out=$(curl -s -H 'Host: app.beta.test' http://127.0.0.1:18080/ || true)
  case "$out" in app-exemplo\ versao=*) ok "app de exemplo responde pelo Traefik: $out";; *) erro "app não respondeu: $out";; esac
  r=$(sh restaurar-banco.sh 2>/dev/null | tail -1 || true)
  case "$r" in "1000 linhas"*) ok "backup no S3 local restaura: $r";; *) erro "restauração do backup: $r";; esac
fi

[ "$falhas" -eq 0 ] && echo "TUDO OK" || { echo "$falhas falha(s)"; exit 1; }
