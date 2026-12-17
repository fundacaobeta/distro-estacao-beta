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
for s in testar.sh tabelas/conferir-tabelas.sh fleet/subir.sh openuem/subir.sh agentes/inscrever-fleet.sh ferramentas/*.sh; do
  sh -n "$s" && ok "sintaxe $s" || erro "sintaxe $s"
done

if [ "${BETA_COM_DOCKER:-0}" = 1 ]; then
  curl -fs localhost:8412/healthz >/dev/null && ok "Fleet responde em 127.0.0.1:8412" || erro "Fleet não responde"
fi

[ $falhas -eq 0 ] && echo "control/poc: tudo verde" || { echo "control/poc: $falhas falha(s)"; exit 1; }
