# Spec gestao/beta-control-uem — BETA Control: UEM aberto em cinco plataformas

## 1. Contexto

O dono quer um sistema de gestão de dispositivos (UEM, na sigla em inglês) estilo JumpCloud ou Intune para Windows, macOS, Linux, Android e iOS/iPadOS, que sirva a várias prefeituras com o mínimo de código próprio. O parque de referência é Betim, com mais de 7.000 máquinas (#54). Nenhum projeto aberto cobre os cinco sistemas com multi-tenant e papéis por tenant. O dono decidiu o custo zero: Fleet Premium e Ubuntu Pro ficam fora, e a taxa anual da Apple é aceita (ADR `produto/custo-zero-de-licenca`, ADR `gestao/beta-control-uem-multiplataforma`). Os agentes residentes na estação ficam limitados a dois. Em 17/12/2026 o painel padrão passou a ser o Fleet Free compilado pela Beta sem `ee/`, com o OpenUEM como fallback (ADR `gestao/fleet-free-compilado-pela-beta`), e o osquery segue como coletor até a medição T3 (ADR `gestao/osquery-ate-a-medicao-t3`). A medição própria (#55, #60, contêiner Debian 13 arm64, 5 minutos) deu 20 MB de PSS para o osquery 5.24.1 com 5 consultas periódicas e 26 MB para o agente Wazuh, e somam 46 MB.

## 2. Objetivo

Operar, por prefeitura, a gestão de inventário, política, aplicativos, atualização, suporte remoto e conformidade dos dispositivos das cinco plataformas, usando componentes livres e sem licença paga, com no máximo dois agentes residentes por estação Linux e com código novo apenas onde nenhum projeto cobre.

## 3. Requisitos

- **R1.** Há **uma instância de gestão por prefeitura** (tenant). Nenhuma instância enxerga dados de outro tenant. A Fundação tem um **painel agregado somente leitura** que reúne os tenants e mostra só contagens agregadas (versão do núcleo e máquinas por edição), sem dado individual (ADR `gestao/telemetria-agregada-para-a-fundacao`).
- **R2.** As **cinco plataformas** têm um caminho de gestão definido, com o nível de cobertura declarado por plataforma (completo, limitado ou adiado).
- **R3.** Em estações Linux, há **no máximo 2 agentes residentes**: o BETA Agente e o agente de observação (osquery, incluído o fleetd/orbit do Fleet Free, que é parte dele; o osquery continua como coletor até a medição T3 de RAM em máquina real, ADR `gestao/osquery-ate-a-medicao-t3`). O agente de segurança (Wazuh) só entra na Comum se a T3 retirar o osquery (ADR `gestao/limite-de-dois-agentes-residentes`). O suporte remoto e o agente de aplicação de política (pull) rodam sob demanda ou por temporizador, e ficam em 0 MB em repouso.
- **R4.** A soma de PSS dos agentes residentes de uma estação de 2 GB não passa de 100 MB (5% da RAM, estimativa Beta de #55), e o limite é imposto por `MemoryMax` e `CPUQuota` do systemd.
- **R5.** O painel padrão é o **Fleet Free compilado pela Beta a partir do fonte, sem o código de `ee/`**, tanto o servidor (com o painel web) quanto o agente fleetd/orbit. O cache é o Valkey, em versão fixada. O fallback documentado, se o build sem `ee/` deixar de ser mantível, é o OpenUEM (ADR `gestao/fleet-free-compilado-pela-beta`). O painel em uso cobre: inventário, instalação de aplicativo, política por pull, telemetria e conferência de deriva, sem usar nenhuma função paga.
- **R6.** Funções que o Fleet vende e a Beta não pode pagar são cobertas por componentes livres: bloqueio e limpeza remota (scripts assinados do pacote do tenant, executados pelo painel: a execução de script é Free no Fleet sem times, e o OpenUEM não tem essas funções), papéis (Keycloak e forja Git), auditoria (Git, e Wazuh onde instalado).
- **R7.** O painel autentica operadores por **OIDC ou SAML 2.0** no Keycloak do tenant. O Fleet Free usa **SAML 2.0**, provado com o Keycloak 26.4 no build sem `ee/`. Os metadados do IdP entram colados na configuração do GitOps (o Fleet recusa buscar metadados em rede privada), os usuários do painel são criados antes (JIT é Premium) e o papel vem do Fleet (observer, maintainer, admin), mapeado dos papéis de `identidade/servidor-de-identidade` (`beta-ti`, `beta-suporte`, `beta-auditor`) pelo GitOps. O painel só funciona sob HTTPS.
- **R8.** O Android usa o Headwind MDM Community com o agente oficial (sem recompilar o agente) ou a Android Management API (AMAPI) por proxy da Fundação, conforme a decisão baseada na contagem de aparelhos e na resposta do Google.
- **R9.** O Apple (macOS, iOS, iPadOS) usa MDM livre. A taxa anual do Apple Developer Program é aceita. O macOS tem um caminho mínimo sem MDM (osquery) enquanto o MDM não existir.
- **R10.** Suporte remoto: MeshCentral ou RustDesk OSS (um só), por PoC, iniciado sob demanda pelo suporte com aviso e consentimento do usuário.
- **R11.** Toda coleta respeita a lista aprovada de tabelas do osquery e a política de `gestao/inventario-auditoria-lgpd`. A lista vale em duas camadas: as consultas da Beta (conferidas por teste) e a **trava de tabelas no agente** (`--disable_tables` no `osquery.flags` do pacote), que barra também as consultas que o servidor faz por conta própria. O mesmo `--disable_tables` precisa constar em `command_line_flags` do GitOps do tenant, porque o orbit troca o `osquery.flags` pelo que vem do servidor. O painel não coleta URL navegada, conteúdo de arquivos, tela nem teclas.
- **R12.** Nenhum componente do caminho padrão exige licença paga. Código com licença mista (Fleet `ee/`) só é usado na parte livre, e há saída documentada para cada componente de risco (OpenUEM, Fleet Free, Headwind).
- **R13.** O painel suporta a escala de Betim (7.000 dispositivos) por instância ou por um conjunto de instâncias, comprovado por teste de carga.

## 4. Critérios de aceite

- **CA1 (R5).** PoC com 50 máquinas compara Fleet Free e OpenUEM nos itens: inventário, instalação de aplicativo, política aplicada por pull, telemetria, conferência de deriva, e RAM/CPU do agente medidos. A planilha de resultado está no repositório e confirma o painel padrão (Fleet Free sem `ee/`) ou aciona o fallback OpenUEM.
- **CA2 (R1).** Duas instâncias de teste (dois tenants) rodam isoladas. Um operador de A não vê dispositivos de B, e o painel agregado mostra apenas contagens por tenant (dispositivos, versão, conformidade).
- **CA3 (R3, R4).** Em máquina real de 2 GB, o PSS somado dos agentes residentes medido durante 7 dias fica em 100 MB ou menos. Com osquery (20 MB, #60) e BETA Agente (meta de 15 MB, não medida), a soma de referência é de cerca de 35 MB. Com o agente do Fleet (orbit mais `osqueryd`, 37 a 63 MB na PoC, pico de 99 MB na primeira leitura), a soma é de 52 a 78 MB e passa de 100 MB só no pico. O valor real medido em x86 substitui esses números.
- **CA4 (R4).** Sob pressão de memória simulada, os agentes são encerrados antes do navegador (`OOMScoreAdjust` alto), e o teste registra a ordem.
- **CA5 (R6).** Um bloqueio remoto e uma limpeza remota de uma máquina de teste funcionam sem função paga do Fleet. A auditoria desses atos aparece no Git do tenant.
- **CA6 (R7).** O login do painel por Keycloak (SAML 2.0 no Fleet Free, OIDC no OpenUEM) funciona, e um usuário `beta-auditor` só lê.
- **CA7 (R8).** Um aparelho Android de teste se inscreve no Headwind Community com o agente oficial e recebe uma política. A consulta ao Google sobre o modelo de EMM tem resposta registrada ou a decisão de adiar está por escrito.
- **CA8 (R9).** Um Mac de teste e um iPhone ou iPad de teste se inscrevem no MDM escolhido e recebem um perfil de configuração. O certificado APNs é renovado em teste de calendário (alerta 30 dias antes do vencimento).
- **CA9 (R10).** Uma sessão de suporte remoto abre sob demanda em máquina com Wayland e outra em X11, com aviso ao usuário, e fecha o processo ao terminar.
- **CA10 (R11).** A lista de tabelas do osquery está versionada, e um teste falha se uma consulta usar tabela fora da lista. Um segundo teste confere que o `--disable_tables` do pacote é igual ao de `command_line_flags` no GitOps do tenant e que uma tabela barrada devolve `no such table` na consulta ao vivo (provado em `alicerce/control/poc/resultados/disable-tables-t12.txt`; a conferência de igualdade com o GitOps existe em `alicerce/control/poc/tabelas/conferir-trava.sh`, com 12 verificações no `testar.sh` que falham para tabela religada, tabela a mais, `command_line_flags` vazio, outra flag e arquivo sem a chave; falta aplicar o GitOps real do tenant e ver a tabela barrada na estação).
- **CA11 (R12, R5).** O servidor e o agente em produção são **binários compilados pela Beta** (não os oficiais, que levam código `ee/`). A varredura roda `go list -deps ./cmd/fleet` (com a tag `full`) e `go list -deps ./orbit/cmd/orbit` na árvore de build e não acha pacote `.../v4/ee/`. O cache é Valkey, e nenhuma dependência instalada tem licença paga, RSAL ou SSPL. Cada componente de risco tem saída documentada. Provado na PoC (`alicerce/control/poc/resultados/orbit-semee.txt`, `painel-semee.txt`); falta rodar a varredura no CI e assinar o binário.
- **CA12 (R13).** Teste de carga com 1.000 agentes simulados no painel escolhido e projeção para 7.000, com resultados publicados. O critério numérico de latência é definido na T3 (proposta: consulta de inventário em até 5 s com 7.000 dispositivos em regime; na volta coletiva de todos os agentes, todos vistos em 1 min e inventário completo em 15 min, sem erro 5xx). Medido na PoC (`alicerce/control/poc/ESTUDO.md` §15 e §16): em regime com 2.000 agentes, 51 ms (50 hosts por página); na volta coletiva com 5.000 agentes e chaves guardadas, todos vistos em 14 s, inventário completo em 232 s e API de leitura com 7,5 s no pior momento, **acima dos 5 s**. Projeção para 7.000, com ressalvas (duas medições, arm64 no Mac, inventário simulado pequeno): cerca de 20 s e mais de 6 min, API em cerca de 10 s. Falta rodar em x86 real e com 7.000 agentes.

## 5. Fora de escopo

- Fleet Premium, Ubuntu Pro e qualquer licença paga de UEM (ADR `produto/custo-zero-de-licenca`).
- Agente próprio de pull e reconciliação (spec `gestao/configuracao-como-codigo`). Esta spec só o consome.
- Motor de detecção e resposta, e o SIEM (`seguranca/deteccao-e-resposta`).
- Política de dados, eventos auditados e retenção (`gestao/inventario-auditoria-lgpd`).
- Gestão de aplicativos web do servidor (`servidores/servidor-de-aplicacao`).
- GPO do Windows e do AD. Onde o órgão tem AD, a GPO continua valendo, e o UEM só complementa.
- Hard fork do OpenUEM ou do Fleet. O gatilho de fork é decidido pela ADR `produto/desenvolver-o-minimo`.

## 6. Dependências

- Specs: `gestao/configuracao-como-codigo` (agente de pull, pacote, canais), `gestao/inventario-auditoria-lgpd`, `identidade/servidor-de-identidade` (OIDC e papéis), `estacao/edicoes-e-ambiente-grafico` (orçamento de RAM), `estacao/travas-shadow-ti`, `seguranca/deteccao-e-resposta` (Wazuh), `servidores/servidor-de-aplicacao` (hospedar as instâncias), `laboratorio/laboratorio-e-benchmarks` (máquinas e medição).
- ADRs: `gestao/fleet-free-compilado-pela-beta`, `gestao/osquery-ate-a-medicao-t3`, `gestao/telemetria-agregada-para-a-fundacao`, `gestao/beta-control-uem-multiplataforma`, `gestao/tudo-como-codigo`, `gestao/git-github-ou-git-da-prefeitura`, `produto/custo-zero-de-licenca`, `produto/desenvolver-o-minimo`, `produto/equipe-ia-e-comunidade`, `produto/politica-de-licencas-osi-fsf`.

## 7. Perguntas em aberto

1. **Quantos celulares e tablets** (Android e Apple), de quem são (órgão ou BYOD) e quantos computadores de Betim são Windows, Linux e macOS (#54).
2. **Betim já usa AD?** Se sim, a GPO continua e o UEM complementa (#54).
3. **Super-console da Fundação:** pode ler inventário individual de todos os tenants, ou só agregado? Impacto LGPD (#54, #9). O plano adota só agregado.
4. **Consulta ao Google (Android Enterprise):** o modelo "Fundação como EMM" é aceito? Cada tenant com contrato direto? (#54).
5. **Suporte remoto:** MeshCentral ou RustDesk OSS, e se fica residente em alguma edição (#55, P2). O plano adota sob demanda para respeitar o limite de 2 agentes.
6. **Dependência do proxy do Fleet para Android e da licença `ee/`:** o painel padrão é o Fleet Free sem `ee/` (ADR `gestao/fleet-free-compilado-pela-beta`), então o proxy para Android precisa ser conferido na T5 e pode empurrar o Android para o Headwind (R8) (#54, #48).
7. **Escala máxima por instância** a testar para OpenUEM e Fleet (#54).
8. **Modelo de papéis no painel:** como delegar acesso por secretaria dentro de um tenant, já que Fleet Free e OpenUEM não têm papéis por tenant (#54).
