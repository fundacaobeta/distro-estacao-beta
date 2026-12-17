#!/bin/sh
# Confere pela API admin que os grupos do AD chegam aos usuários no Keycloak (item "grupos contra AD real" da #65).
set -eu; . "$(dirname "$0")/lib.sh"
REALM=$(cat "$ESTADO/realm-nome")
envk() { sed -n "s/^$1=//p" "$ESTADO/keycloak.env"; }
docker exec -i -e KC_URL=http://$IP_KC:8080 -e KC_REALM=$REALM -e KC_ADMIN_SENHA="$(cat "$ESTADO/senha-keycloak-admin")" \
  -e KC_BIND_DN="$(envk BETA_LDAP_BIND_DN)" -e KC_BIND_CRED="$(envk BETA_LDAP_BIND_CREDENCIAL)" $EST python3 - < "$AQUI/scripts/kc_api.py" > "$ESTADO/kc-resultado.json"
cat "$ESTADO/kc-resultado.json"
# esperado: membros diretos dos grupos beta-*, sec-*, org-* no AD
for g in $(sdc samba-tool group list | grep -E '^(beta-|sec-|org-)'); do
  for m in $(sdc samba-tool group listmembers "$g"); do echo "$m $g"; done
done | sort > "$ESTADO/esperado.txt"
python3 - "$ESTADO" <<'P'
import json,sys,collections
e=sys.argv[1]; r=json.load(open(e+"/kc-resultado.json"))["usuarios"]
exp=collections.defaultdict(list)
for l in open(e+"/esperado.txt"):
    u,g=l.split(); exp[u].append(g)
ok=True
for u,gs in sorted(exp.items()):
    got=r.get(u,[]); est=sorted(gs)
    print(("OK   " if got==est else "DIFF ")+u, "esperado",est,"keycloak",got); ok&=got==est
sys.exit(0 if ok else 1)
P
