# Tarefas — laboratorio/laboratorio-e-benchmarks

Marca `[humano]`: tarefa que um agente de IA não executa sozinho (máquina física, aprovação, acesso, jurídico).

## Fase 1 — Medição e prova de conceito (rodada 1 em contêineres, já feita; consolidar)
- [ ] T1 Copiar os scripts de contêiner para `lab/` e os de coleta para `pesquisa/compras/` sem alterar o comportamento. Resultado: arquivos de R1 e R2 no repositório, com `py_compile` e `bash -n` limpos.
- [ ] T2 Trocar os caminhos fixos por variáveis de ambiente com o valor atual como padrão (R3). Resultado: o script roda em contêiner novo sem editar o código.
- [ ] T3 Acrescentar `sha256` a cada linha de `meta.jsonl` no `corpus_pncp.py`. Resultado: campo preenchido para os 152 documentos.
- [ ] T4 Escrever o gravador de `execucao.json` e chamá-lo no início de cada script. Resultado: arquivo com data, digest da imagem, versões e SHA-256 dos `.deb`.
- [ ] T5 Escrever o validador de esquema dos JSONL e rodá-lo sobre os resultados da rodada 1. Resultado: todos passam ou os campos faltantes são listados.
- [ ] T6 Copiar os resultados brutos da rodada 1 e da rodada 1b para `lab/resultados/rodada-1/` (a 1b fica na mesma pasta), sem dado pessoal. Resultado: JSONL versionados.
- [ ] T7 Refazer a rodada 1 em outro host e comparar com a tolerância declarada. Resultado: relatório de reprodutibilidade.
- [ ] T8 Escrever `pesquisa/compras/README.md` com a ordem de execução (`coleta.py`, `coleta_preco.py`, `coleta_legado.py`, `analise.py`) e as fontes. Resultado: outra pessoa reproduz a tabela da #36.
- [ ] T9 Reexecutar as páginas do PNCP que falharam e atualizar a contagem de editais e municípios como piso. Resultado: contagem nova com data.
- [ ] T10 Escrever o CI do repositório para scripts (`py_compile`, `bash -n`, `shellcheck`) e para a varredura que impede arquivos de corpus no git. Resultado: CI verde.

## Fase 2 — Preparação do laboratório de máquinas reais (S1)
- [ ] T11 [humano] Escolher as 36 máquinas por estrato (E1 a E5) com a TI de Betim e definir quem fornece impressoras e tokens (Q2). Resultado: planilha de máquinas.
- [ ] T12 [humano] Obter autorização para reinstalar, com backup do estado local, e aprovar a coleta de inventário (Q3, Q8). Resultado: autorização registrada.
- [ ] T13 [humano] Confirmar as três famílias de token e o pior link do parque (Q4, Q5).
- [ ] T14 Escrever o script de inventário (RAM, nível de CPU, disco, firmware, GPU, TPM, periféricos) com identificador anônimo. Resultado: JSONL por máquina.
- [ ] T15 [humano] Rodar o inventário nas 36 máquinas (acesso físico ou remoto). Resultado: 36 linhas.
- [ ] T16 Publicar a tabela do parque: percentual por RAM e por nível de CPU. Resultado: tabela com universo, fonte e data.
- [ ] T17 Construir as imagens candidatas A (Debian 13), B (Fedora bootc) e C (Alma 10 Atomic) com Containerfile e assinatura, usando o pipeline de estacao/base-e-build. Resultado: três imagens reproduzíveis.
- [ ] T18 Montar o espelho local (APT e registro OCI) para o laboratório (Q7). Resultado: máquinas instalam sem internet.
- [ ] T19 Montar o corpus de Betim com DOCX, XLSX, PPTX e ODS anonimizados, com hashes e regra de anonimização (R9). [humano: autorização e anonimização]

## Fase 3 — Execução (S2 a S5)
- [ ] T20 [humano] Instalar as bases por pendrive nas 36 máquinas (A e B em todas, C nas 28 com CPU v2 ou superior, openSUSE em 5) e cronometrar a instalação e as intervenções. Resultado: planilha de instalação.
- [ ] T21 Testar os provedores de identidade (AD, LDAP, Keycloak, Entra, Google via Keycloak) e o enrolamento do agente do BETA Control. Resultado: matriz por base. [humano: contas de teste]
- [ ] T22 [humano] Testar impressoras, térmicas e tokens (S3). Resultado: matriz modelo × base e assinatura de PDF por família de middleware.
- [ ] T23 Aplicar a bateria de contornos de estacao/travas-shadow-ti (Flatpak de usuário, AppImage, binário em `/home` e `/tmp`, script, `pip`, `npm`, troca de resolvedor). Resultado: contornos bloqueados sobre tentados.
- [ ] T24 [humano] Executar S4: atualização com link limitado (2 Mbit/s, 5% de perda), rollback forçado e corte de energia, 10 repetições por finalista. Resultado: sucesso por repetição e bytes por atualização.
- [ ] T25 Medir RAM, OOM em 8 horas, boot, swap, zram e zswap em E1 e E2 (L1, L5, L6). Resultado: JSONL e tabela.
- [ ] T26 Medir os agentes (L8), Firefox ESR e Chromium por aba (L4), Plasma X11 e Wayland (L3) e ArtCraft com WebKitGTK por base (L10). Resultado: JSONL e tabela.
- [ ] T27 [humano] Conduzir a semana de uso real em E5 (S5): chamados, tempos e questionário curto. Resultado: relatório de usuários.

- [ ] T35 Inventariar o parque completo de Betim (mais de 7 mil máquinas) com o script de T14 e definir os estratos. [humano: autorização e acesso]
- [ ] T36 Escrever `lab/ondas/sorteio.py` e testar com inventário sintético (mesma semente, mesma lista; proporção por estrato). Resultado: testes passam.
- [ ] T37 [humano] Aprovar o tamanho das ondas, a semente e o critério de parada. Resultado: `lab/ondas/plano.yaml` aprovado.
- [ ] T38 Gerar a lista da onda 1 e entregar à TI de Betim. Resultado: `onda-1.jsonl` com estratos E1 a E5 cobertos.

## Fase 4 — Fechamento e decisão (S6)
- [ ] T28 Implementar `lab/decisao.py` com os critérios eliminatórios e classificatórios da #53 e testá-lo com os três ramos sintéticos. Resultado: testes passam.
- [ ] T29 Gerar o relatório final com as métricas de R12, a tabela L1 a L11, os limites e a regra aplicada. Resultado: relatório em `lab/relatorios/`.
- [ ] T30 Medir o esforço de manutenção: horas-pessoa para gerar imagem, trocar de ciclo e adicionar driver (R18). Resultado: tabela por base.
- [ ] T31 [humano] Confirmar a regra de decisão (Q1) antes de aplicá-la e revisar o relatório.
- [ ] T32 Escrever o rascunho do ADR da base como "proposto" em `docs/adr/estacao/`, com a lista de drivers e middleware que exigem camada, imagem ou servidor de impressão. Resultado: rascunho para o dono. (A ADR em si é escrita no domínio estacao.)
- [ ] T33 Gerar os relatos de layout ao upstream do ArtCraft com arquivo por URL e SHA-256, sem medição de outra suíte e sem captura (R16, Q10). [humano: aprovar cada relato antes de enviar]
- [ ] T34 [humano] Decidir o formato da rodada 2 de layout, com documentos publicados em DOCX e PDF pelo mesmo órgão. Resultado: plano da rodada 2.
