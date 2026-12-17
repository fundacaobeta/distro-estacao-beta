#!/bin/sh
# (o dump do Dokploy é formato custom do pg_dump: usa pg_restore, não psql)
# Restaura o último backup do banco de exemplo (S3 local) num banco novo "restaurado" e conta as linhas.
# Prova que o arquivo .sql.gz gravado pelo Dokploy no Garage é restaurável. Uso: sh restaurar-banco.sh
set -eu
ESTADO=${BETA_DOKPLOY_ESTADO:-/tmp/beta-dokploy/estado}
AK=$(sed -n 's/^Key ID: *//p' "$ESTADO/garage-key.txt"); SK=$(sed -n 's/^Secret key: *//p' "$ESTADO/garage-key.txt")
dk() { docker exec beta-dokploy-dind docker "$@"; }
DC=$(dk ps -q --filter name=dokploy.1); PC=$(dk ps -q --filter name=beta-pg-exemplo)
R=":s3:backups/pg-exemplo/"
RC="--s3-provider Other --s3-access-key-id $AK --s3-secret-access-key $SK --s3-endpoint http://beta-dokploy-s3:3900 --s3-region garage"
F=$(dk exec "$DC" rclone $RC lsf -R --files-only "$R" | tail -1); echo "arquivo: $F"
dk exec "$PC" psql -U exemplo -d postgres -c "drop database if exists restaurado" -c "create database restaurado owner exemplo" >/dev/null
dk exec "$DC" rclone $RC cat "$R$F" > /tmp/beta-dokploy/ultimo.sql.gz
docker exec -i beta-dokploy-dind sh -c "docker exec -i $PC sh -c 'gunzip | pg_restore -U exemplo -d restaurado --no-owner'" < /tmp/beta-dokploy/ultimo.sql.gz >/dev/null
dk exec "$PC" psql -U exemplo -d restaurado -tAc "select count(*)||' linhas, '||min(v)||' .. '||max(v) from t"
