#!/bin/sh
# CA2/R5 e decisão 1: nenhum app de edição online habilitado (inclui `text`, o editor de Markdown, e `office`) e nenhum app pago; lista apps e licenças (info.xml) do Nextcloud em execução.
set -eu
C=beta-workspace-nextcloud
occ() { docker exec -u www-data "$C" php occ "$@"; }
ativos=$(occ app:list --output=json | python3 -c "import sys,json; print('\n'.join(sorted(json.load(sys.stdin)['enabled'])))")
echo "== apps habilitados"; echo "$ativos" | tr '\n' ' '; echo
proibidos='richdocuments richdocumentscode onlyoffice officeonline collabora euro_office libreoffice text office'
rc=0
for a in $proibidos; do
  if echo "$ativos" | grep -qx "$a"; then echo "FALHA app de edição online habilitado: $a"; rc=1; fi
done
[ $rc -eq 0 ] && echo "OK    nenhum app de edição online habilitado ($proibidos)"
echo "== licença declarada por app habilitado (info.xml)"
for a in $ativos; do
  f=$(docker exec "$C" sh -c "ls /var/www/html/apps/$a/appinfo/info.xml /var/www/html/custom_apps/$a/appinfo/info.xml 2>/dev/null | head -1")
  l=$(docker exec "$C" sh -c "grep -o '<licen[cs]e[^>]*>[^<]*' $f | head -1 | sed 's/<[^>]*>//'")
  echo "$a ${l:-?}"
done | sort -k2 | awk '{c[$2]++; print} END {print "-- resumo:"; for (k in c) print c[k], k}'
echo "== edition (config)"; occ config:system:get edition 2>/dev/null || true; occ status | grep -E "edition|version"
echo "== chave de assinatura Enterprise (support/subscription)"; occ config:app:get support subscription_key 2>/dev/null || echo "(sem chave)"
exit $rc
