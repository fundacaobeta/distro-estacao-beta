#!/bin/sh
# NÃO USADO (17/12). Foi escrito sob a premissa de que o Free ignora enable_analytics; a leitura do fonte e o teste de saída de rede mostraram o contrário
# (server/fleet/app.go: IsAllowDisableTelemetry() = !IsPremium() || AllowDisableTelemetry; resultados/saida-de-rede-config-r5.txt, binário sem este patch).
# Fica só como registro, com proposta de remoção (ESTUDO.md §12 e §16.5). build-semee.sh não o chama mais.
# Patch da Beta no servidor Fleet (código MIT, fora de ee/): faz o Free respeitar server_settings.enable_analytics (ESTUDO.md §16.5).
# No fonte da tag fleet-v5.0.0 o Free ignora a opção: a API a força para true e o envio só pára com licença Premium que traga a cláusula "notel".
# Três trocas no fonte já copiado para a árvore de build; cada uma é conferida (erro se o trecho não for achado exatamente uma vez).
# Uso: sem-telemetria.sh ARVORE   (chamado por build-semee.sh depois da reescrita de ee/ para semee/)
set -eu
D=${1:?uso: sem-telemetria.sh ARVORE}
troca() { # arquivo, trecho antigo (literal), trecho novo (literal)
  n=$(grep -cF -- "$2" "$D/$1" || true); [ "$n" = 1 ] || { echo "ERRO: '$2' aparece $n vezes em $1 (esperava 1)" >&2; exit 1; }
  A=$2 B=$3 awk 'index($0, ENVIRON["A"]) { i = index($0, ENVIRON["A"]); $0 = substr($0, 1, i - 1) ENVIRON["B"] substr($0, i + length(ENVIRON["A"])) } { print }' "$D/$1" > "$D/$1.novo"
  mv "$D/$1.novo" "$D/$1"
}
# 1. o envio periódico respeita a opção, qualquer que seja a licença
troca cmd/fleet/cron.go 'if !ac.ServerSettings.EnableAnalytics && license.IsAllowDisableTelemetry(ctx) {' 'if !ac.ServerSettings.EnableAnalytics { // Beta: vale em qualquer licença'
# 2. a API não força mais enable_analytics=true no Free
troca server/service/appconfig.go 'if !lic.IsAllowDisableTelemetry() {' 'if false && !lic.IsAllowDisableTelemetry() { // Beta: a opção do operador vale'
# 3. instalação nova já nasce com as estatísticas desligadas
troca server/fleet/app.go 'c.ServerSettings.EnableAnalytics = true' 'c.ServerSettings.EnableAnalytics = false // Beta: desligado por padrão'
echo "sem-telemetria: 3 trocas aplicadas em $D"
