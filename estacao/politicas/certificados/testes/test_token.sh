#!/bin/bash
# Token virtual (SoftHSM2): prova que a pilha PKCS#11 enxerga a chave e assina.
# Roda como root dentro do conteiner beta-certificados-teste:debian13, com o diretorio
# estacao/politicas montado (somente leitura) em /politicas.
# Cobre: pkcs11-tool, assinatura, NSS (modutil/certutil), p11-kit-proxy, openssl com o
# provider pkcs11 (mTLS), Chromium headless, noexec e fapolicyd (arquivo de confianca).
# NAO cobre: leitora e token fisicos, PIN por dialogo, middleware de fabricante. [humano]
set -uo pipefail
RAIZ="${POLITICAS_DIR:-/politicas}/certificados"
T=$(mktemp -d); FALHAS=0
ok()    { echo "OK    $*"; }
falha() { echo "FALHA $*"; FALHAS=$((FALHAS+1)); }
info()  { echo "INFO  $*"; }
espera(){ local d=$1; shift; if "$@" >"$T/saida" 2>&1; then ok "$d"; else falha "$d"; sed 's/^/        /' "$T/saida" | head -8; fi; }
nega()  { local d=$1; shift; if "$@" >"$T/saida" 2>&1; then falha "$d (deveria falhar)"; else ok "$d"; fi; }
trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$T"' EXIT

export HOME=$T/home; mkdir -p "$HOME"
SOFT=$(ls /usr/lib/*/softhsm/libsofthsm2.so /usr/lib/softhsm/libsofthsm2.so 2>/dev/null | head -1)
export SOFTHSM2_CONF=$T/softhsm2.conf
mkdir -p "$T/tokens"; printf 'directories.tokendir = %s/tokens\nobjectstore.backend = file\nlog.level = ERROR\n' "$T" > "$SOFTHSM2_CONF"
PIN=1234; SOPIN=87654321   # valores de teste, so existem neste conteiner

# --- PKI de teste e token ---
sh "$RAIZ/testes/pki-teste.sh" "$T/pki"
softhsm2-util --init-token --free --label BetaTeste --pin $PIN --so-pin $SOPIN >/dev/null
espera "token SoftHSM2 inicializado e listado" bash -c "pkcs11-tool --module $SOFT -L | grep -q BetaTeste"
# Chave gerada DENTRO do token; o CSR sai assinado por ela via provider pkcs11.
pkcs11-tool --module "$SOFT" --token-label BetaTeste --login --pin $PIN --keypairgen --key-type rsa:2048 \
  --label chave-teste --id 01 >/dev/null 2>&1
URI="pkcs11:token=BetaTeste;object=chave-teste;type=private?pin-value=$PIN&module-path=$SOFT"
cat > "$T/openssl-pkcs11.cnf" <<C
openssl_conf = openssl_init
[openssl_init]
providers = providers
[providers]
default = default_sect
pkcs11 = pkcs11_sect
[default_sect]
activate = 1
[pkcs11_sect]
module = /usr/lib/$(uname -m)-linux-gnu/ossl-modules/pkcs11.so
pkcs11-module-path = $SOFT
activate = 1
C
export OPENSSL_CONF=$T/openssl-pkcs11.cnf
# O provider pkcs11 com SoftHSM2 as vezes encerra com SIGSEGV no fim do processo (descarga do
# modulo), depois de gravar o CSR. Por isso o teste confere o CSR (assinatura) e nao o codigo de saida.
OPENSSL_CONF=$T/openssl-pkcs11.cnf openssl req -new -key "$URI" -subj "/C=BR/O=Beta Teste/CN=SERVIDOR DE TESTE:00000000000" -out "$T/usuario.csr" >/dev/null 2>&1
espera "CSR assinado por chave que nunca saiu do token (assinatura do CSR confere)" openssl req -verify -noout -in "$T/usuario.csr"
printf 'basicConstraints=CA:FALSE\nkeyUsage=digitalSignature,nonRepudiation\nextendedKeyUsage=clientAuth,emailProtection\n' > "$T/usuario.ext"
OPENSSL_CONF= openssl x509 -req -in "$T/usuario.csr" -CA "$T/pki/inter.crt" -CAkey "$T/pki/inter.key" -CAcreateserial -days 2 -sha256 -extfile "$T/usuario.ext" -out "$T/usuario.crt" 2>/dev/null
openssl x509 -in "$T/usuario.crt" -outform DER -out "$T/usuario.der"
pkcs11-tool --module "$SOFT" --token-label BetaTeste --login --pin $PIN --write-object "$T/usuario.der" --type cert --label cert-teste --id 01 >/dev/null 2>&1

# --- 1. pkcs11-tool enxerga e assina ---
espera "pkcs11-tool lista chave privada e certificado" bash -c "pkcs11-tool --module $SOFT --token-label BetaTeste --login --pin $PIN -O | grep -q 'Private Key Object' && pkcs11-tool --module $SOFT --token-label BetaTeste -O | grep -q 'Certificate Object'"
echo "conteudo a assinar" > "$T/dados.txt"
espera "assinatura RSA-SHA256 dentro do token" pkcs11-tool --module "$SOFT" --token-label BetaTeste --login --pin $PIN --sign --mechanism SHA256-RSA-PKCS --id 01 -i "$T/dados.txt" -o "$T/dados.sig"
OPENSSL_CONF= openssl x509 -in "$T/usuario.crt" -pubkey -noout > "$T/pub.pem"
espera "assinatura confere com a chave publica do certificado (openssl dgst)" openssl dgst -sha256 -verify "$T/pub.pem" -signature "$T/dados.sig" "$T/dados.txt"
echo "adulterado" >> "$T/dados.txt"
nega "assinatura nao confere com dado adulterado" openssl dgst -sha256 -verify "$T/pub.pem" -signature "$T/dados.sig" "$T/dados.txt"
nega "PIN errado e recusado" pkcs11-tool --module "$SOFT" --token-label BetaTeste --login --pin 0000 -O

# --- 1b. PAdES: PDF assinado pela chave do token (pyHanko) e validado contra a AC de teste ---
/opt/pyhanko/bin/python - "$T/doc.pdf" <<'PY'
import sys
from reportlab.pdfgen import canvas
c = canvas.Canvas(sys.argv[1]); c.drawString(72, 720, "Documento de teste da Estacao Beta"); c.save()
PY
BETA_PIN=$PIN espera "PDF assinado em PAdES com a chave do token (pyHanko + PKCS#11)" /opt/pyhanko/bin/python "$RAIZ/assinatura/pades_pkcs11.py" assinar \
  --modulo "$SOFT" --token BetaTeste --cert-label cert-teste --chave-label chave-teste --entrada "$T/doc.pdf" --saida "$T/doc-assinado.pdf"
espera "assinatura PAdES valida, integra e confiavel na AC de teste" /opt/pyhanko/bin/python "$RAIZ/assinatura/pades_pkcs11.py" validar --entrada "$T/doc-assinado.pdf" --confianca "$T/pki/cadeia.pem"
python3 - "$T/doc-assinado.pdf" "$T/doc-adulterado.pdf" <<'PY'
import sys
d = bytearray(open(sys.argv[1], "rb").read()); i = d.index(b"ReportLab")
d[i] = ord("r"); open(sys.argv[2], "wb").write(d)   # 1 byte dentro da faixa assinada
PY
nega "PDF adulterado depois de assinado e recusado" /opt/pyhanko/bin/python "$RAIZ/assinatura/pades_pkcs11.py" validar --entrada "$T/doc-adulterado.pdf" --confianca "$T/pki/cadeia.pem"
sh "$RAIZ/testes/pki-teste.sh" "$T/pki-intrusa"
nega "PAdES sem a AC na confianca nao e confiavel" /opt/pyhanko/bin/python "$RAIZ/assinatura/pades_pkcs11.py" validar --entrada "$T/doc-assinado.pdf" --confianca "$T/pki-intrusa/raiz.crt"
# CMS destacado (S/MIME-like) com a chave do token, via provider pkcs11 do openssl
espera "CMS destacado assinado pelo token (openssl cms -sign com provider pkcs11)" bash -c "OPENSSL_CONF=$T/openssl-pkcs11.cnf openssl cms -sign -binary -in $T/doc.pdf -signer $T/usuario.crt -inkey '$URI' -outform DER -out $T/doc.p7s -md sha256 >/dev/null 2>&1; openssl cms -verify -binary -inform DER -in $T/doc.p7s -content $T/doc.pdf -CAfile $T/pki/cadeia.pem -purpose any -out /dev/null"

# --- 2. NSS: registro do modulo e leitura da chave ---
unset OPENSSL_CONF
DB=$HOME/.pki/nssdb
espera "registrar-modulo.sh registra o modulo no NSS do usuario" sh "$RAIZ/token/registrar-modulo.sh" --nome "SoftHSM teste" --modulo "$SOFT"
espera "registrar-modulo.sh e idempotente" sh "$RAIZ/token/registrar-modulo.sh" --nome "SoftHSM teste" --modulo "$SOFT"
espera "modutil lista o modulo" bash -c "modutil -dbdir sql:$DB -list | grep -q 'SoftHSM teste'"
espera "certutil -L -h enxerga o certificado do token" bash -c "certutil -L -d sql:$DB -h all | grep -q cert-teste"
echo $PIN > "$T/pin.txt"
espera "certutil -K -h enxerga a chave privada (com PIN)" bash -c "certutil -K -d sql:$DB -h BetaTeste -f $T/pin.txt | grep -q chave-teste"
espera "registrar-modulo.sh --remover" sh "$RAIZ/token/registrar-modulo.sh" --nome "SoftHSM teste" --remover
nega "certutil nao enxerga mais o token depois de remover" bash -c "certutil -L -d sql:$DB -h all | grep -q cert-teste"
# via p11-kit-proxy: um registro unico expoe todos os modulos declarados em .module
espera "registrar-modulo.sh --proxy (p11-kit)" sh "$RAIZ/token/registrar-modulo.sh" --proxy
espera "certutil enxerga o token pelo p11-kit-proxy" bash -c "certutil -L -d sql:$DB -h all | grep -q cert-teste"
espera "p11-kit lista o softhsm2" bash -c "p11-kit list-modules | grep -qi softhsm"

# --- 3. mTLS: openssl com o provider pkcs11 e Chromium headless ---
cp "$T/pki/servidor.key" "$T/s.key"
openssl s_server -accept 8443 -cert "$T/pki/servidor-cadeia.pem" -key "$T/s.key" -CAfile "$T/pki/cadeia.pem" \
  -Verify 2 -verify_return_error -www >"$T/s_server.log" 2>&1 &
sleep 1
OPENSSL_CONF=$T/openssl-pkcs11.cnf openssl s_client -connect localhost:8443 -CAfile "$T/pki/cadeia.pem" \
  -cert "$T/usuario.crt" -key "$URI" </dev/null >"$T/cliente.log" 2>&1
grep -q "Verification: OK\|Verify return code: 0" "$T/cliente.log" && grep -q "Peer signature\|Peer Temp Key\|CERTIFICATE VERIFY\|New, TLSv1" "$T/cliente.log" \
  && ok "mTLS: o servidor aceitou o certificado cuja chave so assina dentro do token" || { falha "mTLS com provider pkcs11"; head -20 "$T/cliente.log"; }
grep -q "CERTIFICATE VERIFY\|SSL_accept\|ACCEPT" "$T/s_server.log" && info "s_server recebeu o handshake"
openssl s_client -connect localhost:8443 -CAfile "$T/pki/cadeia.pem" </dev/null >"$T/sem-cert.log" 2>&1
grep -q "alert\|error" "$T/sem-cert.log" && ok "controle negativo: sem certificado de cliente o servidor recusa" || falha "servidor aceitou cliente sem certificado"

# Chromium headless. Chave de teste SEM PIN (CKA_PRIVATE=false), criada so aqui: em headless
# nao ha dialogo de PIN, e um token real sempre exige PIN. A politica entrega CA e autoselecao.
/opt/pyhanko/bin/python - "$SOFT" <<'PY'
import sys, pkcs11
from pkcs11 import Attribute, KeyType
tok = pkcs11.lib(sys.argv[1]).get_token(token_label="BetaTeste")
with tok.open(rw=True, user_pin="1234") as s:
    s.generate_keypair(KeyType.RSA, 2048, store=True, label="chave-chromium", id=b"\x02",
                       private_template={Attribute.PRIVATE: False})
PY
# Remove o certificado que exige PIN: com dois certificados do mesmo emissor a autoselecao pegaria o primeiro.
pkcs11-tool --module "$SOFT" --token-label BetaTeste --login --pin $PIN --delete-object --type cert --id 01 >/dev/null 2>&1
URI2="pkcs11:token=BetaTeste;object=chave-chromium;type=private?pin-value=$PIN&module-path=$SOFT"
OPENSSL_CONF=$T/openssl-pkcs11.cnf openssl req -new -key "$URI2" -subj "/C=BR/O=Beta Teste/CN=USUARIO CHROMIUM" -out "$T/c.csr" >/dev/null 2>&1
OPENSSL_CONF= openssl x509 -req -in "$T/c.csr" -CA "$T/pki/inter.crt" -CAkey "$T/pki/inter.key" -CAcreateserial -days 2 -sha256 -extfile "$T/usuario.ext" -out "$T/c.crt" 2>/dev/null
openssl x509 -in "$T/c.crt" -outform DER -out "$T/c.der"
pkcs11-tool --module "$SOFT" --token-label BetaTeste --login --pin $PIN --write-object "$T/c.der" --type cert --label cert-chromium --id 02 >/dev/null 2>&1

POL=/etc/chromium/policies/managed; mkdir -p "$POL"
python3 "$RAIZ/chromium/gerar.py" --saida "$POL/61-beta-certificados.json" \
  --urls "https://localhost:8443" --emissor-cn "AC Intermediaria Teste Beta" \
  --ca-tls "$T/pki/raiz.crt" --ca-tls-dns "localhost,web.beta.teste" >/dev/null
espera "gerar.py: AutoSelectCertificateForUrls com padrao e emissor" jq -e '.AutoSelectCertificateForUrls[0]|fromjson|(.pattern=="https://localhost:8443" and .filter.ISSUER.CN=="AC Intermediaria Teste Beta")' "$POL/61-beta-certificados.json"
nega "gerar.py recusa padrao de URL amplo (*)" python3 "$RAIZ/chromium/gerar.py" --saida "$T/x.json" --urls "*"
nega "gerar.py recusa raiz de TLS sem dominio" python3 "$RAIZ/chromium/gerar.py" --saida "$T/x.json" --ca-tls "$T/pki/raiz.crt"
chromium_get() { # chromium_get NOME  (usa o s_server ja de pe)
  timeout 60 chromium --enable-logging=stderr --v=0 --headless=new --no-sandbox --disable-gpu --user-data-dir="$T/cr-$1" --log-net-log="$T/net-$1.json" --net-log-capture-mode=Everything --virtual-time-budget=8000 \
    --dump-dom https://localhost:8443/ >"$T/cr.dom" 2>"$T/cr.err"; }
kill %1 2>/dev/null; sleep 0.5
openssl s_server -accept 8443 -cert "$T/pki/servidor-cadeia.pem" -key "$T/pki/servidor.key" -CAfile "$T/pki/cadeia.pem" \
  -Verify 2 -www >"$T/s2.log" 2>&1 &
sleep 1
chromium_get a
# O Chromium pede o certificado ao NSS, a politica escolhe, e ele o apresenta ao servidor
# (eventos SSL_CLIENT_CERT_REQUESTED e SSL_CLIENT_CERT_PROVIDED no net-log). A assinatura do
# handshake exige login no token (PIN por dialogo), que nao existe em headless: o servidor
# ve o fim da conexao. Prova de assinatura sob PIN: pkcs11-tool e openssl acima; Chromium: [humano].
if grep -q "SSL_CLIENT_CERT_REQUESTED" "$T/net-a.json" && grep -q "SSL_CLIENT_CERT_PROVIDED" "$T/net-a.json"; then
  ok "Chromium headless: CACertificatesWithConstraints aceita o servidor; o Chromium enxerga o certificado do token via NSS (p11-kit-proxy), a politica o escolhe e ele o apresenta"
else
  falha "Chromium nao apresentou o certificado do token"; grep -o -E 'SSL_CLIENT_CERT[A-Z_]*|ERR_[A-Z_]*' "$T/net-a.json" | sort | uniq -c | sed 's/^/        /'
fi
info "assinatura do handshake pelo Chromium exige PIN em dialogo: [humano] (ver assinatura/roteiro-token-real.md)"
kill %2 2>/dev/null; sleep 0.5
# Controle: a mesma politica com a restricao de nome que NAO cobre o SAN do servidor deve falhar (ver ESTUDO.md 1.5).
python3 "$RAIZ/chromium/gerar.py" --saida "$POL/61-beta-certificados.json" --urls "https://localhost:8443" \
  --ca-tls "$T/pki/raiz.crt" --ca-tls-dns "localhost" >/dev/null
openssl s_server -accept 8443 -cert "$T/pki/servidor-cadeia.pem" -key "$T/pki/servidor.key" -CAfile "$T/pki/cadeia.pem" -www >"$T/s3.log" 2>&1 &
sleep 1; chromium_get b
grep -q "ERR_CERT_INVALID" "$T/cr.err" && ok "controle: restricao de nome que nao cobre todos os SAN do servidor derruba a confianca" || falha "controle de restricao de nome nao falhou como esperado"
kill %3 2>/dev/null; rm -f "$POL/61-beta-certificados.json"

# --- 4. noexec: modulo em area noexec nao carrega ---
mkdir -p "$T/noexec"
if mount -t tmpfs -o noexec,size=16m tmpfs "$T/noexec" 2>/dev/null; then
  cp "$SOFT" "$T/noexec/libsofthsm2.so"
  nega "modulo PKCS#11 em ponto de montagem noexec nao carrega" pkcs11-tool --module "$T/noexec/libsofthsm2.so" -L
  umount "$T/noexec"
  ok "controle: o mesmo modulo em /usr carrega (acima)"
else
  info "mount noexec indisponivel (rode com --privileged)"
fi

# --- 5. fapolicyd: arquivo de confianca para o modulo do fabricante ---
mkdir -p /etc/fapolicyd/trust.d /opt/fabricante-teste
cp "$SOFT" /opt/fabricante-teste/libeToken-teste.so
espera "confiar-modulo.sh gera arquivo de confianca" sh "$RAIZ/token/confiar-modulo.sh" --arquivo /opt/fabricante-teste/libeToken-teste.so --sem-atualizar
espera "arquivo de confianca tem caminho, tamanho e sha256 do modulo" bash -c "grep -q '/opt/fabricante-teste/libeToken-teste.so' /etc/fapolicyd/trust.d/beta-token && grep -q $(sha256sum /opt/fabricante-teste/libeToken-teste.so | cut -d' ' -f1) /etc/fapolicyd/trust.d/beta-token"

# --- 6. udev e USBGuard ---
if command -v udevadm >/dev/null; then espera "udevadm verify das regras opcionais" udevadm verify "$RAIZ"/token/udev/*.rules; fi
espera "regra USBGuard (classe 0b) e aceita pelo analisador" bash -c "usbguard-rule-parser '$(grep -v '^#' "$RAIZ/token/usbguard/50-token.conf" | grep -v '^$' | head -1)'" 

echo; [ "$FALHAS" = 0 ] && echo "token: tudo OK" || echo "token: $FALHAS falha(s)"
exit $((FALHAS>0))
