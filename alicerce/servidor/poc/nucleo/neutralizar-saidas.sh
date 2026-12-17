#!/bin/sh
# Neutraliza no código do núcleo (já sem /proprietary) tudo o que troca a imagem do painel pela oficial
# ou chama serviço da Dokploy Inc. (T31, ESTUDO §14). Cada troca é exata: se o trecho não existir mais
# (versão nova do Dokploy), o script FALHA em vez de seguir com o código antigo.
# Uso: neutralizar-saidas.sh <árvore-já-exportada>
set -eu
[ $# -eq 1 ] || { echo "uso: $0 <arvore>" >&2; exit 2; }
D=$1
MSG_ATUALIZAR='Atualização pelo painel desativada: atualize pelo pipeline da Beta (imagem compilada).'

# troca <arquivo> <script-perl> <texto-que-deve-existir-depois>: aplica com -0777 e confere o resultado
troca() {
  f="$D/$1"
  [ -f "$f" ] || { echo "falta $1" >&2; exit 1; }
  perl -0777 -pi -e "$2" "$f"
  grep -qF -- "$3" "$f" || { echo "ERRO: trecho não encontrado em $1 (esperado: $3)" >&2; exit 1; }
  echo "neutralizado: $1"
}

# 1) Botão "atualizar servidor": a rota passa a recusar, sem trocar nada.
troca apps/dokploy/server/api/routers/settings.ts '
  s{updateServer: adminProcedure\.mutation\(async \(\{ ctx \}\) => \{.*?\n\t\}\),\n\n\tgetDokployVersion}
   {updateServer: adminProcedure.mutation(async () => {\n\t\tthrow new TRPCError({\n\t\t\tcode: "FORBIDDEN",\n\t\t\tmessage:\n\t\t\t\t"'"$MSG_ATUALIZAR"'",\n\t\t});\n\t}),\n\n\tgetDokployVersion}s' 'code: "FORBIDDEN"'

# 2) "Reiniciar servidor" também trocava a imagem (--image dokploy/dokploy:<versão>): passa a só reiniciar.
troca packages/server/src/services/settings.ts '
  s{const currentImageTag = getDokployImageTag\(\);\n\t\t\tlet imageTag = version;.*?\$\{resourceName\}`;}
   {void version;\n\t\t\tcommand = `docker service update --force \${resourceName}`;}s' 'void version;'

# 3) Checagem de versão no Docker Hub (saída para a rede): não consulta e nunca anuncia atualização.
troca packages/server/src/services/settings.ts '
  s{(\): Promise<IUpdateData> => \{\n)(\ttry \{\n\t\tconst baseUrl =\n\t\t\t)"https://hub\.docker\.com/v2/repositories/dokploy/dokploy/tags";}
   {$1\tvoid currentVersion;\n\treturn DEFAULT_UPDATE_DATA;\n$2"https://registro.invalid/";}s' 'return DEFAULT_UPDATE_DATA;'

# 4) Imagem do monitoramento (dokploy/monitoring): só roda com imagem da Beta, por digest, vinda de variável.
troca packages/server/src/setup/monitoring-setup.ts '
  s{const getMonitoringImage = \(\) => \{.*?\treturn imageName;\n\};}
   {const getMonitoringImage = () => {\n\tconst image = process.env.BETA_IMAGEM_MONITORAMENTO ?? "";\n\tif (!/\@sha256:[0-9a-f]{64}\$/.test(image)) {\n\t\tthrow new Error(\n\t\t\t"Monitoramento desativado: defina BETA_IMAGEM_MONITORAMENTO com uma imagem da Beta fixada por digest.",\n\t\t);\n\t}\n\treturn image;\n};}s' 'BETA_IMAGEM_MONITORAMENTO'

# 5) Licença: a URL da Dokploy Inc. some (as rotas de licença já são stubs; sobra só o cron e utilitários).
troca packages/server/src/utils/crons/enterprise.ts '
  s{"https://licenses-api\.dokploy\.com"}{"https://licencas.invalid"}' 'licencas.invalid'

# 6) PostHog: só existia na nuvem (IS_CLOUD). Fica desligado mesmo com IS_CLOUD=true e sem chave nem host.
troca packages/server/src/utils/tracking/posthog.ts '
  s{"https://us\.i\.posthog\.com"}{"https://telemetria.invalid"};
  s{const POSTHOG_PROJECT_KEY = "phc_[A-Za-z0-9]+";}{const POSTHOG_PROJECT_KEY = "";};
  s{\(IS_CLOUD \? POSTHOG_PROJECT_KEY : null\)}{(IS_CLOUD \&\& POSTHOG_PROJECT_KEY ? POSTHOG_PROJECT_KEY : null)}' 'telemetria.invalid'
echo "saídas neutralizadas"
