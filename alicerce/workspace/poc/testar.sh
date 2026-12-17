#!/bin/sh
# Testes do laboratório do Workspace. Por padrão: estáticos, sem rede e sem Docker.
# BETA_COM_DOCKER=1: sobe Keycloak, Stalwart, Nextcloud e Jitsi em contêiner arm64 e roda as provas (precisa de rede, ~8 GB de disco e ~2,5 GB de RAM).
set -eu
cd "$(dirname "$0")"
falhas=0
ok()   { echo "OK    $1"; }
erro() { echo "FALHA $1"; falhas=$((falhas+1)); }

# 1. Sintaxe dos scripts
for f in testar.sh lib/*.sh nextcloud/*.sh jitsi/*.sh stalwart/*.sh clamav/entrypoint.sh; do
  sh -n "$f" 2>/dev/null && ok "sintaxe sh: $f" || erro "sintaxe sh: $f"
done
for f in lib/*.py; do
  python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "$f" 2>/dev/null && ok "sintaxe python: $f" || erro "sintaxe python: $f"
done

# 2. O plano do Stalwart é NDJSON válido depois de preencher os marcadores
n=$(sed -e 's/@MAIL_DOMAIN@/teste.beta.test/g' -e 's/@REALM@/beta-x/g' stalwart/plano.ndjson.in | python3 -c "
import sys,json
n=0
for l in sys.stdin:
    if l.strip(): json.loads(l); n+=1
print(n)") && ok "stalwart/plano.ndjson.in: $n operações JSON válidas" || erro "stalwart/plano.ndjson.in inválido"
python3 -c "import json; json.load(open('stalwart/config.json'))" && ok "stalwart/config.json válido" || erro "stalwart/config.json"

# 3. preparar-realm.py com um realm sintético (o que o renderizador gera: redirect do user_oidc, brute force ligado).
# Mantém Nextcloud sem editar o redirect, tira LDAP e provedores externos, cria Stalwart, ArtCraft e Jitsi (adaptador OIDC, só beta-gestor)
tmp=$(mktemp -d)
python3 - "$tmp/in.json" "$tmp/ruim.json" <<'PY'
import json,sys
def realm(redirect):
    return {"realm":"beta-x","bruteForceProtected":True,"failureFactor":5,"components":{"x":[1]},"identityProviders":[{"alias":"govbr"}],"identityProviderMappers":[1],
      "groups":[{"name":"beta-servidor"},{"name":"beta-gestor"}],
      "clients":[{"clientId":"app-nextcloud","rootUrl":"https://nextcloud.teste.beta.test","attributes":{},"redirectUris":[redirect],"webOrigins":[]},{"clientId":"app-glpi"}]}
json.dump(realm("https://nextcloud.teste.beta.test/apps/user_oidc/code"), open(sys.argv[1],"w"))
json.dump(realm("https://nextcloud.teste.beta.test/oauth2/callback"), open(sys.argv[2],"w"))
PY
BETA_CLIENTE_APP_NEXTCLOUD_SECRET=x BETA_LAB_SENHA_USUARIOS=y python3 lib/preparar-realm.py "$tmp/in.json" "$tmp/out.json" >/dev/null
python3 - "$tmp/out.json" <<'PY' && ok "preparar-realm.py: clientes, sem LDAP nem provedores externos, usuários de teste, fluxo do Jitsi" || erro "preparar-realm.py"
import json,sys
r=json.load(open(sys.argv[1]))
ids=[c["clientId"] for c in r["clients"]]
assert ids==["app-nextcloud","app-stalwart","app-artcraft","app-jitsi"], ids
assert "components" not in r and r["identityProviders"]==[]
assert r["bruteForceProtected"] is True and r["failureFactor"]==5     # bloqueio por conta é do Keycloak (decisão 2)
assert [u["username"] for u in r["users"]]==["ana","bruno","carla"]
j=[c for c in r["clients"] if c["clientId"]=="app-jitsi"][0]
assert not j["directAccessGrantsEnabled"] and j["redirectUris"]==["https://jitsi.teste.beta.test/oidc/tokenize"]
assert not any(m["name"] in ("jitsi-room","jitsi-sub") for m in j.get("protocolMappers",[])), "room fixo (room=*) não pode voltar"
fl={f["alias"]:f for f in r["authenticationFlows"]}
assert j["authenticationFlowBindingOverrides"]["browser"]==fl["beta-jitsi-grupo"]["id"]
cfg={c["alias"]:c["config"] for c in r["authenticatorConfig"]}
assert cfg["beta-jitsi-condicao"]=={"condUserRole":"beta-gestor","negate":"true"}
assert [g for g in r["groups"] if g["name"]=="beta-gestor"][0]["realmRoles"]==["beta-gestor"]
assert all("secret" not in c or c["clientId"]=="app-nextcloud" for c in r["clients"])
PY
# o redirect do Nextcloud não pode ser corrigido à mão: com o redirect antigo (/oauth2/callback) o script tem de falhar
if BETA_CLIENTE_APP_NEXTCLOUD_SECRET=x BETA_LAB_SENHA_USUARIOS=y python3 lib/preparar-realm.py "$tmp/ruim.json" "$tmp/out2.json" >/dev/null 2>&1; then
  erro "preparar-realm.py aceitou o redirect /oauth2/callback do Nextcloud"; else ok "preparar-realm.py recusa realm renderizado com o redirect antigo do Nextcloud"; fi

# R2 (Stalwart): o binário aceita Tenant sem licença; a checagem nossa tem de passar no plano e falhar com Tenant
sed -e 's/@MAIL_DOMAIN@/teste.beta.test/g' -e 's/@REALM@/beta-x/g' stalwart/plano.ndjson.in > "$tmp/plano.ndjson"
sh stalwart/verificar-sem-enterprise.sh --plano "$tmp/plano.ndjson" >/dev/null && ok "R2: plano do Stalwart sem Tenant nem chave Enterprise" || erro "R2: plano do Stalwart"
echo '{"@type":"upsert","object":"Tenant","matchOn":["name"],"value":{"t":{"name":"x"}}}' >> "$tmp/plano.ndjson"
sh stalwart/verificar-sem-enterprise.sh --plano "$tmp/plano.ndjson" >/dev/null && erro "R2: a checagem não pegou um Tenant no plano" || ok "R2: a checagem falha quando o plano cria um Tenant"
rm -rf "$tmp"

# Decisões 1 a 3, no que dá para provar sem Docker
grep -q 'for a in text office' nextcloud/configurar.sh && ok "nextcloud/configurar.sh desabilita o app text (decisão 1)" || erro "configurar.sh não desabilita o app text"
grep -q 'bruteForce whitelist_0' nextcloud/configurar.sh && ok "nextcloud/configurar.sh põe a faixa de NAT na exceção de força bruta (decisão 2)" || erro "configurar.sh sem whitelist de força bruta"
if grep -E -q 'room.*\*|JWT_ACCEPTED_ISSUERS|cache_keys_url' compose.yaml jitsi/jitsi.env; then erro "Jitsi: sobrou configuração do caminho antigo (room=*, JWKS direto)"; else ok "Jitsi: sem room=* nem JWKS direto no compose"; fi
grep -q 'ENABLE_GUESTS=0' jitsi/jitsi.env && grep -q 'jitsi-oidc-adapter@sha256:' compose.yaml && ok "Jitsi: sem convidados e adaptador OIDC fixado por digest (decisão 3)" || erro "Jitsi: convidados ou adaptador sem digest"

# 4. Nenhum editor online, nenhum componente pago, nenhum segredo, nenhum caminho absoluto (CA2, R5)
proib='collabora|onlyoffice|richdocuments|libreoffice|euro.office'
if grep -r -i -E -l "$proib" compose.yaml clamav jitsi/jitsi.env proxy stalwart lib nextcloud/configurar.sh 2>/dev/null | grep -q .; then
  erro "componente de edição online citado fora da lista de bloqueio: $(grep -r -i -E -l "$proib" compose.yaml clamav jitsi/jitsi.env proxy stalwart lib nextcloud/configurar.sh | tr '\n' ' ')"
else ok "nenhum editor online em compose, scripts e configuração"; fi
if grep -r -n -E '/Users/|/home/[a-z]' compose.yaml clamav jitsi lib nextcloud proxy stalwart README.md ESTUDO.md 2>/dev/null | grep -q .; then erro "caminho absoluto de máquina"; else ok "caminhos relativos"; fi
grep -q '^.env$' .gitignore && grep -q '^estado/$' .gitignore && ok ".env e estado/ fora do Git" || erro ".gitignore"
if [ -f .env ] && grep -r -F -f "$(pwd)/.env" -l resultados README.md ESTUDO.md >/dev/null 2>&1; then erro "valor do .env vazou para resultados ou docs"; else ok "segredos do .env não aparecem em resultados nem docs"; fi
if grep -q 'latest' compose.yaml; then echo "AVISO imagem com tag latest (stalwart): fixar por digest no empacotamento (ESTUDO, seção 9)"; fi

# 5. Provas em contêiner (opcional)
if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  mkdir -p resultados
  sh lib/fase-base.sh && ok "fase base (Keycloak com o realm importado)" || erro "fase base"
  docker build -q -t beta-workspace-clamav:1 clamav >/dev/null && ok "imagem do ClamAV (arm64) construída" || erro "build clamav"
  sh lib/fase-email.sh >/dev/null && ! grep -q '^FALHA' resultados/stalwart.txt && ok "fase e-mail: $(grep -c '^OK' resultados/stalwart.txt) verificações OK" || erro "fase e-mail (resultados/stalwart.txt)"
  sh lib/fase-arquivos.sh >/dev/null && ! grep -q '^FALHA' resultados/nextcloud.txt && ok "fase arquivos: $(grep -c '^OK' resultados/nextcloud.txt) verificações OK" || erro "fase arquivos (resultados/nextcloud.txt)"
  [ -s resultados/nat.txt ] && ! grep -q '^FALHA' resultados/nat.txt && ok "força bruta atrás de NAT: $(grep -c '^OK' resultados/nat.txt) verificações OK" || erro "força bruta atrás de NAT (resultados/nat.txt)"
  ! grep -q '^FALHA' resultados/nextcloud-apps.txt && ok "Nextcloud sem editor no navegador (inclui text e office)" || erro "apps do Nextcloud (resultados/nextcloud-apps.txt)"
  [ -s resultados/stalwart-enterprise.txt ] && ! grep -q '^FALHA' resultados/stalwart-enterprise.txt && ok "R2: Stalwart sem Tenant, domínio de tenant nem chave Enterprise" || erro "R2 (resultados/stalwart-enterprise.txt)"
  sh lib/fase-video.sh >/dev/null && [ -s resultados/jitsi.txt ] && ! grep -q '^FALHA' resultados/jitsi.txt && ok "fase vídeo: $(grep -c '^OK' resultados/jitsi.txt) verificações OK" || erro "fase vídeo (resultados/jitsi.txt)"
else
  echo "(provas em contêiner puladas; use BETA_COM_DOCKER=1)"
fi
[ $falhas -eq 0 ] && echo "testar.sh: tudo certo" || { echo "testar.sh: $falhas falha(s)"; exit 1; }
