#!/bin/sh
# Gera uma PKI de teste em DIR: AC raiz, AC intermediaria, certificado de servidor
# (localhost e web.beta.teste) e, quando ha token SoftHSM, o certificado do usuario com a
# chave GERADA DENTRO DO TOKEN. Nada disto e versionado: vive so na execucao do teste.
# Uso: pki-teste.sh DIR
set -eu
D=$1; mkdir -p "$D"; cd "$D"
openssl req -x509 -newkey rsa:2048 -nodes -keyout raiz.key -out raiz.crt -days 3 -sha256 \
  -subj "/C=BR/O=Beta Teste/CN=AC Raiz Teste Beta" \
  -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" 2>/dev/null
openssl req -newkey rsa:2048 -nodes -keyout inter.key -out inter.csr -subj "/C=BR/O=Beta Teste/CN=AC Intermediaria Teste Beta" 2>/dev/null
printf 'basicConstraints=critical,CA:TRUE,pathlen:0\nkeyUsage=critical,keyCertSign,cRLSign\n' > inter.ext
openssl x509 -req -in inter.csr -CA raiz.crt -CAkey raiz.key -CAcreateserial -days 3 -sha256 -extfile inter.ext -out inter.crt 2>/dev/null
openssl req -newkey rsa:2048 -nodes -keyout servidor.key -out servidor.csr -subj "/C=BR/O=Beta Teste/CN=localhost" 2>/dev/null
printf 'basicConstraints=CA:FALSE\nkeyUsage=digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\nsubjectAltName=DNS:localhost,DNS:web.beta.teste\n' > servidor.ext
openssl x509 -req -in servidor.csr -CA inter.crt -CAkey inter.key -CAcreateserial -days 3 -sha256 -extfile servidor.ext -out servidor.crt 2>/dev/null
cat inter.crt raiz.crt > cadeia.pem
cat servidor.crt inter.crt > servidor-cadeia.pem
