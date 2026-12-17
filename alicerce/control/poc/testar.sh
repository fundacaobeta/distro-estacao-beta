#!/bin/sh
# Testes curtos da PoC do BETA Control. Sem rede e sem Docker por padrão.
# BETA_COM_DOCKER=1 também confere se o Fleet da PoC responde (exige fleet/subir.sh antes).
set -eu
cd "$(dirname "$0")"
falhas=0
ok()   { echo "ok   $1"; }
erro() { echo "ERRO $1"; falhas=$((falhas+1)); }

L=tabelas/osquery-tabelas-proposta.txt
C=tabelas/conferir-tabelas.sh
# CA10 gestao/beta-control-uem; CA2 gestao/inventario-auditoria-lgpd
# T11/CA10: consultas permitidas passam
if sh $C $L tabelas/casos/ok-*.yml tabelas/casos/ok-*.sql >/dev/null; then ok "T11 consultas dentro da lista passam"; else erro "T11 consultas dentro da lista"; fi
# T11/CA10: cada caso ruim precisa falhar e apontar a tabela certa
for par in ruim-shell-history.yml:shell_history ruim-join.sql:chrome_extensions ruim-join.sql:users ruim-maiusculas-bloco.yml:processes; do
  f=${par%%:*}; t=${par#*:}
  if sh $C $L tabelas/casos/$f >/tmp/beta-control-t11.$$ 2>&1; then erro "T11 $f deveria falhar"
  elif grep -q "FORA_DA_LISTA tabelas/casos/$f $t\$" /tmp/beta-control-t11.$$; then ok "T11 $f barra $t"
  else erro "T11 $f não apontou $t"; fi
done
rm -f /tmp/beta-control-t11.$$
# Uso errado devolve 2
set +e; sh $C /nao/existe tabelas/casos/ok-cte-subconsulta.sql 2>/dev/null; rc=$?; set -e
[ $rc -eq 2 ] && ok "T11 lista ausente devolve 2" || erro "T11 lista ausente devolveu $rc"

# Custo zero: o compose do Fleet não pode carregar chave de licença Premium
if grep -v '^[[:space:]]*#' fleet/compose.yml | grep -qi 'FLEET_LICENSE_KEY:'; then erro "compose do Fleet cita FLEET_LICENSE"; else ok "compose do Fleet sem chave de licença"; fi
# Segredos não versionados
grep -qx 'segredos/' .gitignore && grep -qx '.env\*' .gitignore && ok ".gitignore cobre segredos e .env" || erro ".gitignore incompleto"
# Scripts com sintaxe sh válida
for s in testar.sh tabelas/conferir-tabelas.sh fleet/*.sh openuem/subir.sh agentes/inscrever-fleet.sh ferramentas/*.sh; do
  sh -n "$s" && ok "sintaxe $s" || erro "sintaxe $s"
done

python3 -c 'import ast,sys;ast.parse(open(sys.argv[1]).read())' fleet/testar-saml.py && ok "sintaxe fleet/testar-saml.py" || erro "sintaxe fleet/testar-saml.py"

# D5: os substitutos de ee/ são da Beta e não importam ee/
if grep -rq 'fleet/v4/ee/' fleet/semee; then erro "fleet/semee importa ee/"; else ok "fleet/semee não importa ee/"; fi
n=$(find fleet/semee -name '*.go' | wc -l | tr -d ' ')
[ "$n" -ge 20 ] && ok "fleet/semee tem $n arquivos" || erro "fleet/semee incompleto ($n arquivos)"
for f in $(find fleet/semee -name '*.go'); do grep -q 'substituto da Beta' "$f" || erro "$f sem cabeçalho de substituto"; done
grep -rq 'Copyright.*Fleet Device Management\|Fleet Enterprise Edition' fleet/semee && erro "fleet/semee cita licença EE" || ok "fleet/semee sem texto de licença EE"
# T10: o Fleet não pode receber metadata_url privado nem abrir a proteção SSRF
cat fleet/compose.yml fleet/keycloak-saml.sh fleet/subir-semee.sh | grep -v '^[[:space:]]*#' | grep -q 'ALLOW_PRIVATE_NETWORK_INTEGRATIONS=true' && erro "SSRF aberto" || ok "proteção SSRF do Fleet mantida"

if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  curl -fs localhost:8412/healthz >/dev/null && ok "Fleet responde em 127.0.0.1:8412" || erro "Fleet não responde"
  [ -f segredos/keycloak-auditor-senha ] && { python3 fleet/testar-saml.py segredos/keycloak-auditor-senha >/dev/null && ok "T10 login SAML e observer só leitura" || erro "T10 SAML"; }
  r=$(sh ferramentas/consulta-viva.sh "SELECT count(*) c FROM users" 1 2>/dev/null || true)
  case $r in *'no such table'*) ok "T12 users barrada na estação Debian";; *) erro "T12 users não barrada";; esac
fi

[ $falhas -eq 0 ] && echo "control/poc: tudo verde" || { echo "control/poc: $falhas falha(s)"; exit 1; }
