# Avaliação por IA: consistência entre spec, plano, tarefas e ADR

Data: 2026-12-17. Roteiro: R8 de `laboratorio/avaliacao-de-qualidade` (CA8). Avaliador: agente de IA, sem execução de código do produto. Esta avaliação não bloqueia o CI.

## 1. Escopo e limites

| Item | Cobertura |
|---|---|
| `AGENTS.md`, `docs/specs/ROADMAP.md`, `docs/adr/README.md` | Leitura integral |
| 36 ADRs em `docs/adr/*/` presentes no início da sessão | Leitura integral |
| 6 ADRs criados em 17/12/2026 durante a sessão (`aplicativos/confianca-icp-brasil-por-finalidade`, `estacao/kerberos-spn-sem-cname`, `laboratorio/avaliacoes-de-qualidade-no-github-actions`, `seguranca/wazuh-5-agpl`, `servidores/dns-filtro-blocky`, `servidores/gerenciador-de-senhas-vaultwarden`) e a mudança de status do ADR de minisign para `Aceito` | Leitura integral. Total atual: 42 ADRs |
| 32 `spec.md` | Leitura integral |
| 32 `plan.md` e 32 `tasks.md` | Busca dirigida por termos (Firefox, LibreOffice, OnlyOffice, Collabora, Terraform, "duas edições", Windows remoto, VM, issues #61 a #69, contratos, osquery, cosign) mais leitura parcial. Não foram lidos linha a linha. Uma contradição que só exista dentro de um plano e não use esses termos pode ter passado. |
| Issues do GitHub | Não consultadas (sem rede). Toda afirmação sobre o conteúdo de issue vem do que as specs e ADRs dizem. |
| Mudanças concorrentes | Outras frentes editaram o repositório durante a avaliação (20 arquivos de `docs/` mais novos que o início da leitura). Todos os `arquivo:linha` de `spec.md` e de ADR foram recomparados com a leitura original, e os de `plan.md` citados foram relidos. Cinco linhas de `spec.md` mudaram de texto sem mudar de posição (`beta-apps-artcraft` 28, `edicoes-e-ambiente-grafico` 32, `laboratorio-e-benchmarks` 34 e `avaliacao-de-qualidade` 54 e 55), e nenhuma afeta um achado. |
| Desvio do contrato | Rodei `git status --short` uma vez, só leitura, para entender por que os arquivos mudavam. Não rodei nenhum outro comando git e não escrevi fora de `lab/resultados/avaliacoes/`. |

O validador `python3 ferramentas/docs/validar.py` passou sem erro nem aviso no início da avaliação (32 specs, 36 ADRs). Ele confere estrutura e links, e não pega nenhum dos achados abaixo.

Os números de linha foram conferidos contra os arquivos no dia 2026-12-17. Quando o achado depende de uma ausência (por exemplo, nenhum `tasks.md` cita o CA), a coluna de referência diz como a ausência foi verificada.

## 2. Resumo

| Severidade | Quantidade |
|---|---|
| Alta | 6 |
| Média | 17 |
| Baixa | 16 |
| Total | 39 |

Alta aqui significa: duas fontes de verdade dão ordens opostas a quem implementa, ou um texto vigente repete uma decisão revogada pelo dono.

## 3. Restos de decisões revogadas

| Decisão | Resultado da busca | Achados |
|---|---|---|
| Duas edições, agora três | Resíduos em texto normativo e em listas de dependência | C07, C08, C10 |
| Firefox | Um resíduo normativo e três menções de teste ou de contexto | C01, C21 |
| LibreOffice como plano B | Nenhum. Todas as ocorrências em `docs/` são "régua de laboratório", exclusão por varredura (`beta-apps-artcraft` CA1, `beta-workspace` CA2) ou nota de revogação (`docs/specs/aplicativos/beta-apps-artcraft/plan.md:22`) | Nenhum |
| OnlyOffice e Collabora | Nenhum. Aparecem só em listas de exclusão (`docs/specs/servidores/beta-workspace/spec.md:18`, `:31`, `:61`) | Nenhum |
| Terraform | Nenhum. As menções restantes são exclusão explícita (`docs/specs/gestao/configuracao-como-codigo/plan.md:50`) ou contexto de licença (`docs/adr/produto/politica-de-licencas-osi-fsf.md:9`). O ADR de OpenTofu continua `Proposto`, ver C09 | C09 |
| ReactOS: ajuda ao projeto | Um resíduo normativo no contexto da spec | C03 |
| Windows remoto e VM | Três resíduos | C02, C05 |

## 4. Achados

### 4.1 Contradições com decisão `Aceito` ou revogada

| Id | Sev. | Lado A (arquivo:linha) | Lado B (arquivo:linha) | O que diz cada lado | Sugestão |
|---|---|---|---|---|---|
| C01 | Alta | `docs/specs/estacao/navegador-gerenciado/spec.md:5` | `docs/adr/estacao/chromium-navegador-padrao.md:12`, `docs/specs/estacao/navegador-gerenciado/spec.md:24`, `docs/specs/estacao/navegador-gerenciado/plan.md:21` | A: "O Firefox ESR fica como exceção por perfil, para sistema legado". B: o Firefox ESR não é usado, "não há exceção por perfil", e a própria R12 da mesma spec repete isso. O Contexto da spec contradiz a spec. | Reescrever a linha 5 como história: "O Firefox ESR foi considerado e descartado pelo dono em 16/12/2026". |
| C02 | Alta | `docs/specs/hardware/hardware-e-obsolescencia/spec.md:20`, `docs/specs/hardware/hardware-e-obsolescencia/plan.md:32` | `docs/adr/aplicativos/compatibilidade-windows-wine.md:12`, `docs/specs/aplicativos/compatibilidade-windows/spec.md:13` | A: o status de periférico "via VM ou acesso remoto" é um dos três valores da matriz `perifericos.yaml`, e biometria, ponto, catraca e câmera ficam "em convivência por VM ou acesso remoto". B: Windows remoto e VM Windows não são usados, mesmo com licença, e nenhum registro pode apontar para esse caminho. | Trocar o valor por "convivência em máquina Windows" e alinhar R11 e o esquema do plano ao degrau 4 da escada. |
| C03 | Alta | `docs/specs/aplicativos/compatibilidade-windows/spec.md:4` | `docs/adr/aplicativos/compatibilidade-windows-wine.md:12`, `docs/specs/aplicativos/compatibilidade-windows/spec.md:12`, `docs/specs/aplicativos/compatibilidade-windows/plan.md:7` | A: o ReactOS é laboratório "e a Beta abre issues e ajuda o projeto, acompanhando o que ele faz". B: "A Beta não abre issues nem faz contato com o projeto ReactOS" (decisão posterior do dono). Três arquivos corretos e um Contexto desatualizado na mesma spec. | Corrigir a linha 4 para "só acompanha e testa internamente". |
| C04 | Alta | `docs/specs/gestao/beta-control-uem/spec.md:15`, `docs/specs/gestao/beta-control-uem/plan.md:24`, `docs/specs/gestao/inventario-auditoria-lgpd/spec.md:13`, `docs/specs/gestao/inventario-auditoria-lgpd/plan.md:18` | `docs/adr/gestao/agente-beta-em-rust.md:18`, `docs/specs/gestao/agente-beta/spec.md:25`, `docs/specs/gestao/agente-beta/plan.md:142` | A: os dois agentes residentes são osquery e Wazuh, e o osquery é a única fonte de inventário. B: o BETA Agente substitui o osquery como residente e o inventário migra para os coletores dele (marcado como proposta, depende da medição T3). Quem lê só `inventario-auditoria-lgpd` implementa o osquery e quem lê `agente-beta` implementa outro coletor. O contrato `beta.telemetria/v1` tem categorias `inventario.*`, então as duas fontes existem no papel. | Registrar na spec de A que a fonte de inventário depende da decisão T3 de `agente-beta`, ou fechar a decisão e atualizar A. Enquanto isso, citar uma só vez (no dono do contrato). |
| C05 | Média | `docs/adr/produto/custo-zero-de-licenca.md:20` | `docs/adr/aplicativos/compatibilidade-windows-wine.md:12` | A: "Licenças Microsoft para Windows remoto são custo da prefeitura e só valem quando ela já as tem". B: Windows remoto não é usado em nenhum caso. A consequência de A cita como base o ADR B, que a nega. | Reescrever como "Licenças Microsoft das máquinas em convivência são da prefeitura". Também `docs/specs/estacao/navegador-gerenciado/spec.md:53` menciona "VM para IE/ActiveX" no escopo da compatibilidade, que não existe. |
| C06 | Alta | `docs/specs/seguranca/cadeia-de-software-segura/spec.md:18`, `docs/specs/seguranca/cadeia-de-software-segura/plan.md:36`, `docs/specs/seguranca/cadeia-de-software-segura/tasks.md:9` | `docs/adr/gestao/assinatura-minisign-e-segredos-age.md:12`, `:15`, `docs/specs/gestao/configuracao-como-codigo/plan.md:50` | A: toda release é assinada com cosign, e a tarefa T3 testa "cosign keyless" (Fulcio e Rekor públicos). B: o cosign keyless "não é usado" porque grava metadados no Rekor público, e o ADR passou a `Aceito` pelo dono em 17/12/2026 (estava `Proposto` quando a avaliação começou). Hoje a spec de A contradiz decisão aceita. A pergunta 4 da própria spec (`:65`) ainda trata como aberto o que o dono fechou. | Reescrever R6 e T3 de A para "cosign com chave própria ou TUF próprio", se a cadeia de imagens OCI continuar em cosign, e dizer qual ferramenta assina o quê (minisign: pacote do tenant e ponteiro de canal; cosign com chave local: imagem OCI). Decisão D2. |

### 4.2 Edições (duas, agora três) e Escolar

| Id | Sev. | Lado A | Lado B | O que diz cada lado | Sugestão |
|---|---|---|---|---|---|
| C07 | Média | `docs/specs/hardware/hardware-e-obsolescencia/spec.md:10`, `:50`, `docs/specs/hardware/hardware-e-obsolescencia/plan.md:40` | `docs/adr/estacao/edicoes-lite-comum-escolar.md:12`, `docs/adr/estacao/duas-edicoes-lite-e-comum.md:5` | A: R1 se apoia "na decisão das duas edições" e a lista de dependências cita o ADR substituído como fonte do piso. B: o ADR foi substituído e há três edições. A spec de hardware não tem piso para a Escolar. | Citar o ADR vigente e acrescentar o piso da Escolar (herda o do desktop que usar, segundo `base-e-build/spec.md:16`). |
| C08 | Baixa | `docs/specs/laboratorio/laboratorio-e-benchmarks/spec.md:55`, `docs/specs/laboratorio/laboratorio-e-benchmarks/plan.md:73`, `docs/specs/setores/perfil-escola/spec.md:51`, `:64`, `docs/specs/setores/perfil-escola/plan.md:42`, `docs/specs/setores/perfil-escola/tasks.md:16`, `docs/specs/servidores/dns-e-filtragem/spec.md:63` | `docs/adr/estacao/duas-edicoes-lite-e-comum.md:5` | Sete lugares citam o ADR substituído como fonte vigente. Em `perfil-escola` pedem "atualizar o ADR para três edições", o que já foi feito pelo ADR novo (a atualização virou substituição). | Trocar as citações pelo ADR novo e fechar a tarefa T7b. |
| C10 | Média | `docs/specs/estacao/edicoes-e-ambiente-grafico/plan.md:54`, `docs/specs/servidores/dns-e-filtragem/spec.md:63` | `docs/adr/estacao/edicoes-lite-comum-escolar.md:12`, `docs/specs/setores/perfil-escola/spec.md:12` | A: a Escolar "é configuração (perfil e DNS) sobre um desktop já testado" e, na pergunta aberta do DNS, "perfil de uso sobre a edição Comum". B: a Escolar é uma edição própria (ADR Aceito, e o AGENTS e o README dizem "três edições"). A pergunta 2 do DNS ainda trata como aberto o que o ADR já decidiu. | Dizer uma vez qual é a definição operacional (edição = rótulo de imagem e política, perfil = pacote de uso) e remover a pergunta 2 do DNS. |
| C11 | Baixa | `docs/specs/estacao/edicoes-e-ambiente-grafico/spec.md:15` | `docs/specs/estacao/edicoes-e-ambiente-grafico/spec.md:48`, `:49` | R2 lista GNOME e COSMIC entre os candidatos da Comum, e o Fora de escopo exclui COSMIC como padrão e GNOME como desktop. | Retirar os dois da lista de R2 ou explicar que são só medição de referência. |

### 4.3 Dependência de decisão `Proposto` por decisão `Aceito`

O achado C12 (ADR de minisign ainda `Proposto`) foi retirado: o dono aceitou o ADR em 17/12/2026, durante a avaliação.

| Id | Sev. | Lado A | Lado B | O que diz cada lado | Sugestão |
|---|---|---|---|---|---|
| C09 | Média | `docs/adr/servidores/workspace-na-versao-1.md:12`, `docs/adr/identidade/servidor-de-dominio-ucs.md:12`, `docs/specs/gestao/configuracao-como-codigo/spec.md:27` | `docs/adr/gestao/opentofu-em-vez-de-terraform.md:5` | Dois ADRs `Aceito` e uma spec que fixa o 1.0 exigem módulos OpenTofu. O ADR que escolhe OpenTofu em vez de Terraform está `Proposto`. | Pedir ao dono a aceitação do ADR (decisão D3), já que a escolha original dele era Terraform. |

### 4.4 Contratos e fontes duplicadas

| Id | Sev. | Lado A | Lado B | O que diz cada lado | Sugestão |
|---|---|---|---|---|---|
| C13 | Média | `AGENTS.md:14` | `docs/specs/ROADMAP.md:34`, `docs/specs/aplicativos/compatibilidade-windows/spec.md:14`, `docs/specs/laboratorio/bancada-x86/spec.md:12`, `docs/specs/laboratorio/pendrives-de-teste/spec.md:15` | A: "Hoje são três" contratos entre módulos. B: há pelo menos mais quatro contratos com dono declarado: `beta.telemetria/v1` (agente-beta), `compat-db`, `beta.bancada/v1` e `beta.pendrive/v1`. A regra "um contrato, um dono" existe, mas a lista que um agente consulta está incompleta. | Atualizar a lista do AGENTS.md, ou dizer que a lista cobre só os contratos entre domínios e mover os demais para os respectivos domínios. |
| C14 | Média | `docs/specs/estacao/travas-shadow-ti/spec.md:27` | `docs/specs/gestao/inventario-auditoria-lgpd/spec.md:13` | A: a "única fonte" de inventário de software é "osquery/Fleet ou syscollector do Wazuh". B: o Wazuh "não é uma segunda fonte de inventário". A frase de A admite as duas fontes que B proíbe. | Alinhar A à decisão do dono do contrato (C04). |
| C15 | Média | `docs/specs/gestao/inventario-auditoria-lgpd/spec.md:17` | `docs/specs/seguranca/deteccao-e-resposta/spec.md:26`, `docs/specs/servidores/dns-e-filtragem/spec.md:20` | A é dona da política de retenção (90 dias e 12 meses). B repete os mesmos números sem referenciar. O DNS define outros prazos (30 dias identificável e 13 meses agregado) sem dizer que são exceção à tabela do dono. | Em B, trocar os números por referência a A e registrar o DNS como exceção explícita. |
| C16 | Média | `docs/specs/gestao/inventario-auditoria-lgpd/spec.md:19` | `docs/adr/gestao/telemetria-de-todo-o-parque.md:12`, `docs/specs/gestao/beta-control-uem/spec.md:13` | A: "Nenhuma telemetria da distro vai à Fundação por padrão". B: a Fundação vê dados agregados e anônimos, por um painel agregado somente leitura. Agregado anônimo ainda é um fluxo de dados à Fundação, então "nenhuma" é mais forte do que o desenho. | Reescrever A como "nenhum dado individual; só agregado anônimo por contagem" e ligar à decisão do ADR (que está `Proposto` nas regras de dados). |
| C17 | Baixa | `docs/specs/estacao/base-e-build/spec.md:18` | `docs/specs/seguranca/cadeia-de-software-segura/spec.md:64` | Dois prazos de correção de CVE crítico em lugares diferentes: 72 horas para pacote substituído (A) e 7 dias para exceção de CVE (B). Não há tabela única que diga qual vale para cada caso. | Criar uma tabela de SLA em uma das duas specs e referenciar. |
| C18 | Média | `docs/specs/seguranca/cadeia-de-software-segura/spec.md:20` | `docs/adr/estacao/base-da-distro.md:12` | A fixa `debsecan` como gate de release das imagens. B diz que a base (Debian 13, Fedora bootc ou AlmaLinux 10) ainda não foi escolhida. O gate vale só para uma das três candidatas. | Escrever o requisito em termos de "scanner de vulnerabilidade da base" e deixar `debsecan` como instância do Debian. |
| C19 | Baixa | `docs/specs/gestao/agente-beta/plan.md:99` | `docs/specs/gestao/agente-beta/spec.md:19` | O plano descarta `saude.recursos`, depois `saas.*` e por último `inventario.*`. A spec diz só `saude.recursos` e depois `inventario.*`, sem dizer onde fica `saas.*`. | Acrescentar `saas.*` à R7. |

### 4.5 Escopo entre domínios e referências

| Id | Sev. | Lado A | Lado B | O que diz cada lado | Sugestão |
|---|---|---|---|---|---|
| C20 | Média | `docs/specs/estacao/instalador-e-provisionamento/spec.md:15`, `docs/adr/estacao/instalador-pergunta-o-uso.md:12` | `docs/specs/setores/perfil-saude-e-assistencia/spec.md:11`, `:25`, `docs/specs/setores/perfil-escola/spec.md:12`, `:13` | A: o catálogo tem 39 perfis em 10 famílias e 27 módulos (conferido em `config/nucleo/perfis.yaml`: 39 perfis, 27 módulos, 10 famílias). Só a família saúde tem seis perfis (`saude`, `hospital-assistencial`, `hospital-imagem`, `laboratorio-clinico`, `farmacia-almoxarifado`, `regulacao-samu`), e educação tem quatro. B: as specs setoriais descrevem "dois perfis" (Saúde e Assistência, com 3 e 2 papéis) e "o perfil Escola com 3 papéis". Papel e perfil são conceitos diferentes e nenhuma das duas specs diz como um mapeia no outro. | Dizer em cada spec setorial quais perfis do catálogo cobre e se "papel" é módulo ou perfil. |
| C21 | Baixa | `docs/specs/servidores/dns-e-filtragem/spec.md:31`, `docs/specs/servidores/dns-e-filtragem/tasks.md:10`, `docs/specs/estacao/travas-shadow-ti/plan.md:84` | `docs/adr/estacao/chromium-navegador-padrao.md:12` | Testes de contorno de DoH previstos no Firefox, navegador que a Estação não instala. Não é decisão revogada que volta, é teste de um alvo inexistente. | Trocar por "Chromium" nos três lugares. |
| C22 | Baixa | `docs/specs/gestao/agente-beta/spec.md:21`, `:58`, `docs/specs/gestao/extensao-navegador/spec.md:63` | `docs/specs/estacao/kit-windows/spec.md:1` | Três linhas listam `estacao/kit-windows-convivencia` como dependência de spec. Esse nome é do ADR. A spec chama-se `estacao/kit-windows`. | Corrigir o caminho. |
| C23 | Baixa | `docs/specs/estacao/kit-windows/spec.md:71` | `docs/specs/aplicativos/compatibilidade-windows/spec.md:10` | A cita "degrau 5" da escada. A escada de B tem cinco degraus numerados de 0 a 4. | Trocar por "degrau 4 (convivência)". |
| C24 | Baixa | `docs/specs/estacao/kit-windows/spec.md:5` | `docs/adr/estacao/kit-windows-convivencia.md:22` | A: a pesquisa da spec "encontrou ainda que o Windows 10 saiu de suporte, o que a ADR não menciona". B: a ADR menciona, em consequência. | Retirar a frase de A. |
| C25 | Média | `docs/specs/servidores/servidor-de-aplicacao/spec.md:43`, `docs/specs/servidores/servidor-de-aplicacao/plan.md:102`, `docs/specs/servidores/dns-e-filtragem/spec.md:51` | `docs/specs/servidores/servicos-de-base/spec.md:12` | A diz que arquivos, impressão, DHCP, PXE e espelho "precisam de spec própria" e que o DHCP está "sem spec dona". B é essa spec, e `servicos-de-base` define o DHCP (R3). Quem lê A procura uma spec que já existe. | Trocar as três frases por referência a `servidores/servicos-de-base`. |
| C26 | Baixa | `docs/specs/servidores/beta-workspace/spec.md:67` | `docs/specs/ROADMAP.md:46` | A: "a onda 5 do ROADMAP precisa ser revista". B: o Workspace já está na Onda 3 e aponta para o ADR da 1.0. | Retirar a frase. |
| C27 | Média | `AGENTS.md:59`, `docs/specs/ROADMAP.md:64` | `docs/specs/gestao/agente-beta/spec.md:5`, `docs/specs/estacao/kit-windows/spec.md:5`, `docs/specs/laboratorio/pendrives-de-teste/spec.md:4`, `:41`, `:42`, `:43`, `docs/adr/laboratorio/pendrives-de-teste-bootaveis.md:19`, `docs/specs/estacao/instalador-e-provisionamento/plan.md:57`, `docs/specs/identidade/servidor-de-identidade/spec.md:20` | A: as issues de discussão vão de #1 a #60. B: citam #61, #62, #64, #65, #66, #67, #68 e #69 como origem de decisão e pergunta. Não foi possível confirmar no GitHub (sem rede), e os dois lados não podem estar certos. | Ampliar a faixa no AGENTS e no ROADMAP, ou dizer o que são as issues acima de #60. |
| C28 | Média | `docs/specs/aplicativos/compatibilidade-windows/spec.md:4`, `docs/adr/aplicativos/compatibilidade-windows-wine.md:6` | `AGENTS.md:59` | A: as issues #25, #35, #37 e #34 "não têm comentário Decisão do dono". O ADR de A é `Aceito` e cita #25 e #37 como fonte. B: a regra do repositório é registrar primeiro o comentário "Decisão do dono" e só então o ADR. Os dois lados não se conciliam, a menos que a decisão tenha vindo de outro canal (o ADR cita "perguntas 3 e 18"). | Registrar nas issues o comentário retroativo, ou dizer no ADR que a decisão veio das rodadas de pergunta. |
| C29 | Baixa | `docs/adr/README.md:87` | `docs/adr/laboratorio/pendrives-de-teste-bootaveis.md:1`, `:5` | O índice mostra "um por distro candidata" e status "existência dos pendrives; formato e conteúdo". O ADR tem outro título ("Pendrive universal") e outro status ("um pendrive universal; edições Lite e Comum"). O nome do arquivo ainda diz "pendrives". | Regerar o índice a partir dos ADRs. |
| C30 | Baixa | `docs/specs/laboratorio/laboratorio-e-benchmarks/spec.md:35` | `lab/resultados/` | A cita `lab/resultados/rodada-1b/`. O diretório não existe (só `rodada-1/`). Verificado com `ls`. | Corrigir o caminho ou criar a pasta. |

### 4.6 Rastreabilidade e estado das tarefas

| Id | Sev. | Referência | O que foi verificado | Sugestão |
|---|---|---|---|---|
| C31 | Média | `docs/specs/*/*/tasks.md` (769 tarefas) | Só 2 tarefas estão marcadas `[x]` (`extensao-navegador` T15 e uma de `dns-e-filtragem`). O repositório já tem código e resultados em `alicerce/agente/`, `alicerce/extensao-navegador/`, `estacao/windows/`, `lab/resultados/rodada-1/`. Os `tasks.md` não dizem o que existe, então não servem como estado do trabalho. | Atualizar os `tasks.md` na mesma PR que muda o código, ou gerar o estado a partir de `testar.sh`. |
| C32 | Média | `docs/specs/*/*/spec.md` e `tasks.md` | Por busca de texto, dos 368 CAs das 32 specs, 179 aparecem em algum `tasks.md`. Onze specs não citam nenhum CA nas tarefas: `aplicativos/beta-apps-artcraft`, `aplicativos/certificados-e-assinatura`, `aplicativos/compatibilidade-windows`, `estacao/edicoes-e-ambiente-grafico`, `estacao/instalador-e-provisionamento`, `estacao/politicas-da-estacao`, `hardware/hardware-e-obsolescencia`, `laboratorio/laboratorio-e-benchmarks`, `produto/governanca-e-licencas`, `produto/operacao-gerenciada`, `setores/perfil-escola`. A busca é por regex, então formato fora do padrão `CA<n>` conta como ausente. | Adotar `Resultado: CAn` em todas as tarefas, que é o que R2 da spec de avaliação já exige. |
| C33 | Baixa | `docs/specs/estacao/base-e-build/spec.md:28`, `:29`, `:45`, `:46`, `docs/specs/hardware/hardware-e-obsolescencia/spec.md:21`, `docs/specs/laboratorio/laboratorio-e-benchmarks/spec.md:27`, `:28`, `:42`, `docs/specs/servidores/beta-workspace/spec.md:14`, `:39`, `:40`, `docs/specs/servidores/dns-e-filtragem/spec.md:25`, `:26`, `:39`, `:40`, `docs/specs/estacao/edicoes-e-ambiente-grafico/spec.md:14`, `:43`, `:44` | Requisitos e critérios fora da ordem numérica (R15 antes de R14, R16 antes de R2, CA14 antes de CA13 e assim por diante). A numeração estável é o que R2 da avaliação de qualidade pede, mas a ordem torna a leitura e a revisão por diff mais difíceis. | Reordenar sem renumerar. |

### 4.7 Documentos de contrato e pessoas

| Id | Sev. | Referência | O que foi verificado | Sugestão |
|---|---|---|---|---|
| C34 | Baixa | `AGENTS.md:31` | A lista de componentes de `alicerce/` omite `agente`, `extensao-navegador` e `senhas`, que existem em disco. A tabela também não lista `estacao/windows` nem `ferramentas/avaliacao`. | Atualizar a tabela. |
| C35 | Baixa | `docs/adr/estacao/chromium-navegador-padrao.md:4` | A data do ADR é 2026-12-15, e a decisão no corpo (linha 12) é de 16/12/2026. O campo `Data` não acompanha a revisão. | Registrar a data da última revisão ou criar um ADR novo que substitua. |
| C36 | Baixa | `docs/specs/aplicativos/beta-apps-artcraft/spec.md:46`, `:29` | A linha 46 diz que a fidelidade "em relação ao Microsoft Word fica para a rodada 2", e o CA6 (linha 29) cita "64 de 88 iguais à contagem do Word". Há `lab/resultados/rodada-1/paginas_word.json`, então os 64 de 88 podem ter origem em contagem de páginas do Word. A spec não diz qual é a origem. | Dizer qual arquivo sustenta o 64 de 88 (isso é o R5 da avaliação de qualidade). |

### 4.8 ADRs aceitos em 17/12/2026 que as specs ainda não refletem

| Id | Sev. | Lado A | Lado B | O que diz cada lado | Sugestão |
|---|---|---|---|---|---|
| C37 | Alta | `docs/specs/servidores/dns-e-filtragem/spec.md:62`, `docs/specs/servidores/dns-e-filtragem/plan.md:32` | `docs/adr/servidores/dns-filtro-blocky.md:15` | A: a sugestão é AdGuard Home como padrão em P, M e escola, com Blocky só opção no porte G, e o plano o chama "candidato a padrão". B: ADR `Aceito` em 17/12/2026: o Blocky é o filtro padrão da edição servidor, com base em medição (Blocky cerca de 48 mil QPS, AdGuard Home entre 3,2 mil e 8,3 mil). | Reescrever a pergunta 1 como decidida, atualizar o plano e a tarefa T3 do DNS. |
| C38 | Média | `docs/specs/aplicativos/certificados-e-assinatura/spec.md:43`, `docs/specs/aplicativos/certificados-e-assinatura/plan.md:36` | `docs/adr/aplicativos/confianca-icp-brasil-por-finalidade.md:20`, `:16` | A: a política para driver proprietário é pergunta aberta ("nada foi decidido") e a confiança por finalidade está "pendente de ADR do dono". B: ADR `Aceito` em 17/12/2026: a Beta não redistribui drivers, publica guia, e as raízes ICP-Brasil entram só para autenticação e assinatura. | Fechar a pergunta, citar o ADR e conferir se R1 e R4 (`spec.md:10`, `:13`) dizem o mesmo. |
| C39 | Média | `docs/adr/servidores/gerenciador-de-senhas-vaultwarden.md:17`, `:18`, `:19` | `docs/specs/estacao/navegador-gerenciado/spec.md:15`, `:18`, `docs/specs/estacao/edicoes-e-ambiente-grafico/spec.md:27` | A: ADR `Aceito` impõe servidor Vaultwarden por tenant, extensão forçada em todas as edições e app desktop só na Comum, com `PasswordManagerEnabled=false` no Chromium. B: nenhuma spec menciona Bitwarden ou Vaultwarden (busca em `docs/specs`). A lista de extensões forçadas, as políticas do navegador e as edições não refletem a decisão, e não há spec nem tarefas para o servidor (só o estudo em `alicerce/senhas/`). | Abrir spec própria no domínio `servidores` e atualizar R3 e R6 do navegador. |
| C40 | Baixa | `docs/adr/estacao/kerberos-spn-sem-cname.md:12`, `docs/adr/seguranca/wazuh-5-agpl.md:12` | `docs/specs/estacao/navegador-gerenciado/spec.md:20`, `docs/specs/seguranca/deteccao-e-resposta/spec.md:19` | Dois ADRs `Aceito` de 17/12 não chegaram às specs: `DisableAuthNegotiateCnameLookup=true` só aparece no plano do navegador (`plan.md:70`), e a spec de detecção cita o Wazuh sem versão nem a obrigação de publicar modificações (AGPL). | Acrescentar um requisito em cada spec que cite o ADR. |

## 5. Decisões para o dono

As decisões abertas por este relatório estão no relatório final da sessão: D1 (C04, C14), D2 (C06, C18), D3 (C09), D5 (C16), D6 (C10, C20) e D8 (C27, C28).

## 6. Como reproduzir

```
cd /Users/jobs/Dev/3-betim/distro-estacao-beta
grep -rniE 'firefox' docs/adr docs/specs
grep -rniE 'duas[- ]edi|duas-edicoes' docs
grep -rniE 'via vm|windows remoto|acesso remoto' docs/adr docs/specs
grep -rn 'osquery' docs/specs/gestao
grep -rnE 'cosign|minisign' docs/specs docs/adr
grep -rnoE '#(6[1-9])\b' docs AGENTS.md
python3 ferramentas/docs/validar.py
```
