# Tarefas — produto/governanca-e-licencas

Marca `[humano]`: tarefa que um agente de IA não executa sozinho.

## Fase 1 — Medição e prova de conceito
- [ ] T1 Gerar o inventário de licenças da imagem de laboratório (Debian 13 do laboratório) com Syft. Resultado: `inventario-licencas.csv` com cobertura de 100% dos pacotes de `dpkg -l`.
- [ ] T2 Classificar cada licença por OSI e FSF e marcar os componentes críticos. Resultado: relatório com contagem por licença e lista de componentes sem licença livre.
- [ ] T3 Varrer o histórico do repositório com Gitleaks. Resultado: relatório sem achados, ou lista de segredos a rotacionar.
- [ ] T4 [humano] Conferir os valores atuais de Apple Developer Program, Android Enterprise ou Android Management API e D-U-N-S. Resultado: `custos-obrigatorios.csv` com valor, periodicidade e data.

## Fase 2 — Regras e CI
- [ ] T5 Escrever `politica-licencas.yaml` com permitidas, exigem ADR, edições pagas proibidas e componentes críticos. Resultado: arquivo validado por esquema.
- [ ] T6 Escrever a verificação de CI que lê inventário e política. Resultado: teste automatizado com os quatro casos sintéticos do plano.
- [ ] T7 Adicionar a linha "Edição usada" aos modelos de issue e de ADR. Resultado: modelos atualizados.
- [ ] T8 Criar o inventário de patches locais e de forks, e o espelho da última versão aberta. Resultado: três arquivos com cabeçalho e linhas iniciais.
- [ ] T9 Preencher o espelho para os componentes com risco conhecido (Fleet, Dokploy, Stalwart, Headwind, RustDesk). Resultado: hashes conferidos.

## Fase 3 — Contribuição, segurança e marca
- [ ] T10 Escrever `SECURITY.md` com canal e prazo de resposta (rascunho). Resultado: arquivo na raiz.
- [ ] T11 [humano] Aprovar o canal e o prazo de divulgação de vulnerabilidades.
- [ ] T12 Escrever `CONTRIBUTING.md` com fluxo de pull request, DCO e regra de revisão. Resultado: arquivo na raiz.
- [ ] T13 [humano] Decidir quem aprova contribuições (Q3) e registrar no `CONTRIBUTING.md`.
- [ ] T14 Redigir `politica-de-marca.md` com opções de uso por terceiros e por variantes de outros governos. Resultado: rascunho com alternativas.
- [ ] T15 [humano] Decidir a política de marca e consultar o jurídico sobre registro. Resultado: política aprovada.
- [ ] T16 [humano] Decidir a licença do código próprio e dos artefatos (Q1) com apoio jurídico. Resultado: `LICENSE` na raiz e ADR se houver exceção.
- [ ] T17 Rodar a verificação de compatibilidade da licença escolhida com o inventário. Resultado: lista de conflitos, se houver.

## Fase 4 — Operação contínua
- [ ] T18 Abrir a tabela de patches locais com issue upstream do ArtCraft para cada diferença. Resultado: tabela sem linha sem issue.
- [ ] T19 Gerar o relatório trimestral (inventário, exceções, patches, forks, custos) por agente e abrir pull request. Resultado: relatório publicado.
- [ ] T20 [humano] Aprovar o relatório trimestral e as exceções à política.
- [ ] T21 [humano] Ratificar a política OSI/FSF (hoje Proposto) e atualizar o status do ADR.
- [ ] T22 [humano] Avaliar a entrada no Portal do Software Público Brasileiro (Q4) e decidir.
- [ ] T23 Revisar o texto público de economia contra o baseline dos pilotos. Resultado: texto sem número sem fonte.
