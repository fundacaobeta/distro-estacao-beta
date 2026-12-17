# Spec laboratorio/avaliacao-de-qualidade — Avaliações (evals) de qualidade do repositório

## 1. Contexto
O repositório é escrito em grande parte por agentes de IA, com uma ou duas pessoas revisando ([produto/equipe-ia-e-comunidade](../../../adr/produto/equipe-ia-e-comunidade.md)). As verificações atuais (validador de docs, `testar.sh` por área, varredura em `ci/cadeia`) não pegaram problemas reais vistos em 16/12/2026:
- testes que passam pulando tudo o que depende de Docker;
- uma falha silenciosa no `lab/wine` dentro do CI;
- contratos que mudaram no código sem chegar à spec (campos LDAP, opção DHCP);
- decisões revogadas que voltam a aparecer (Firefox);
- relatórios de agente que dizem "provado" sem um comando que reproduza a prova.

## 2. Objetivo
Medições automáticas, com nota que evolui por versão, que mostram se o repositório continua coerente com as decisões do dono, se cada requisito tem prova, se os números citados têm evidência e se um agente novo consegue entender o projeto só pelo repositório.

## 3. Requisitos
- **R1. Decisões como regras.** Um arquivo único lista o que as ADRs proíbem: componentes, padrões de arquivo e exceções com justificativa. O CI procura esses itens nos arquivos que entram no produto (Containerfiles, listas de pacotes, composes, políticas, workflows).
- **R2. Rastreabilidade.** Todo `R` e todo `CA` das specs tem ID estável. Os testes citam o ID que cobrem. Um relatório mostra, por spec, cada CA como automático, só em contêiner, `[humano]` ou descoberto.
- **R3. Testes pulados.** Cada execução de `testar.sh` gera uma contagem de testes ok, com falha e pulados. O CI compara essa contagem com uma linha de base versionada e falha se o número de pulados subir sem atualização explícita da base.
- **R4. Mutação nas travas.** As baterias de segurança (nftables, fapolicyd, polkit, políticas do Chromium e USBGuard) têm teste de mutação: uma regra alterada tem de fazer a bateria falhar.
- **R5. Números com evidência.** Um número de medição citado em `RESULTADOS.md`, `ESTUDO.md` ou numa spec aponta para um arquivo de resultado versionado. Um script confere se o arquivo existe e se o valor bate.
- **R6. Validade de fatos externos.** Licenças e versões em `pesquisa/componentes/licencas.yaml` têm data de verificação. Depois de 90 dias geram aviso.
- **R7. Perguntas para IA (golden set).** Um conjunto versionado de perguntas com resposta esperada e a ADR ou spec de origem. A checagem determinística confirma que cada resposta continua sustentada pela fonte. O executor opcional faz um agente responder só com o repositório e dá a nota.
- **R8. Avaliações por IA periódicas.** Roteiros versionados para consistência entre spec, plano, tarefas e ADR, revisão no papel de auditor (TCE ou CGU) e rubrica de redação do `AGENTS.md`. Os achados viram relatório datado. Essas avaliações não bloqueiam o CI.
- **R9. Relatório de agente com esquema.** O relatório final de uma frente de agente separa o que foi provado, o que foi só escrito e o que é `[humano]`. Cada item provado traz um comando para reexecutar.
- **R10. Placar de produto.** Uma tabela gerada dos resultados existentes, atualizada por versão. Ela mostra:
  - contornos bloqueados por edição;
  - fidelidade do ArtCraft;
  - orçamento de RAM;
  - decisões do instalador contra o golden;
  - tempo até o alerta da detecção;
  - nota do Scorecard.
- **R11. Sem rede e sem custo.** As checagens de R1 a R7 rodam sem rede e sem chave de API. As de R8 chamam um comando configurável e nunca guardam chave no repositório.

## 4. Critérios de aceite
- **CA1 (R1).** Plantar `firefox-esr` numa lista de pacotes da imagem faz o CI falhar e aponta a ADR. A exceção do laboratório (LibreOffice como régua) passa.
- **CA2 (R2).** O relatório lista todas as specs, e um CA sem teste nem marca `[humano]` aparece como descoberto.
- **CA3 (R3).** Transformar um teste em pulado sem atualizar a base faz o CI falhar.
- **CA4 (R4).** Cada bateria de trava tem pelo menos uma mutação que a derruba.
- **CA5 (R5).** Trocar um número citado sem atualizar o resultado faz a checagem falhar.
- **CA6 (R6).** Uma entrada com mais de 90 dias gera aviso com o nome do componente.
- **CA7 (R7).** O golden set tem pelo menos 50 perguntas, e todas as fontes citadas existem e contêm a resposta.
- **CA8 (R8).** Há um relatório datado de cada avaliação por IA, com achados ligados a arquivo e linha.
- **CA9 (R10).** `make placar` gera a tabela a partir dos resultados sem editar nada à mão.
- **CA10 (R11).** `make avaliar` roda sem rede.

## 5. Fora de escopo
- Avaliar a qualidade do código dos componentes upstream (Keycloak, Wazuh e outros).
- Bloquear PR por avaliação feita por IA.
- Medir desempenho em máquina real, que fica em `laboratorio/bancada-x86`.

## 6. Dependências
`laboratorio/laboratorio-e-benchmarks`, `seguranca/cadeia-de-software-segura` (Scorecard e varredura), `estacao/travas-shadow-ti` (baterias), `aplicativos/beta-apps-artcraft` (corpus).

## 7. Perguntas em aberto
1. ~~Os limiares bloqueiam desde já ou começam só como aviso?~~ Decidido em [laboratorio/avaliacoes-de-qualidade-no-github-actions](../../../adr/laboratorio/avaliacoes-de-qualidade-no-github-actions.md): R1 e R3 bloqueiam já; imagens base e ações sem hash fixo bloqueiam a partir de 16/01/2027.
2. Qual modelo roda as avaliações por IA no GitHub Actions? O local já foi decidido (Actions, semanal). O modelo está em [laboratorio/avaliacoes-por-ia-e-meta-do-scorecard](../../../adr/laboratorio/avaliacoes-por-ia-e-meta-do-scorecard.md).
3. Qual é a meta do Scorecard, e em que prazo? Ver a mesma ADR.
