# Avaliação de consistência: todos os domínios (rodada 2)

- Data: 2026-12-18
- Commit avaliado: f79bc653 (lido em `.git/refs/heads/main`, sem rodar git; a árvore de trabalho pode ter mudanças não commitadas)
- Modelo ou comando: agente de IA (Kiro) em sessão, roteiro `ferramentas/avaliacao/perguntas/roteiros/consistencia.md`. Sem rede, sem Docker, sem escrita fora de `lab/resultados/avaliacoes/`. Rodei `python3 ferramentas/docs/validar.py` e scripts de contagem sobre o texto (Python local).
- Arquivos lidos: 179 arquivos em `docs/` e `AGENTS.md` foram abertos ou varridos; ver "Cobertura" para o que foi lido linha a linha e o que foi só varrido.
- Rodada anterior: `2026-12-17-consistencia.md` (39 achados, C01 a C40 sem C12).

## Resumo

| Severidade | Quantidade nova (N) | Abertos da rodada anterior |
|---|---|---|
| crítica | 0 | 0 |
| alta | 4 (N01 a N04) | 0 |
| média | 10 (N05 a N14) | 3 (C14, C31, C32; C28 não é verificável sem rede) |
| baixa | 7 (N15 a N21) | 5 (C11, C18, C24, C33, C35) |

Total novo: 21. Abertos da rodada anterior: 9 dos 39 (C11, C14, C18, C24, C28, C31, C32, C33, C35), com 30 fechados. Detalhe na seção "Achados da rodada anterior".

Nenhum achado é "crítica" porque nenhuma ADR *Aceito* de domínio de produto é contrariada por um texto normativo vigente. Os quatro "alta" são: um limite de projeto (2 agentes) que as decisões novas estouram, o validador do repositório falhando, a quarta edição em conflito com textos que dizem "três", e números de RAM do Wazuh que mudam o dimensionamento.

## Decisões revogadas: resultado da busca

| Decisão | Resultado | Achados |
|---|---|---|
| Duas edições | Só em contexto histórico (ADR substituída, textos "decidiu primeiro duas edições") e em um resíduo normativo: `docs/adr/estacao/visual-inspirado-no-zorin.md:19` | N14 |
| Escolar com imagem própria | Nenhum resíduo. D33 está refletida em ADR, `edicoes-e-ambiente-grafico` R1, `instalador-e-provisionamento` R16 e `perfil-escola` R1. A Workstation tem imagem própria por decisão distinta e declarada | Nenhum |
| Trivy | Só como exclusão (`cadeia-de-software-segura/spec.md:5`, `plan.md:34`, `:46`, `:78`) | Nenhum |
| cosign keyless | Só como exclusão (`cadeia-de-software-segura/tasks.md:9`, `spec.md:75`, `plan.md:36`, `configuracao-como-codigo/plan.md:50`). O risco está na ADR de minisign, que não foi atualizada | N09 |
| GitHub Models | Só em `docs/adr/laboratorio/avaliacoes-por-ia-e-meta-do-scorecard.md:12`, como decisão revisada. Nenhum workflow, script ou spec o usa (busca em `.github/`, `ferramentas/`, `docs/`) | Nenhum |
| Live no pendrive | A ADR e a spec dizem "sem live", mas o plano usa `dmsquash-live`, `live-boot` e "raiz live" | N15 |
| Redis | Só como remoção (`servidor-de-aplicacao/plan.md:111`, `tasks.md:19`, ADRs do Fleet e do Dokploy) | Nenhum |
| MinIO | Só como exclusão (`servidor-de-aplicacao/plan.md:112`, `docs/adr/servidores/dokploy-nucleo-compilado-pela-beta.md:19`) | Nenhum |
| AWX | Nenhuma ocorrência. Só `ansible-core` em modo local | Nenhum |
| Firefox, LibreOffice, OnlyOffice, Collabora, Terraform, Windows remoto e VM | Só exclusões, testes de ausência e nota de revogação | Nenhum |

## Achados novos

Ids `N01` a `N21`. Cada linha cita os dois lados com `arquivo:linha`, conferidos no dia.

### Alta

| # | Lado A (arquivo:linha) | Lado B (arquivo:linha) | O que diz cada lado | Sugestão |
|---|---|---|---|---|
| N01 | `docs/specs/gestao/beta-control-uem/spec.md:15`, `docs/specs/gestao/beta-control-uem/plan.md:51-55`, `docs/adr/gestao/beta-control-uem-multiplataforma.md:12` | `docs/adr/gestao/agente-beta-em-rust.md:12`, `:18`, `docs/adr/gestao/osquery-ate-a-medicao-t3.md:12`, `docs/specs/gestao/agente-beta/spec.md:26` | A: no máximo 2 agentes residentes por estação Linux, e a tabela do plano os lista como osquery e, na Comum, Wazuh (Lite só osquery). B: o BETA Agente é "o agente principal da estação" (ADR Aceito) e o osquery continua até a medição T3 (ADR Aceito (delegado)). Até a T3, a Comum tem osquery, Wazuh e BETA Agente (3), e o painel Fleet Free acrescenta o fleetd/orbit (`gestao/fleet-free-compilado-pela-beta`). A R13 do agente diz "nunca passa de 2" sem dizer como. A ADR do agente só mantém 2 se o osquery sair, o que a ADR delegada adia | Registrar a contagem real por edição (orbit com osqueryd conta como um ou dois?) e decidir qual dos três não roda até a T3, ou subir o limite por ADR com medição (a T22 de `beta-control-uem/tasks.md:41` já prevê isso). Hoje a CA3 de `beta-control-uem` (soma de 46 MB) não inclui o BETA Agente |
| N02 | `docs/specs/ROADMAP.md:73`, `:21`, tabela das ondas | `docs/specs/servidores/imagem-do-servidor/spec.md:1`, `alicerce/servidor/imagem/README.md` | A: "Resumo (34 specs): 28 + 5 + 1". A tabela tem 35 linhas e há 36 diretórios de spec. `servidores/imagem-do-servidor` não está no ROADMAP. A Workstation tem estado "desenho e políticas por perfil com teste estático", que não é um dos quatro valores definidos nas linhas 68 a 71. B: o validador falha com 2 erros: "spec fora do ROADMAP: servidores/imagem-do-servidor" e "link quebrado em alicerce/servidor/imagem/README.md: ESTUDO.md" (rodado hoje, `python3 ferramentas/docs/validar.py`) | Incluir a spec na Onda 3, recontar o resumo (36), enquadrar a Workstation em "protótipo provado em contêiner" ou "só documento", e criar `alicerce/servidor/imagem/ESTUDO.md` ou corrigir o link. O validador roda em `make validar` e em `ci/testar.sh:43`, então a área de docs falha hoje |
| N03 | `docs/specs/estacao/edicoes-e-ambiente-grafico/spec.md:48` ("qualquer quarta edição" fora de escopo), `README.md:3`, `docs/specs/estacao/navegador-gerenciado/spec.md:40`, `docs/specs/estacao/travas-shadow-ti/spec.md:28` ("três edições") | `docs/specs/estacao/edicao-workstation/spec.md:5`, `docs/adr/estacao/edicao-workstation.md:9`, `:15`, `config/nucleo/padroes.yaml:5`, `docs/specs/ROADMAP.md:21` | A: a distro tem três edições e uma quarta está fora de escopo. B: o dono decidiu em 17/12 que a Workstation existe (ADR, linha 15), a spec e o ROADMAP a tratam como edição, e `padroes.yaml` já aceita `workstation` em `edicoes.permitidas`, mas a ADR está *Proposto*. Também fere a regra do índice (`docs/adr/README.md:7`): uma ADR com parte decidida pelo dono (existência) e parte proposta (desenho) devia virar duas ADRs. A spec ainda cita "Decisão do dono" na R6 (`edicao-workstation/spec.md:18`) sobre ADR Proposto | Dividir a ADR (existência: *Aceito*; piso, imagem e exceções: *Proposto*), trocar "três edições" por "três edições mais a Workstation" nos 4 textos, e retirar "qualquer quarta edição" do fora de escopo. Decisão do dono: D-A abaixo |
| N04 | `docs/specs/servidores/imagem-do-servidor/plan.md:62`, `:66-72`, `docs/specs/servidores/imagem-do-servidor/spec.md:23` (R9) | `docs/adr/seguranca/wazuh-5-agpl.md:28`, `:33`, `docs/specs/seguranca/deteccao-e-resposta/spec.md:15` (R3) | A: o Wazuh 5 pede 3,3 a 3,5 GiB com heap de 1,5 GiB, o nó P com identidade, aplicação, DNS, gestão, Workspace e detecção é de 16 GiB, e R9 põe "todos os papéis" no nó P. B: a ADR mediu o indexador estável com heap de 768 MiB e 2,1 GiB, e diz que "o porte P deve usar o manager do consórcio"; R3 de detecção põe o SIEM de P no consórcio. Os números e o desenho de P divergem | Atualizar a tabela de dimensionamento com a rodada 6 da ADR (2,1 GiB) e tirar a detecção do nó P, ou dizer que é opção. A tabela é fonte de compra de hardware, então o erro custa dinheiro |

### Média

| # | Lado A (arquivo:linha) | Lado B (arquivo:linha) | O que diz cada lado | Sugestão |
|---|---|---|---|---|
| N05 | `docs/specs/estacao/base-e-build/spec.md:60`, `plan.md:53`, `docs/specs/estacao/travas-shadow-ti/spec.md:63`, `plan.md:50`, `docs/specs/estacao/instalador-e-provisionamento/spec.md:58`, `docs/specs/hardware/hardware-e-obsolescencia/spec.md:50`, `docs/specs/laboratorio/laboratorio-e-benchmarks/spec.md:55`, `plan.md:72`, `docs/specs/aplicativos/compatibilidade-windows/plan.md:45` (contexto) | `docs/adr/estacao/imutavel-preferido.md:5`, `:15` | A: cita `estacao/imutavel-preferido` como "(proposto)" em 8 lugares. B: *Aceito (delegado)* desde 17/12/2026 (D20). A rodada de 17/12 já pedia "Proposto tratado como decidido"; aqui o erro é o inverso | Trocar "(proposto)" por "(Aceito (delegado))" nos 8 lugares |
| N06 | `docs/specs/gestao/configuracao-como-codigo/plan.md:161`, `:208`, `tasks.md:50` | `docs/adr/gestao/commits-do-painel-assinados-por-bot.md:18` e `docs/specs/gestao/configuracao-como-codigo/spec.md:47`, `:77` | A: o plano e a tarefa T29 ainda usam o trailer `Requested-By` e tratam a assinatura do bot como "proposta, sujeita a confirmação". B: a ADR (D27, delegada) fixa `Solicitado-por`, e a spec da mesma feature já o usa. Spec e plano da mesma feature dizem coisas diferentes sobre o campo de um contrato | Trocar para `Solicitado-por` e citar a ADR no plano e na T29 |
| N07 | `docs/specs/estacao/politicas-da-estacao/spec.md:16` (R2), `tasks.md:7` (T3), `docs/specs/estacao/travas-shadow-ti/tasks.md:19` (T12), `docs/specs/gestao/configuracao-como-codigo/plan.md:96` (`usb: bloquear-por-padrao`) | `docs/adr/estacao/usb-armazenamento-somente-leitura.md:12`, `docs/specs/estacao/travas-shadow-ti/spec.md:21` (R9), `tasks.md:39` (T26) | A: "USB bloqueado por padrão", T12 "USB de armazenamento bloqueado". B: D23, armazenamento somente leitura por padrão, escrita por pedido à TI. Dentro de `travas-shadow-ti`, T12 e T26 se contradizem. Além disso, `travas-shadow-ti/modelo-de-ameacas.md:64` diz que na Escolar "o armazenamento nem entra", e `seguranca/defesa-contra-malware/spec.md:20-21` (R7 e R8) manda a Escolar varrer pendrive pelo `clamdscan`. A ADR D23 vale para todas as edições | Reescrever A com a redação de D23, e decidir (dono do perfil Escola) se a Escolar tem armazenamento só leitura ou nenhum. O valor do esquema do tenant (`plan.md:96`) muda um contrato |
| N08 | `docs/adr/estacao/prazo-de-saida-do-windows-10.md:18`, `:19` | `docs/specs/estacao/kit-windows/plan.md:72`, `spec.md:16` (R3), `:49` (CA2), `docs/specs/gestao/inventario-auditoria-lgpd/spec.md` (sem ocorrência) | A: o kit passa a exigir `JUSTIFICATIVA_ID` e `DATA_SAIDA` também para o Windows 10, e o inventário ganha os campos de prazo e justificativa. B: R3 e CA2 exigem os dois só no nível isolado (7 e XP), o plano lista "7, XP", e a spec de inventário não tem campo de prazo de saída (busca por "saída" e "DATA_SAIDA" sem resultado) | Estender R3, CA2 e a tabela do plano ao Windows 10, e acrescentar o campo à R do inventário |
| N09 | `docs/adr/gestao/assinatura-minisign-e-segredos-age.md:12` | `docs/adr/seguranca/cosign-com-chave-propria-para-imagens-oci.md:12`, `docs/adr/servidores/dokploy-nucleo-compilado-pela-beta.md:15` | A (*Aceito*): "Cosign com chave local não traz ganho sobre o minisign". B (*Aceito (delegado)*): imagens OCI usam cosign com chave própria, e o Dokploy e o Fleet seguem isso. Os papéis estão divididos na ADR B, mas a ADR A não aponta para B e fica lida como proibição | Acrescentar à ADR A uma consequência com a divisão de papéis e o link para B |
| N10 | `docs/specs/servidores/imagem-do-servidor/tasks.md:13` (T8) | `docs/specs/servidores/beta-workspace/tasks.md:30` (T26), `docs/specs/gestao/configuracao-como-codigo/spec.md` (dona do contrato) | Duas specs consumidoras pedem campos novos ao esquema do tenant: `rede_gestao_v4/v6` e `rede_cluster_v4` (servidor) e "faixa de NAT ou de gestão" (Workspace, hoje `BETA_FAIXA_NAT`). O dono do contrato (`configuracao-como-codigo`) não tem nenhum dos campos (busca em `docs` e `config/esquema` sem resultado), e os dois pedidos podem ser o mesmo conceito | Definir os campos uma vez na spec dona, e fazer as duas consumidoras só referenciarem |
| N11 | `docs/specs/identidade/servidor-de-identidade/spec.md:50` | `docs/specs/identidade/servidor-de-identidade/tasks.md` (sem "RH"), `docs/adr/identidade/governanca-de-identidade-minima-com-rh.md:12` | A: a governança mínima com folha "entra em tarefa própria (T-RH abaixo)". B: nenhum `tasks.md` do domínio tem T-RH nem a palavra "folha" (busca em todas as specs: só a linha 50). A decisão D13 não tem requisito, critério nem tarefa | Criar T-RH (e o requisito de PR aberto por bot) ou tirar a promessa da linha 50 |
| N12 | `docs/adr/servidores/gerenciador-de-senhas-vaultwarden.md:18-19`, `docs/specs/servidores/gerenciador-de-senhas/spec.md:12` (R3), `:13` (R4), `docs/specs/seguranca/defesa-contra-malware/spec.md:20-21` | `docs/adr/estacao/edicao-workstation.md:12` | A: a extensão vai "em todas as edições" (ADR) ou "em Comum, Lite e Escolar" (spec), o app desktop só na Comum; o antivírus trata Lite, Comum e Escolar. B: a Workstation é imagem sobre a Comum. Nenhum texto diz se herda o app desktop e o `clamdscan`. Também a CA6 da spec de senhas manda registrar a RAM do app em `edicoes-e-ambiente-grafico`, que não menciona o Bitwarden | Quando a Workstation for aceita, dizer em uma frase se herda da Comum |
| N13 | `docs/specs/estacao/politicas-da-estacao/spec.md` (nenhuma menção), `docs/adr/estacao/kerberos-spn-sem-cname.md:12` | `docs/specs/estacao/navegador-gerenciado/spec.md:60` (cita a ADR) | A ADR do Kerberos só está na lista de ADRs da spec do navegador, e a spec não tem requisito nem critério para `DisableAuthNegotiateCnameLookup` (só o plano, linha 70). Era o C40 da rodada anterior, reduzido, mas continua sem R/CA | Acrescentar R e CA ao navegador. Se preferir tratar como baixa, o risco é só de rastreio |
| N14 | `docs/adr/estacao/visual-inspirado-no-zorin.md:19` | `docs/adr/estacao/edicoes-lite-comum-escolar.md:12` | A: "o layout precisa existir nas duas edições". B: são três (e a Workstation, quatro). Único resíduo normativo de "duas edições" | Trocar por "em todas as edições" |

### Baixa

| # | Lado A (arquivo:linha) | Lado B (arquivo:linha) | O que diz cada lado | Sugestão |
|---|---|---|---|---|
| N15 | `docs/adr/laboratorio/pendrives-de-teste-bootaveis.md:12`, `docs/specs/laboratorio/pendrives-de-teste/spec.md:4` | `docs/specs/laboratorio/pendrives-de-teste/plan.md:7`, `:19`, `spec.md:19` (R10) | A: "sem sistema live" (D8). B: o plano usa kernel e initramfs live, `dmsquash-live` e `live-boot`, e R10 diz "a raiz é live, sem disco". O que D8 proíbe é um segundo sistema live separado, mas o texto não diz isso nas duas pontas | Definir "live" em uma linha ("sem sistema live separado; a raiz de cada candidata sobe em RAM") |
| N16 | `docs/specs/servidores/dns-e-filtragem/spec.md:60` | `docs/specs/servidores/dns-e-filtragem/spec.md:62` | A: "Pergunta 10 segue sem decisão". B: a pergunta 1 do mesmo arquivo foi decidida em 17/12 (Blocky) e a #51 P1 é a pergunta 10 | Apagar a linha 60 |
| N17 | `docs/adr/seguranca/wazuh-5-agpl.md:36-39`, `docs/adr/laboratorio/avaliacoes-de-qualidade-no-github-actions.md:6`, `:14` | `docs/adr/README.md:7` | A: a ADR *Aceito* do Wazuh traz as decisões T34, T36 e T37 "delegadas", e a ADR de avaliações é *Aceito (decisão do dono)* com parte D18 delegada. B: "Cada ADR tem um único status... cada parte vira uma ADR própria". Só UCS e pendrive estão como exceção | Mover T34/T36/T37 para uma ADR delegada própria ou listar a exceção no índice |
| N18 | `docs/specs/estacao/kit-windows/spec.md:5` | `docs/adr/estacao/kit-windows-niveis-por-versao.md:5`, `:10`, `:19` | A: "a ADR ... propõe os níveis" e "o Windows 10 saiu de suporte ... o que a ADR não menciona". B: a ADR é *Aceito (delegado)* e menciona o Windows 10 no contexto e nas consequências. É o C24 da rodada anterior, ainda aberto | Reescrever A como "a ADR aceita (por delegação) os níveis" e apagar a frase |
| N19 | `docs/adr/servidores/workspace-na-versao-1.md:19` | `docs/adr/servidores/workspace-sem-editor-nat-e-jitsi-por-oidc.md:15`, `docs/specs/servidores/beta-workspace/spec.md:63` | A: "é pergunta em beta-workspace" (escritório online sem LibreOffice). B: decidido por delegação: sem editor online no MVP | Atualizar a consequência de A com o link para B |
| N20 | `docs/specs/servidores/servicos-de-base/plan.md:17`, `docs/specs/servidores/imagem-do-servidor/plan.md:86` (Zot) | `docs/adr/servidores/dokploy-nucleo-compilado-pela-beta.md:18`, `docs/specs/servidores/servidor-de-aplicacao/tasks.md:20` (`registry:2`) | Dois registros OCI na edição servidor (Zot para espelho e instalação, `registry:2` para o rollback do Dokploy), sem texto que diga que são papéis diferentes | Registrar em `servidor-de-aplicacao/plan.md` por que o rollback não usa o Zot, ou unificar |
| N21 | `docs/specs/setores/perfil-saude-e-assistencia/spec.md:14` (R5, "Jitsi Meet, homologado") | `docs/adr/servidores/workspace-sem-editor-nat-e-jitsi-por-oidc.md:22` | A: videochamada no perfil Saúde é o Jitsi. B: só o papel `beta-gestor` recebe token e "não há convidados". Se a videochamada envolve alguém de fora do diretório, o desenho do Jitsi não a cobre. Sem prova de que seja o caso, fica como dúvida | Confirmar o caso de uso com o perfil Saúde |

## Dúvidas

- O fleetd/orbit conta como um agente residente ou dois (orbit mais osqueryd)? Sem isso, N01 não fecha. Evidência esperada: `alicerce/control/poc/ESTUDO.md`.
- O agente do Wazuh 5.x foi medido? A "referência de 46 MB" (osquery 20 MB mais Wazuh 26 MB, `gestao/beta-control-uem/spec.md:31`) vem de `lab/resultados/rodada-1/agentes.jsonl`, anterior à 5.0. A ADR do Wazuh 5 mede o servidor, não o agente. Não achei texto que prove a medição do agente 5.x.
- As issues #61 a #81 existem e têm "Decisão do dono"? Sem rede, o C28 (as issues #25, #34, #35 e #37 sem o comentário que `AGENTS.md` exige antes da ADR) não pode ser conferido.
- N21 depende de saber se o perfil Saúde precisa de convidado externo.

## Achados da rodada anterior

Conferência feita no texto atual dos arquivos citados. "Fechado" quer dizer que o trecho citado mudou e os dois lados passaram a concordar.

| Id | Estado | Evidência |
|---|---|---|
| C01 | Fechado | `navegador-gerenciado/spec.md:5` agora diz que o Firefox foi descartado em 16/12 |
| C02 | Fechado | `hardware-e-obsolescencia/spec.md:20` usa "em convivência (máquina Windows)" |
| C03 | Fechado | `compatibilidade-windows/spec.md:4`: "sem abrir issues nem contatar o projeto" |
| C04 | Fechado | ADR `gestao/osquery-ate-a-medicao-t3`, `beta-control-uem/spec.md:15`, `inventario-auditoria-lgpd/spec.md:13` e `agente-beta/spec.md:26` concordam (mas ver N01) |
| C05 | Fechado | `custo-zero-de-licenca.md:20` reescrito; "VM para IE" não existe mais |
| C06 | Fechado | `cadeia-de-software-segura/spec.md:18`, `:75`, `tasks.md:9` e ADR de cosign com chave própria |
| C07 | Fechado | `hardware-e-obsolescencia/spec.md:10` e `plan.md:40` citam a ADR de três edições e o piso da Escolar |
| C08 | Fechado | Nenhuma citação do ADR substituído como vigente (busca em `docs/specs`) |
| C09 | Fechado | ADR do OpenTofu agora é *Aceito (delegado)* |
| C10 | Fechado | D33 resolve; `edicoes-e-ambiente-grafico/plan.md:54` e `dns-e-filtragem/spec.md:63` concordam |
| C11 | **Aberto (baixa)** | `edicoes-e-ambiente-grafico/spec.md:15` (R2) ainda lista GNOME e COSMIC como candidatos, e a linha 49 exclui GNOME como desktop |
| C13 | Fechado | `AGENTS.md:14-22` lista os sete contratos, e `beta.pendrive/v2` está definido uma vez em `laboratorio/pendrives-de-teste` |
| C14 | **Aberto (média)** | `travas-shadow-ti/spec.md:27` (R15): "osquery/Fleet ou syscollector do Wazuh". A ADR `osquery-ate-a-medicao-t3` e `inventario-auditoria-lgpd/spec.md:13` dizem que o Wazuh não é segunda fonte |
| C15 | Fechado | `dns-e-filtragem/spec.md:20` declara a exceção à tabela de retenção, e `deteccao-e-resposta` não repete os números |
| C16 | Fechado | `inventario-auditoria-lgpd/spec.md:19` (R7) cita a ADR D34 |
| C17 | Fechado | Tabela única de prazos em `cadeia-de-software-segura/spec.md:31-35`, e `base-e-build/spec.md:18` a referencia |
| C18 | **Aberto, reduzido (baixa)** | `cadeia-de-software-segura/spec.md:20` (R8) e `:45` (CA5) fixam `debsecan` como gate, e a base (`estacao/base-da-distro`) segue *Proposto* com Fedora bootc e AlmaLinux entre os finalistas |
| C19 | Fechado | `agente-beta/spec.md:19` (R7) inclui `saas.*` |
| C20 | Fechado | `perfil-saude-e-assistencia/spec.md:10` (R1) mapeia para `saude` e `assistencia-social` e lista os outros cinco perfis da família como fora de escopo. O catálogo tem 39 perfis, 27 módulos e 10 famílias (conferido em `config/nucleo/perfis.yaml`) |
| C21 | Fechado | Nenhum teste de contorno em Firefox no DNS nem nas travas |
| C22 | Fechado | Os nomes de spec estão corretos (`estacao/kit-windows`) |
| C23 | Fechado | Nenhum "degrau 5" |
| C24 | **Aberto (baixa)** | `kit-windows/spec.md:5` ainda diz "o que a ADR não menciona", ver N18 |
| C25 | Fechado | `servicos-de-base/spec.md:4` é a spec dona e as três frases sumiram |
| C26 | Fechado | Frase da onda 5 removida |
| C27 | Fechado | `AGENTS.md:64` e `ROADMAP.md:76` dizem "#1 a #81" |
| C28 | **Aberto, não verificável** | `compatibilidade-windows/spec.md:4` ainda diz que as issues #25, #34, #35 e #37 não têm comentário "Decisão do dono". Sem rede |
| C29 | Fechado | O índice mostra "Pendrive universal de teste" com o status da ADR |
| C30 | Fechado | Nenhuma referência a `rodada-1b` |
| C31 | **Aberto, melhorou (média)** | 43 tarefas `[x]` de 861 (antes 2 de 769). `ROADMAP.md` diz "só documento" para 5 specs, e o restante só se confere por `testar.sh` |
| C32 | **Aberto, melhorou (média)** | 10 specs sem nenhum CA citado nas tarefas (antes 11): `beta-apps-artcraft`, `certificados-e-assinatura`, `compatibilidade-windows`, `edicoes-e-ambiente-grafico`, `instalador-e-provisionamento`, `politicas-da-estacao`, `hardware-e-obsolescencia`, `laboratorio-e-benchmarks`, `governanca-e-licencas`, `operacao-gerenciada`. 217 de 415 CAs aparecem em tarefas (antes 179 de 368). `perfil-escola` passou a citar CA |
| C33 | **Aberto (baixa)** | R ou CA fora de ordem em 12 specs: `base-e-build`, `edicoes-e-ambiente-grafico`, `instalador-e-provisionamento`, `kit-windows`, `travas-shadow-ti`, `hardware-e-obsolescencia`, `laboratorio-e-benchmarks`, `pendrives-de-teste`, `cadeia-de-software-segura`, `beta-workspace`, `dns-e-filtragem`, `servidor-de-aplicacao` |
| C34 | Fechado | A tabela de `AGENTS.md:36` lista `agente`, `extensao-navegador` e `senhas`, e inclui `estacao/windows` e `ferramentas/avaliacao` |
| C35 | **Aberto (baixa)** | `chromium-navegador-padrao.md:4` ainda tem Data 2026-12-15 com decisão de 16/12 |
| C36 | Fechado | `beta-apps-artcraft/spec.md:29` traz a evidência anotada (`paginas_word.json`) |
| C37 | Fechado | `dns-e-filtragem/spec.md:62` decidida; plano chama o AdGuard de "alternativa documentada" |
| C38 | Fechado | `certificados-e-assinatura/spec.md:40` cita a ADR, e a pergunta aberta sobre driver foi retirada |
| C39 | Fechado | Existe `servidores/gerenciador-de-senhas`, e `navegador-gerenciado/spec.md:15`, `:18` refletem a decisão (resta N12) |
| C40 | Fechado em parte | A spec de detecção cita Wazuh 5.x e AGPL (`deteccao-e-resposta/spec.md:19`). O Kerberos continua só no plano (N13) |

Saldo: 30 fechados, 9 abertos (3 deles com melhora ou redução). As causas dos 30 fechamentos são, em sua maior parte, as ADRs *Aceito (delegado)* de 17/12 e a edição das specs no mesmo dia.

## Cobertura

Lido linha a linha:
- `AGENTS.md`, `docs/specs/ROADMAP.md`, `docs/adr/README.md`.
- As 66 ADRs de `docs/adr/*/` (todas indexadas; o validador conta 66).
- `spec.md` integral de: `estacao/edicao-workstation`, `servidores/gerenciador-de-senhas`, `servidores/imagem-do-servidor`, `seguranca/defesa-contra-malware`, `estacao/travas-shadow-ti`.

Verificado por busca e por script (não lido linha a linha):
- Os demais 31 `spec.md` e os 36 `plan.md` e 36 `tasks.md`: busca dirigida por decisão (edições, Trivy, cosign, GitHub Models, live, Redis, MinIO, AWX, Firefox, USB, osquery, agentes residentes, Requested-By, imutável, Wazuh, Zot, perfis), conferência dos 39 achados anteriores nos trechos citados, contagem automática de `R`, `CA` e tarefas, ordem de numeração, e citação de CA em tarefas.
- `config/nucleo/perfis.yaml` e `padroes.yaml`: só contagem de perfis, famílias e módulos e a lista de edições.

Não coberto:
- Uma contradição que só exista dentro de um `plan.md` ou `tasks.md` e não use os termos buscados pode ter passado. Os alvos mais prováveis: `kit-windows/plan.md`, `agente-beta/plan.md`, `configuracao-como-codigo/plan.md` e `deteccao-e-resposta/plan.md`.
- Código e testes (`estacao/`, `alicerce/`, `config/`): só consultei o que as specs citam.
- Issues do GitHub (sem rede).
- Os `ESTUDO.md` e `RESULTADOS.md` citados como evidência (só o que os ADRs transcrevem).

## Decisões que só o dono toma

| Id | Decisão | Achados | Recomendação |
|---|---|---|---|
| D-A | Confirmar a Workstation (existência já decidida; desenho proposto: imagem própria, piso 16 GB, exceções por perfil, Mesa por padrão) | N03, N12 | Aceitar a existência e dividir a ADR. Manter o desenho como *Proposto* até uma imagem construída e uma medição em máquina real |
| D-B | Limite de agentes residentes: manter 2 ou aceitar 3 até a medição T3 | N01 | Manter 2. Na Lite (osquery e BETA Agente) já fecha; na Comum, tornar o agente do Wazuh dependente da medição T3 em vez de padrão, ou decidir qual dos três sai. Só subir o limite com medição |
| D-C | Liberar `/srv/dev` e namespaces de usuário no perfil `desenvolvimento`; teto de prazo de USB por perfil | N07 (indireto) | Aceitar `/srv/dev` com auditoria, mas só depois do teste em máquina real (CA8 da Workstation). Os tetos 30/30/90/7 dias servem como ponto de partida |
| D-D | Driver proprietário da NVIDIA por exceção com medição | N03 (indireto) | Aceitar a exceção por perfil, com medição antes (CA10), como a ADR recomenda |
| D-E | Escolar: armazenamento USB só leitura (D23) ou nenhum | N07 | Só leitura, como a D23, para as três edições. Reduz perfis especiais e mantém o antivírus de pendrive |
| D-F | Política de licenças OSI/FSF segue *Proposto* e várias ADRs delegadas já dependem dela (Garage, Vaultwarden, Wazuh 5 em AGPL) | N17 (contexto) | Aceitar, com a lista de exceções registrada (AGPL aceita; NVIDIA como exceção) |
| D-G | Retenção por tipo de evento (`telemetria-regras-de-dados`) segue *Proposto* e bloqueia RIPD | (rodada anterior, D5) | Aceitar os 90 dias e 12 meses como padrão, a validar pelo encarregado |

## Como reproduzir

```
cd /Users/jobs/Dev/3-betim/distro-estacao-beta
python3 ferramentas/docs/validar.py
grep -rnE 'imutavel-preferido[^|]{0,40}\((proposto|Proposto)' docs
grep -rniE 'Requested-By' docs
grep -rniE 'quarta edi|três edi' docs README.md
grep -rniE 'usb.{0,40}bloquead|bloque.{0,40}usb' docs/specs
grep -rniE 'agentes? residentes?' docs
grep -rniE 'rede_gestao|faixa_nat|BETA_FAIXA_NAT' docs config
```

Falta: nada neste escopo, fora os itens em "Não coberto". Próxima prioridade: N02 (o validador falha hoje) e N01 (limite de agentes), porque o primeiro faz a área de docs falhar e o segundo muda o orçamento de RAM da Comum.
