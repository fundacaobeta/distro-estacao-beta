#!/bin/sh
# Divide um arquivo em partes de ate 1900 MiB (cada ativo de release do GitHub precisa ter menos de 2 GiB).
# Uso: dividir.sh ARQUIVO [LIMITE_MIB]     -> ARQUIVO.parte-000, ARQUIVO.parte-001, ... na mesma pasta
# Nao divide se o arquivo ja cabe. NAO apaga o original (quem chama decide).
# Remontagem (qualquer sistema): cat ARQUIVO.parte-* > ARQUIVO     (a ordem alfabetica e a ordem das partes)
set -eu
ARQ=${1:?arquivo}; LIM=${2:-1900}
tam=$(wc -c < "$ARQ")
if [ "$tam" -le $((LIM * 1048576)) ]; then echo "cabe inteiro ($tam bytes): sem partes"; exit 0; fi
split -b "${LIM}m" -d -a 3 "$ARQ" "$ARQ.parte-"
ls -1 "$ARQ".parte-* | wc -l | awk '{print $1 " partes"}'
