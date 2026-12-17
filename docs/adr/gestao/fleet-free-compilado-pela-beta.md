# Painel do BETA Control: Fleet Free compilado pela Beta, com SSO SAML 2.0

- **Domínio:** gestao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #54, #48, #16 (fundacaobeta/distro-estacao-beta); decisão D5 delegada

## Contexto
`gestao/beta-control-uem-multiplataforma` manda decidir o painel por prova de conceito entre Fleet Free e OpenUEM. O Fleet mistura código livre (MIT) e código comercial no diretório `ee/`, e o Fleet Premium está fora pela regra de custo zero (`produto/custo-zero-de-licenca`). O Keycloak do tenant fala OIDC e SAML 2.0.

## Decisão
O painel padrão do BETA Control é o **Fleet Free compilado pela Beta a partir do fonte, sem o código de `ee/`**. Isso vale para os dois binários: o **servidor** (`cmd/fleet`, com painel web, tag `full`) e o **agente** (fleetd/orbit, `orbit/cmd/orbit`). O SSO dos operadores é **SAML 2.0 com o Keycloak**, e a spec passa a aceitar "OIDC ou SAML 2.0". O cache do Fleet é o **Valkey** (BSD-3-Clause), em versão fixada, no lugar do Redis 7.4 (RSALv2/SSPL).

O **OpenUEM** deixa de ser candidato e fica como **fallback documentado**: o teste com ele foi encerrado em 17/12/2026 (agente inscrito, RAM e CPU medidas, sem consulta ao vivo, sem papéis, sem bloqueio nem limpeza remota). Só volta se o build sem `ee/` deixar de ser mantível.

## O que a prova de conceito mostrou (17/12/2026)
Evidência em `alicerce/control/poc/` (`ESTUDO.md` §14, `resultados/`).
- **Servidor sem `ee/`:** compila da tag `fleet-v5.0.0` com 20 pacotes de substituto escritos pela Beta. `go list -deps ./cmd/fleet` mostra 0 pacotes `.../v4/ee/`, também com a tag `full`.
- **Agente sem `ee/`:** `orbit/cmd/orbit` compila com 3 substitutos (`securehw`, `hostidentity`, `httpsigproxy`) e o `go list -deps` mostra 0 pacotes `ee/`. O L9 (agente com código `ee/`) está resolvido. Uma estação Debian 13 arm64 se inscreveu com esse agente, respondeu a consulta ao vivo e executou um script. Perde-se a identidade de host por certificado com chave no TPM e a assinatura HTTP (RFC 9421) das requisições: o orbit recusa iniciar se a flag for ligada, e o pacote da Beta nunca a liga.
- **Painel web:** o frontend (MIT) foi gerado com `yarn` e `webpack` e embutido com a tag `full`. O painel abre e o login SAML com o Keycloak 26.4 funciona num Chrome real, com o papel `observer` sem acesso de escrita. O painel só guarda a sessão em `https` (cookie `__Host-token`), então o TLS é obrigatório na instância.
- **SAML:** o Fleet Free aceita SAML, com os metadados do IdP colados na configuração (o Fleet recusa buscar metadados em rede privada) e usuários criados antes (JIT é Premium).
- **Valkey:** o Fleet sem `ee/` funciona com o Valkey 8.1.13: estações online e consulta ao vivo respondida.
- **Carga:** ver `alicerce/control/poc/resultados/carga-*.txt` e a spec (CA12). Reinício coletivo: com 5.000 agentes voltando juntos (chave de nó guardada), todos aparecem em 14 s e o inventário fecha em 232 s, sem erro 5xx; o que quebrou foi `max_connections` do MySQL em 30 (328 respostas 401, 126 s) e o servidor com 512 MiB (213 inscrições com tempo esgotado). As conexões recusadas de uma rodada de 2.000 agentes vieram do encaminhador de portas do Docker Desktop do Mac, não do servidor (`ESTUDO.md` §16.4).
- **Telemetria:** numa rede Docker `--internal`, o Fleet padrão tenta falar com `fleetdm.com` (estatísticas de uso) e `api.github.com` (bases de vulnerabilidade). Com `enable_analytics=false` e a agenda de vulnerabilidades desligada, nenhuma das duas tentativas aparece, **sem patch no código** (o Free já respeita a opção: `IsAllowDisableTelemetry()` é `!IsPremium() || ...`). Provado em janelas de 2 min, não com captura de pacotes de 24 h (`ESTUDO.md` §16.5).

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- O pacote do Fleet que a Beta distribui é build próprio, assinado pela cadeia da Beta (`seguranca/cadeia-de-software-segura`). A Beta passa a manter o build e a acompanhar as versões do Fleet.
- A varredura de CA11 de `gestao/beta-control-uem` é o `go list -deps` de `./cmd/fleet` e de `./orbit/cmd/orbit` sem pacote `.../v4/ee/`, mais o binário compilado pela Beta. O binário oficial do Fleet e o pacote fleetd oficial levam código `ee/` e não servem ao CA11.
- A Beta mantém um fork mecânico: reescrita de imports `ee/` para `semee/` e 23 pacotes de substituto (20 do servidor, 3 do agente). Cada tag nova do Fleet pede nova rodada de `fleet/build-semee.sh`, e símbolo novo de `ee/` aparece como erro de compilação.
- O agente da Beta roda com `--disable-updates` e `ORBIT_UPDATE_URL` inválido: não consulta o canal TUF da Fleet. O osqueryd embutido vem do canal oficial no momento do pacote. As atualizações do agente passam a ser pacotes da cadeia da Beta. O `fleetctl updates` (repositório TUF próprio) é código `ee/` e não é usado.
- `fleetctl` oficial ainda é usado como ferramenta do administrador (pacote, `apply`). Ele não vai para a estação, mas contém código `ee/`. Compilar um `fleetctl` próprio fica como tarefa.
- Cache: Valkey em versão fixada (`valkey/valkey:8.1.13-alpine3.25`). O Redis 7.4 sai (RSALv2/SSPL, fora do custo zero).
- Funções que o Fleet vende (bloqueio e limpeza remota, papéis) continuam cobertas por componentes livres, como já diz a spec.
- **Telemetria desligada.** O servidor da Beta sobe com `enable_analytics: false` no GitOps desde a primeira aplicação (a instalação nova vem `true`, e a primeira rodada ocorre 1 h depois de o servidor subir) e com `FLEET_VULNERABILITIES_DISABLE_SCHEDULE=true`. Não se mantém patch de telemetria no fork. O que se perde: a contagem de CVE por software e de hosts vulneráveis no painel, e a Fleet deixa de receber estatísticas de uso. Hoje o servidor compilado pela Beta (`CGO_ENABLED=0`) também não abre a base SQLite de vulnerabilidades, então ligar a detecção exigiria compilar com CGO e fornecer a base; a varredura de vulnerabilidade fica fora do Fleet até uma spec própria.
- **Mitigação da volta coletiva escolhida (proposta):** dimensionar e fixar parâmetros, sem código de espalhamento no agente. Por instância de 7.000 estações: 8 vCPU e 8 GiB (servidor com 2 GiB de limite e MySQL com buffer pool de 2 GiB), `max_connections` do MySQL em pelo menos 200 e janela de manutenção para reiniciar o servidor. O fleetd já espera com variação aleatória após erro, e o espalhamento da partida só baixou o pico em uma rodada por caso. Reavaliar com medição em x86 real. O critério de 5 s para o inventário vale em regime, e a volta coletiva tem critério próprio (spec, CA12).
- O Fleet Free sem `ee/` oferece SAML (provado), então o painel não cai no OpenUEM. A trava de tabelas do osquery no agente (`--disable_tables`) precisa estar também em `command_line_flags` do GitOps do tenant, senão o servidor a sobrescreve (spec, R11 e CA10).
