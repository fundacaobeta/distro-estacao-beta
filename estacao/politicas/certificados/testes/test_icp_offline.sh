#!/bin/sh
# Testa baixar-cadeia.sh e instalar-cadeia.sh SEM rede, com uma "ICP-Brasil de teste":
# duas PKIs geradas aqui (a "oficial" e uma intrusa), servidas por file://.
# Requer openssl, jq, unzip e curl. Com certutil, testa tambem o NSS.
# Prova: raiz adulterada e ZIP adulterado sao recusados; AC fora das raizes fixadas e
# recusada; raiz de SSL e de codigo nao entram nos modos de identidade; o modo "escopo" nao
# vira confianca de TLS; o modo "global" vira (e por isso nao e o padrao).
set -u
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
for c in openssl jq unzip curl; do command -v $c >/dev/null 2>&1 || { echo "PULADO test_icp_offline (falta $c)"; exit 0; }; done
T=$(mktemp -d); FALHAS=0
trap 'rm -rf "$T"' EXIT
ok()    { echo "OK    $*"; }
falha() { echo "FALHA $*"; FALHAS=$((FALHAS+1)); }
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
sha512() { if command -v sha512sum >/dev/null 2>&1; then sha512sum "$1" | cut -d' ' -f1; else shasum -a 512 "$1" | cut -d' ' -f1; fi; }
derfp() { openssl x509 -in "$1" -outform DER | { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1; }

sh "$RAIZ/testes/pki-teste.sh" "$T/oficial" >/dev/null
sh "$RAIZ/testes/pki-teste.sh" "$T/intrusa" >/dev/null
# Raiz "SSL" extra, so para provar que nao e instalada nos modos de identidade.
sh "$RAIZ/testes/pki-teste.sh" "$T/ssl" >/dev/null
S="$T/site"; mkdir -p "$S/raiz" "$S/zip"
cp "$T/oficial/raiz.crt" "$S/raiz/ICP-Brasilv5.crt"; cp "$T/ssl/raiz.crt" "$S/raiz/ICP-Brasilv10.crt"
cp "$T/oficial/inter.crt" "$S/zip/AC_Oficial.crt"; cp "$T/oficial/raiz.crt" "$S/zip/ICP-Brasilv5.crt"
cp "$T/intrusa/inter.crt" "$S/zip/AC_Intrusa.crt"
( cd "$S/zip" && python3 -m zipfile -c ../ac.zip AC_Oficial.crt ICP-Brasilv5.crt AC_Intrusa.crt )
echo "$(sha512 "$S/ac.zip")  ACcompactado.zip" > "$S/hash.txt"
manifesto() { # manifesto ARQ  (usa a raiz em $S/raiz)
  jq -n --arg z "file://$S/ac.zip" --arg h "file://$S/hash.txt" --arg zs "$(sha256 "$S/ac.zip")" \
    --arg u5 "file://$S/raiz/ICP-Brasilv5.crt" --arg s5 "$(sha256 "$S/raiz/ICP-Brasilv5.crt")" --arg d5 "$(derfp "$S/raiz/ICP-Brasilv5.crt")" \
    --arg u10 "file://$S/raiz/ICP-Brasilv10.crt" --arg s10 "$(sha256 "$S/raiz/ICP-Brasilv10.crt")" --arg d10 "$(derfp "$S/raiz/ICP-Brasilv10.crt")" \
    '{zip:{url:$z,sha512_url:$h,sha256_conferido:$zs},raizes:[
       {id:"v5",url:$u5,sha256_arquivo:$s5,sha256_der:$d5,finalidade:"identidade"},
       {id:"v10",url:$u10,sha256_arquivo:$s10,sha256_der:$d10,finalidade:"ssl"}]}' > "$1"
}
manifesto "$T/m.json"
export BETA_ICP_PROTO=file

# 1. caminho feliz
if sh "$RAIZ/icp-brasil/baixar-cadeia.sh" -m "$T/m.json" -o "$T/saida" >"$T/log" 2>&1; then ok "baixar-cadeia.sh conclui com raizes e ZIP conferidos"; else falha "baixar-cadeia.sh falhou"; cat "$T/log"; fi
[ -f "$T/saida/intermediarias/ac_oficial.crt" ] && ok "AC que leva a raiz fixada e aceita" || falha "AC oficial nao aceita"
[ ! -f "$T/saida/intermediarias/ac_intrusa.crt" ] && ok "AC de outra raiz (intrusa) no ZIP e recusada" || falha "AC intrusa foi aceita"
grep -q "recusada: AC_Intrusa" "$T/saida/relatorio.txt" && ok "relatorio registra a AC recusada" || falha "relatorio sem a recusa"

# 2. raiz adulterada
cp "$S/raiz/ICP-Brasilv5.crt" "$T/v5.bak"; cp "$T/intrusa/raiz.crt" "$S/raiz/ICP-Brasilv5.crt"
sh "$RAIZ/icp-brasil/baixar-cadeia.sh" -m "$T/m.json" -o "$T/s2" >"$T/log" 2>&1; rc=$?
{ [ $rc = 2 ] && grep -q "raiz v5 mudou" "$T/log"; } && ok "raiz que difere do sha256 fixado: erro 2 e nada instalado" || falha "raiz adulterada nao foi recusada (rc=$rc)"
cp "$T/v5.bak" "$S/raiz/ICP-Brasilv5.crt"
# 3. ZIP que nao confere com o SHA-512 publicado
echo "$(printf 0%.0s $(seq 128))  ACcompactado.zip" > "$S/hash.txt"
sh "$RAIZ/icp-brasil/baixar-cadeia.sh" -m "$T/m.json" -o "$T/s3" >"$T/log" 2>&1; rc=$?
{ [ $rc = 2 ] && grep -q "SHA-512" "$T/log"; } && ok "ZIP fora do SHA-512 do ITI: erro 2" || falha "ZIP adulterado nao foi recusado (rc=$rc)"
echo "$(sha512 "$S/ac.zip")  ACcompactado.zip" > "$S/hash.txt"

# 4. instalacao em prefixo (sem root)
export BETA_RAIZ_FS="$T/fs" BETA_SEM_ATUALIZAR=1
sh "$RAIZ/icp-brasil/instalar-cadeia.sh" "$T/saida" --modo sistema-escopo --manifesto "$T/m.json" >/dev/null 2>&1
[ -f "$T/fs/usr/share/beta/icp-brasil/cadeia-icp-brasil.pem" ] && ok "modo escopo: pacote PEM de identidade criado" || falha "modo escopo sem pacote"
[ ! -e "$T/fs/usr/local/share/ca-certificates" ] && ok "modo escopo: nada em /usr/local/share/ca-certificates (TLS intacto)" || falha "modo escopo tocou no armazem global"
n=$(grep -c BEGIN "$T/fs/usr/share/beta/icp-brasil/cadeia-icp-brasil.pem"); [ "$n" = 2 ] && ok "pacote tem so raiz de identidade + AC (2 certificados; a raiz SSL ficou de fora)" || falha "pacote com $n certificados"
sh "$RAIZ/icp-brasil/instalar-cadeia.sh" "$T/saida" --modo sistema-global --manifesto "$T/m.json" >/dev/null 2>&1
{ ls "$T/fs/usr/local/share/ca-certificates/beta-icp-brasil/"*.crt || ls "$T/fs/etc/pki/ca-trust/source/anchors/"beta-ac*.pem; } >/dev/null 2>&1 && ok "modo global: ancoras em /usr/local/share/ca-certificates (opt-in)" || falha "modo global sem ancoras"
[ ! -e "$T/fs/usr/local/share/ca-certificates/beta-icp-brasil/icp-brasil-v10.crt" ] && ok "modo global tambem exclui a raiz SSL" || falha "raiz SSL entrou no modo global"
unset BETA_RAIZ_FS BETA_SEM_ATUALIZAR
if command -v certutil >/dev/null 2>&1; then
  sh "$RAIZ/icp-brasil/instalar-cadeia.sh" "$T/saida" --modo nss-usuario --nssdb "$T/nss" --manifesto "$T/m.json" >/dev/null 2>&1
  certutil -L -d "sql:$T/nss" | grep "ICP-Brasil v5" | grep -q "^ICP-Brasil v5 *T,," && ok "NSS: raiz de identidade com confianca T,, (so certificado de cliente)" || falha "NSS: flags da raiz"
  certutil -L -d "sql:$T/nss" | grep -q "AC ac_oficial" && ok "NSS: AC intermediaria importada sem confianca propria" || falha "NSS: AC ausente"
  certutil -L -d "sql:$T/nss" | grep -q "v10" && falha "NSS: raiz SSL entrou" || ok "NSS: raiz SSL (v10) nao entra"
  sh "$RAIZ/icp-brasil/instalar-cadeia.sh" "$T/saida" --modo nss-usuario --nssdb "$T/nss" --manifesto "$T/m.json" 2>&1 | grep -q "(0 certificados novos" && ok "NSS: segunda execucao nao duplica" || falha "NSS: duplicou"
else
  echo "PULADO NSS (sem certutil)"
fi

# 5. Impacto no TLS do sistema (so em conteiner, como root: BETA_TESTE_SISTEMA=1).
# Debian: update-ca-certificates. Fedora/Alma: update-ca-trust. Mostra que "escopo" NAO
# confia em servidor TLS e que "global" confia.
if [ "${BETA_TESTE_SISTEMA:-0}" = 1 ]; then
  cp "$T/oficial/servidor.key" "$T/s.key"
  openssl s_server -accept 8443 -cert "$T/oficial/servidor-cadeia.pem" -key "$T/s.key" -www >"$T/srv.log" 2>&1 &
  SRV=$!; sleep 1
  tls() { curl -sS -o /dev/null --max-time 10 "$@" https://localhost:8443/ >/dev/null 2>&1; }
  tls && falha "controle: o TLS ja confiava na CA de teste antes da instalacao" || ok "controle: sem instalar, o curl recusa o servidor (rc=60 esperado)"
  sh "$RAIZ/icp-brasil/instalar-cadeia.sh" "$T/saida" --modo sistema-escopo --manifesto "$T/m.json" >"$T/esc.log" 2>&1 || { falha "instalar escopo"; cat "$T/esc.log"; }
  tls && falha "modo escopo tornou a cadeia confiavel para TLS de servidor" || ok "modo escopo: o TLS comum continua recusando (a cadeia nao e ancora de servidor)"
  tls --capath /etc/ssl/beta-icp-brasil && ok "modo escopo: quem aponta para o CApath dedicado valida a cadeia" || falha "CApath dedicado nao valida"
  if command -v update-ca-trust >/dev/null 2>&1; then
    # Fedora/Alma: a ancora tem finalidade restrita (TRUSTED CERTIFICATE: clientAuth e emailProtection).
    quantos() { trust extract --format=pem-bundle --filter=ca-anchors --purpose="$1" "$T/b-$1.pem" 2>/dev/null
      openssl crl2pkcs7 -nocrl -certfile "$T/b-$1.pem" | openssl pkcs7 -print_certs -noout | grep -c "AC Raiz Teste Beta"; }
    [ "$(quantos client-auth)" -ge 1 ] && ok "Fedora/Alma: p11-kit confia na raiz para client-auth" || falha "p11-kit sem client-auth"
    [ "$(quantos server-auth)" = 0 ] && ok "Fedora/Alma: p11-kit NAO confia na raiz para server-auth" || falha "p11-kit confia para server-auth"
  fi
  sh "$RAIZ/icp-brasil/instalar-cadeia.sh" "$T/saida" --modo sistema-global --manifesto "$T/m.json" >"$T/glob.log" 2>&1 || { falha "instalar global"; cat "$T/glob.log"; }
  tls && ok "modo global: o TLS comum passa a confiar (impacto global confirmado, por isso nao e o padrao)" || falha "modo global nao deu confianca"
  kill $SRV 2>/dev/null
fi
[ "$FALHAS" = 0 ] && echo "icp offline: tudo OK" || { echo "icp offline: $FALHAS falha(s)"; exit 1; }
