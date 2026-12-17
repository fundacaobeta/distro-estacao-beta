#!/bin/sh
# Testes do laboratório do Workspace. Por padrão: estáticos, sem rede e sem Docker.
# BETA_COM_DOCKER=1: sobe Keycloak, Stalwart, Nextcloud e Jitsi em contêiner arm64 e roda as provas (precisa de rede, ~8 GB de disco e ~2,5 GB de RAM).
set -eu
cd "$(dirname "$0")"
falhas=0
ok()   { echo "OK    $1"; }
erro() { echo "FALHA $1"; falhas=$((falhas+1)); }

# 1. Sintaxe dos scripts
for f in testar.sh lib/*.sh nextcloud/*.sh jitsi/*.sh clamav/entrypoint.sh; do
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

# 3. preparar-realm.py com um realm sintético: mantém Nextcloud, tira LDAP e provedores externos, cria Stalwart, ArtCraft e Jitsi
tmp=$(mktemp -d)
python3 - "$tmp/in.json" <<'PY'
import json,sys
json.dump({"realm":"beta-x","components":{"x":[1]},"identityProviders":[{"alias":"govbr"}],"identityProviderMappers":[1],
  "groups":[{"name":"beta-servidor"}],
  "clients":[{"clientId":"app-nextcloud","attributes":{},"redirectUris":[],"webOrigins":[]},{"clientId":"app-glpi"}]}, open(sys.argv[1],"w"))
PY
BETA_CLIENTE_APP_NEXTCLOUD_SECRET=x BETA_LAB_SENHA_USUARIOS=y python3 lib/preparar-realm.py "$tmp/in.json" "$tmp/out.json" >/dev/null
python3 - "$tmp/out.json" <<'PY' && ok "preparar-realm.py: clientes, sem LDAP nem provedores externos, usuários de teste" || erro "preparar-realm.py"
import json,sys
r=json.load(open(sys.argv[1]))
ids=[c["clientId"] for c in r["clients"]]
assert ids==["app-nextcloud","app-stalwart","app-artcraft","app-jitsi"], ids
assert "components" not in r and r["identityProviders"]==[]
assert [u["username"] for u in r["users"]]==["ana","bruno"]
j=[c for c in r["clients"] if c["clientId"]=="app-jitsi"][0]
assert {m["name"] for m in j["protocolMappers"]}>={"jitsi-sub","jitsi-room","aud-jitsi"}
assert all("secret" not in c or c["clientId"]=="app-nextcloud" for c in r["clients"])
PY
rm -rf "$tmp"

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
  sh lib/fase-video.sh >/dev/null && ! grep -q '^FALHA' resultados/jitsi.txt && ok "fase vídeo: $(grep -c '^OK' resultados/jitsi.txt) verificações OK" || erro "fase vídeo (resultados/jitsi.txt)"
else
  echo "(provas em contêiner puladas; use BETA_COM_DOCKER=1)"
fi
[ $falhas -eq 0 ] && echo "testar.sh: tudo certo" || { echo "testar.sh: $falhas falha(s)"; exit 1; }
