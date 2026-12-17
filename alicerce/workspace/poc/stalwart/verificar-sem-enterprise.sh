#!/bin/sh
# R2 (spec servidores/beta-workspace): o Stalwart só roda com funções da edição aberta.
# O binário NÃO recusa por configuração o objeto `Tenant` (multi-tenancy, Enterprise): o `stalwart-cli` o cria sem chave
# de licença e não existe ajuste que o bloqueie (ESTUDO, seção 2). Por isso a verificação é nossa e FALHA se houver:
#   1. algum objeto `Tenant`;
#   2. domínio ou conta ligados a um tenant (`memberTenantId`);
#   3. chave de licença ou chave de API da Enterprise (`Enterprise`).
# Dois modos:
#   estático (sem rede): sh stalwart/verificar-sem-enterprise.sh --plano ARQUIVO.ndjson  -> examina o plano declarativo
#   ao vivo (API de gestão, modo de recuperação): STALWART_URL e STALWART_ADMIN_SENHA no ambiente, `. lib/rede.sh` carregado.
set -eu
rc=0
falha() { echo "FALHA $1"; rc=1; }

if [ "${1:-}" = "--plano" ]; then
  # o plano é o que o renderizador gera: nada de Tenant, de memberTenantId nem de licença
  if grep -n -i -E '"object" *: *"(Tenant|Enterprise)"|memberTenantId|licenseKey|"apiKey"' "$2" >/dev/null; then
    falha "plano $2 usa Tenant, memberTenantId ou chave Enterprise: $(grep -n -i -E '"object" *: *"(Tenant|Enterprise)"|memberTenantId|licenseKey|"apiKey"' "$2" | cut -c1-120 | tr '\n' ' ')"
  else echo "OK    plano $2 sem Tenant, sem domínio de tenant e sem chave Enterprise"; fi
  exit $rc
fi

. "$(dirname "$0")/../lib/rede.sh"
n=$(sc query Tenant --json | grep -c . || true)
[ "$n" -eq 0 ] && echo "OK    nenhum objeto Tenant" || falha "$n objeto(s) Tenant: $(sc query Tenant --json | python3 -c "import sys,json; print(', '.join(json.loads(l)['name'] for l in sys.stdin if l.strip()))")"
for obj in Domain Account; do
  campo=$([ "$obj" = Domain ] && echo name || echo emailAddress)
  lig=$(sc query "$obj" --fields "$campo,memberTenantId" --json | python3 -c "
import sys,json
print(', '.join(str(json.loads(l).get('$campo')) for l in sys.stdin if l.strip() and json.loads(l).get('memberTenantId')))")
  [ -z "$lig" ] && echo "OK    nenhum $obj ligado a tenant" || falha "$obj ligado a tenant: $lig"
done
if sc get Enterprise --json | python3 -c "
import sys,json
d=json.load(sys.stdin)
sys.exit(0 if all(d.get(k,{}).get('@type')=='None' for k in ('licenseKey','apiKey')) else 1)"; then
  echo "OK    sem chave de licença nem de API da Enterprise"
else falha "Enterprise com licenseKey ou apiKey"; fi
exit $rc
