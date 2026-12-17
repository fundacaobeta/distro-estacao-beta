#!/bin/sh
# Configura o Nextcloud do laboratório: apps, login OIDC (Keycloak), antivírus (ClamAV) e sem editor online.
# Idempotente. Requer o ambiente do .env (REALM, BETA_CLIENTE_APP_NEXTCLOUD_SECRET).
set -eu
occ() { docker exec -u www-data -e CS="${BETA_CLIENTE_APP_NEXTCLOUD_SECRET:-}" beta-workspace-nextcloud php occ "$@"; }
for a in user_oidc files_antivirus calendar contacts spreed; do
  occ app:enable "$a" >/dev/null 2>&1 || occ app:install "$a"
done
# Apps que não entram: visão geral "office" (confunde com editor), telemetria e chamadas externas de conveniência
for a in office survey_client nextcloud_announcements firstrunwizard weather_status lookup_server_connector; do
  occ app:disable "$a" >/dev/null 2>&1 || true
done
occ config:system:set allow_local_remote_servers --type=boolean --value=true >/dev/null   # Keycloak em rede privada, HTTP no laboratório
occ config:system:set debug --type=boolean --value=false >/dev/null
occ user_oidc:provider keycloak --clientid=app-nextcloud --clientsecret-env=CS \
  --discoveryuri="http://beta-workspace-keycloak:8080/realms/${REALM}/.well-known/openid-configuration" \
  --unique-uid=0 --mapping-uid=preferred_username --mapping-email=email --mapping-display-name=name \
  --check-bearer=1 --bearer-provisioning=1 --scope="openid email profile" >/dev/null
occ config:app:set user_oidc allow_multiple_user_backends --value=0 >/dev/null
# Talk: o STUN padrão é o stun.nextcloud.com (serviço externo). Sai; chamadas fora da LAN precisam de STUN/TURN próprio [humano]
occ talk:stun:add stun.teste.beta.test:3478 >/dev/null 2>&1 || true   # nome interno de um coturn futuro
occ talk:stun:delete stun.nextcloud.com:443 >/dev/null 2>&1 || true
# Antivírus: clamd do servidor por TCP, modo daemon, recusa o arquivo infectado
occ config:app:set files_antivirus av_mode --value=daemon >/dev/null
occ config:app:set files_antivirus av_host --value=beta-workspace-clamav >/dev/null
occ config:app:set files_antivirus av_port --value=3310 >/dev/null
occ config:app:set files_antivirus av_infected_action --value=delete >/dev/null
occ config:app:set files_antivirus av_stream_max_length --value=104857600 >/dev/null
occ config:app:set files_antivirus av_max_file_size --value=-1 >/dev/null
occ config:app:set files_antivirus av_scan_background --value=true >/dev/null
echo "nextcloud configurado"
