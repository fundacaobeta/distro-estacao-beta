#!/bin/bash
# Kerberos: KDC de teste (MIT krb5-kdc) + Apache com mod_auth_gssapi + curl --negotiate e
# Chromium headless com AuthServerAllowlist gerado pelo render.py real das politicas.
# Roda como root no conteiner beta-certificados-teste:debian13, com estacao/politicas em /politicas.
# NAO cobre: AD/UCS/Samba de verdade, SSSD, delegacao de credenciais, ticket de login grafico. [humano]
set -uo pipefail
POL="${POLITICAS_DIR:-/politicas}"; RAIZ="$POL/certificados"
T=$(mktemp -d); FALHAS=0
ok()    { echo "OK    $*"; }
falha() { echo "FALHA $*"; FALHAS=$((FALHAS+1)); }
espera(){ local d=$1; shift; if "$@" >"$T/saida" 2>&1; then ok "$d"; else falha "$d"; sed 's/^/        /' "$T/saida" | head -8; fi; }
nega()  { local d=$1; shift; if "$@" >"$T/saida" 2>&1; then falha "$d (deveria falhar)"; else ok "$d"; fi; }
trap 'pkill krb5kdc 2>/dev/null; apache2ctl stop >/dev/null 2>&1; rm -rf "$T"' EXIT

IP=127.0.0.1
# web e www sao o mesmo servidor (alias); a ordem dos nomes na linha define o nome canonico.
printf '127.0.0.1 kdc.beta.teste\n127.0.0.2 web.beta.teste www.beta.teste\n' >> /etc/hosts
sed -e 's/BETA.EXEMPLO.GOV.BR/BETA.TESTE/g' -e 's/beta.exemplo.gov.br/beta.teste/g' \
    -e 's/# kdc = kdc.beta.teste/kdc = kdc.beta.teste/' \
    -e 's/dns_lookup_kdc = true/dns_lookup_kdc = false/' "$RAIZ/kerberos/krb5.conf.exemplo" > /etc/krb5.conf
# sem SRV no teste: fixa o KDC
sed -i 's|BETA.TESTE = {|BETA.TESTE = {\n        kdc = kdc.beta.teste\n        admin_server = kdc.beta.teste|' /etc/krb5.conf
mkdir -p /etc/krb5kdc /var/lib/krb5kdc
cat > /etc/krb5kdc/kdc.conf <<'C'
[realms]
    BETA.TESTE = {
        database_name = /var/lib/krb5kdc/principal
        key_stash_file = /etc/krb5kdc/.k5.BETA.TESTE
        acl_file = /etc/krb5kdc/kadm5.acl
    }
C
kdb5_util create -s -r BETA.TESTE -P senha-mestra-de-teste >/dev/null 2>&1
kadmin.local -q "addprinc -pw senha-de-teste usuario" >/dev/null 2>&1
kadmin.local -q "addprinc -randkey HTTP/web.beta.teste" >/dev/null 2>&1
kadmin.local -q "ktadd -k /etc/apache2/http.keytab HTTP/web.beta.teste" >/dev/null 2>&1
chown www-data /etc/apache2/http.keytab; chmod 0600 /etc/apache2/http.keytab
krb5kdc; sleep 1
espera "KDC de teste responde e kinit entrega TGT" bash -c "echo senha-de-teste | kinit usuario@BETA.TESTE && klist | grep -q krbtgt/BETA.TESTE"

mkdir -p /var/www/k; echo "area restrita" > /var/www/k/index.html
cat > /etc/apache2/sites-available/k.conf <<'C'
Listen 8080
LogFormat "%u %>s %U" kerb
<VirtualHost *:8080>
  ServerName web.beta.teste
  ServerAlias www.beta.teste
  DocumentRoot /var/www/k
  CustomLog /var/log/apache2/kerb.log kerb
  <Location />
    AuthType GSSAPI
    AuthName "Beta teste"
    GssapiCredStore keytab:/etc/apache2/http.keytab
    GssapiUseSessions Off
    Require valid-user
  </Location>
</VirtualHost>
C
a2enmod auth_gssapi >/dev/null 2>&1; a2ensite k >/dev/null 2>&1; a2dissite 000-default >/dev/null 2>&1
apache2ctl start >/dev/null 2>&1; sleep 2

# --- curl --negotiate ---
kdestroy -A >/dev/null 2>&1
CODE=$(curl -s -o /dev/null -w '%{http_code}' --negotiate -u : http://web.beta.teste:8080/)
[ "$CODE" = 401 ] && ok "sem ticket: 401 (o servidor pede Negotiate)" || falha "sem ticket esperava 401, veio $CODE"
curl -sI http://web.beta.teste:8080/ | grep -qi "www-authenticate: negotiate" && ok "servidor anuncia WWW-Authenticate: Negotiate" || falha "sem Negotiate no cabecalho"
echo senha-de-teste | kinit usuario@BETA.TESTE
CODE=$(curl -s -o "$T/corpo" -w '%{http_code}' --negotiate -u : http://web.beta.teste:8080/)
[ "$CODE" = 200 ] && grep -q "area restrita" "$T/corpo" && ok "com ticket: curl --negotiate recebe 200" || falha "com ticket esperava 200, veio $CODE"
espera "ticket de servico emitido para o SPN HTTP/web.beta.teste" bash -c "klist | grep -q 'HTTP/web.beta.teste@BETA.TESTE'"
espera "o servidor viu o principal usuario@BETA.TESTE" bash -c "grep -q '^usuario@BETA.TESTE 200' /var/log/apache2/kerb.log"
CODE=$(curl -s -o /dev/null -w '%{http_code}' --negotiate -u : http://www.beta.teste:8080/)
[ "$CODE" = 401 ] && ok "controle de SPN: curl pede HTTP/www.beta.teste, que nao existe no KDC => 401" || falha "outro nome esperava 401, veio $CODE"

# --- Chromium com a politica real do render.py ---
python3 "$POL/chromium/render.py" --edicao comum --vars "$POL/chromium/exemplo.env" --saida "$T/render" >/dev/null 2>&1 || true
BETA_KERBEROS_AUTH_SERVERS='*.beta.teste' BETA_KERBEROS_DELEGACAO='web.beta.teste' \
  python3 "$POL/chromium/render.py" --edicao comum --vars "$POL/chromium/exemplo.env" --saida "$T/render" || falha "render.py falhou"
M=/etc/chromium/policies/managed; mkdir -p "$M"
jq '{AuthServerAllowlist,AuthNegotiateDelegateAllowlist}' "$T/render/managed/20-rede-e-privacidade.json" > "$M/90-teste-kerberos.json"
espera "render.py gera AuthServerAllowlist e AuthNegotiateDelegateAllowlist por tenant" jq -e '.AuthServerAllowlist=="*.beta.teste" and .AuthNegotiateDelegateAllowlist=="web.beta.teste"' "$M/90-teste-kerberos.json"
export KRB5CCNAME=$(klist | sed -n 's/^Ticket cache: //p')
CR="chromium --headless=new --no-sandbox --disable-gpu --user-data-dir=$T/cr --virtual-time-budget=6000 --dump-dom"
cr() { timeout 60 $CR "$1" 2>/dev/null; }
# Aquecimento: na primeira execucao com perfil novo, a primeira requisicao saiu sem Negotiate
# (net-log: ERR_UNSUPPORTED_AUTH_SCHEME), como se a politica de autenticacao ainda nao valesse.
# Nas execucoes seguintes com o mesmo perfil vale. Registrado em ESTUDO.md 3.4; [humano] confirmar em desktop.
cr http://web.beta.teste:8080/ >/dev/null
cr http://web.beta.teste:8080/ | grep -q "area restrita" \
  && ok "Chromium headless com AuthServerAllowlist: SSO Kerberos abre http://web.beta.teste" || falha "Chromium nao autenticou por Kerberos em web.beta.teste"
cr http://www.beta.teste:8080/ | grep -q "area restrita" \
  && ok "alias www: o Chromium canonicaliza para web.beta.teste (SPN HTTP/web) e autentica" || falha "alias www nao autenticou"
# DisableAuthNegotiateCnameLookup=true: o SPN passa a ser o nome digitado (HTTP/www), que nao existe.
jq '. + {DisableAuthNegotiateCnameLookup: true}' "$M/90-teste-kerberos.json" > "$T/k.json" && cp "$T/k.json" "$M/90-teste-kerberos.json"
cr http://www.beta.teste:8080/ | grep -q "area restrita" \
  && falha "com DisableAuthNegotiateCnameLookup o alias nao deveria autenticar" || ok "DisableAuthNegotiateCnameLookup=true: SPN vira HTTP/www (inexistente) e a autenticacao falha, como previsto"
echo '{}' > "$M/90-teste-kerberos.json"
cr http://web.beta.teste:8080/ | grep -q "area restrita" \
  && falha "controle: sem a politica o Chromium nao deveria enviar Negotiate" || ok "controle: sem AuthServerAllowlist o Chromium nao autentica (nome com ponto nao e intranet)"
rm -f "$M/90-teste-kerberos.json"

echo; [ "$FALHAS" = 0 ] && echo "kerberos: tudo OK" || echo "kerberos: $FALHAS falha(s)"
exit $((FALHAS>0))
