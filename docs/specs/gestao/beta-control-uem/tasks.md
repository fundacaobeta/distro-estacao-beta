# Tarefas — gestao/beta-control-uem

Marca `[humano]`: tarefa que um agente de IA não executa sozinho.

## Fase 0: prova de conceito e medição

- [ ] T1 Repetir a medição de PSS e CPU do osquery e do Wazuh em máquina x86 real de 2 GB e de 4 GB, 7 dias. Resultado: tabela que substitui os 20 MB e 26 MB do contêiner arm64 (#60). [humano] fornecer as máquinas e o acesso físico (pedir a lista de modelos a Betim).
- [ ] T2 PoC com 50 máquinas, confirmando o Fleet Free sem `ee/` como padrão e medindo o OpenUEM como fallback: Fleet Free × OpenUEM em inventário, instalação de aplicativo, política por pull, telemetria, deriva, RAM e CPU. Resultado: planilha e recomendação de painel (CA1). [humano] liberar 50 máquinas em Betim, começando pelo Windows atual.
- [ ] T3 (PoC rodada em 17/12: regime até 2.000 agentes, `alicerce/control/poc/resultados/carga-*.txt`; reinício coletivo com 2.000 e 5.000, `resultados/reinicio-tabela.md`, ESTUDO §15 e §16; falta rodar em x86 real e com 7.000) Teste de carga com 1.000 agentes simulados no painel escolhido, com projeção para 7.000 e critério de latência definido. Critério proposto: em regime, inventário em até 5 s com 7.000 dispositivos; na volta coletiva, todos vistos em 1 min e inventário completo em 15 min, sem erro 5xx. Dimensionamento proposto: 8 vCPU e 8 GiB por instância de 7.000 estações, MySQL com `max_connections` de pelo menos 200. Resultado: relatório publicado (CA12).
- [ ] T4 Medir MeshAgent e RustDesk (RAM, CPU, sessão) e testar em Wayland e X11. Resultado: escolha de um suporte remoto sob demanda (CA9).
- [ ] T5 Ver o que o Fleet Free faz de verdade no Windows e no macOS sem `ee/`. Resultado: matriz de capacidades da seção 12 de #54 com os campos "?" resolvidos.
- [ ] T6 [humano] Pedir à Apple o acesso ao certificado de fornecedor MDM, ou confirmar o caminho de MDM do painel escolhido, e decidir quem é o titular da conta Apple Developer. Resultado: pedido enviado ou decisão de adiar, por escrito. É o item de maior prazo.
- [ ] T7 [humano] Enviar ao Google a consulta de Android Enterprise sobre o modelo "Fundação como EMM". Resultado: resposta registrada ou decisão de adiar.

## Fase 1: núcleo Linux e painel

- [ ] T8 Empacotar osquery com a lista de tabelas aprovada e o watchdog restritivo, com limites de systemd. Resultado: serviço sobe, e CA3 e CA4 verdes.
- [ ] T9 Módulo OpenTofu `uem` (parte da versão 1.0 dos módulos, ver `gestao/configuracao-como-codigo`) e catálogo Dokploy da instância UEM por tenant (painel, banco, OIDC do Keycloak). Resultado: um `tenant.yaml` cria a instância e `tofu destroy` a remove. Depende de `servidores/servidor-de-aplicacao`.
- [ ] T10 Ligar o login do painel ao Keycloak e mapear `beta-ti`, `beta-suporte`, `beta-auditor`. Resultado: CA6 verde.
- [ ] T11 Teste que falha se uma consulta usar tabela do osquery fora da lista (CA10). Resultado: teste verde no pipeline.
- [ ] T12 Integrar o agente de pull (de `gestao/configuracao-como-codigo`) com o painel: relato do hash aplicado e conferência de deriva por osquery. Resultado: deriva aparece no painel.
- [ ] T13 Bloqueio e limpeza remota por script assinado do pacote do tenant, executado pelo painel, com registro no Git. Resultado: CA5 verde.

## Fase 2: multi-tenant e painel agregado

- [ ] T14 Duas instâncias de teste isoladas e teste de isolamento entre operadores. Resultado: CA2 (parte de isolamento) verde.
- [ ] T15 Relatório agregado da Fundação gerado por CI a partir das APIs somente leitura, sem dado pessoal. Resultado: CA2 completo.
- [ ] T16 Varredura de licença no CI contra `ee/` e componentes pagos. Resultado: CA11 verde e saída documentada por componente.

## Fase 3: Windows, Android e Apple

- [ ] T17 Cenário Windows com AD (GPO continua, UEM complementa) e sem AD (Winget). Resultado: matriz atualizada. [humano] confirmar se Betim usa AD.
- [ ] T18 Headwind Community com o agente oficial em um aparelho de teste. Resultado: CA7 (parte de inscrição e política) verde. [humano] fornecer o aparelho Android e contar os aparelhos do órgão.
- [ ] T19 MDM Apple em Mac e iPhone/iPad de teste, com alerta de vencimento do APNs. Resultado: CA8 verde. [humano] abrir conta Apple Developer (taxa aceita), fornecer os aparelhos e verificar o D-U-N-S das prefeituras.
- [ ] T20 Caminho mínimo do macOS sem MDM (osquery), enquanto T19 não termina. Resultado: macOS aparece no inventário.

## Fase 4: decisões e documentação

- [ ] T21 [humano] O dono decide: painel padrão (depois de T2), suporte remoto, Android (Headwind × AMAPI), Apple (adiar ou fazer) e escopo do painel agregado. Resultado: decisões como comentário "Decisão do dono" em #54 e #55.
- [ ] T26 Repetir T1 incluindo o BETA Agente de `gestao/agente-beta` e decidir a fonte de inventário (osquery ou BETA Agente). Resultado: ADR que substitui `gestao/osquery-ate-a-medicao-t3` ou registro de que o osquery fica.
- [ ] T22 Decisão escrita sobre um terceiro agente residente, se algum for pedido, com medição. Resultado: ADR futura ou "não adotar" registrado.
- [ ] T23 Runbooks: inscrever máquina, tirar máquina do parque, renovar APNs, trocar de painel (saída). Resultado: documento testado no laboratório.
- [ ] T24 Enviar as correções ao upstream do painel escolhido (OpenUEM ou Fleet) quando a PoC achar defeitos. Resultado: issues ou PRs abertos, segundo as regras de cada projeto. [humano] aprovar a publicação externa.
- [ ] T25 Compilar o Fleet Free (servidor com painel e agente fleetd/orbit) a partir do fonte sem o diretório `ee/`, com SAML 2.0 no Keycloak e Valkey, e publicar o build assinado. Provado na PoC de 17/12 (`alicerce/control/poc/`: build, `go list -deps`, painel e SAML num Chrome, estação Debian inscrita); falta a assinatura e o CI. Resultado: CA6 e CA11 verdes; se o build for inviável, registrar o motivo e adotar o OpenUEM (ADR `gestao/fleet-free-compilado-pela-beta`).
