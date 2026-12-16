#!/bin/bash
# Baixa a cadeia OFICIAL do ITI (precisa de rede) e confere: raizes fixadas, SHA-512 do ZIP,
# AC aceitas, instalacao NSS e o "escopo" sem TLS. Conteiner beta-certificados-teste:debian13.
set -uo pipefail
RAIZ="${POLITICAS_DIR:-/politicas}/certificados"
T=$(mktemp -d); FALHAS=0; trap 'rm -rf "$T"' EXIT
ok()    { echo "OK    $*"; }
falha() { echo "FALHA $*"; FALHAS=$((FALHAS+1)); }
export HOME=$T/home; mkdir -p "$HOME"
if sh "$RAIZ/icp-brasil/baixar-cadeia.sh" -o "$T/cadeia" >"$T/log" 2>&1; then ok "baixar-cadeia.sh: cadeia oficial baixada e conferida"; else falha "baixar-cadeia.sh"; cat "$T/log"; fi
tail -n 4 "$T/cadeia/relatorio.txt" | sed 's/^/        /'
[ "$(ls "$T/cadeia/raizes" | wc -l)" = "$(jq '.raizes|length' "$RAIZ/icp-brasil/manifesto.json")" ] && ok "todas as raizes do manifesto baixadas" || falha "raizes faltando"
n=$(ls "$T/cadeia/intermediarias" | wc -l); [ "$n" -ge 100 ] && ok "intermediarias aceitas pela verificacao contra as raizes fixadas: $n" || falha "poucas intermediarias: $n"
# Uma AC conhecida de 1o nivel deve chegar a uma raiz fixada.
f=$(ls "$T/cadeia/intermediarias" | head -1)
openssl verify -CAfile <(cat "$T/cadeia/raizes/"*.crt) -untrusted <(cat "$T/cadeia/intermediarias/"*.crt) "$T/cadeia/intermediarias/$f" >/dev/null 2>&1 && ok "openssl verify independente: $f leva a uma raiz do manifesto" || falha "verify independente"
sh "$RAIZ/icp-brasil/instalar-cadeia.sh" "$T/cadeia" --modo nss-usuario >"$T/nss.log" 2>&1 && ok "nss-usuario: instalado em ~/.pki/nssdb ($(tail -1 "$T/nss.log"))" || { falha "nss-usuario"; cat "$T/nss.log"; }
for v in v5 v12; do certutil -L -d "sql:$HOME/.pki/nssdb" | grep -q "^ICP-Brasil $v *T,," && ok "NSS: raiz $v com T,," || falha "NSS: raiz $v"; done
certutil -L -d "sql:$HOME/.pki/nssdb" | grep -q "ICP-Brasil v10" && falha "NSS: raiz SSL v10 entrou" || ok "NSS: raiz SSL v10 nao entrou"
certutil -L -d "sql:$HOME/.pki/nssdb" | grep -E "^ICP-Brasil v[0-9]+ +[A-Za-z,]*C[A-Za-z,]* *$" | grep -q . && falha "NSS: alguma raiz tem C (TLS de servidor)" || ok "NSS: nenhuma raiz com C (confianca de servidor TLS)"
# Raizes que o NSS nao importa (ECDSA/Ed448/algoritmo novo): v4, v6, v7, v13.
for v in v4 v6 v7 v13; do certutil -L -d "sql:$HOME/.pki/nssdb" | grep -q "^ICP-Brasil $v " && echo "INFO  NSS importou $v (mudou?)" || echo "INFO  NSS nao importa a raiz $v (esperado)"; done
echo; [ "$FALHAS" = 0 ] && echo "icp oficial: tudo OK" || echo "icp oficial: $FALHAS falha(s)"; exit $((FALHAS>0))
