# Plano — produto/governanca-e-licencas

## 1. Arquitetura
A governança vira arquivos versionados e verificações de CI. Nada precisa de servidor.

```
imagens/manifestos ─> gerador de inventário (SPDX) ─> inventario-licencas.csv ─┐
politica-licencas.yaml (permitidas, exceções, edição paga) ─────────────────────┼─> verificação no CI ─> aprova ou falha
custos-obrigatorios.csv  ───────────────────────────────────────────────────────┘
patches-locais.md, forks.md ─> revisão trimestral (IA gera, pessoa aprova)
LICENSE, SECURITY.md, CONTRIBUTING.md, politica-de-marca.md ─> raiz e docs/produto/
```

O agente de IA gera o inventário, roda a verificação, abre os pull requests de atualização e produz o relatório trimestral. As pessoas decidem licença, marca, exceções e valores de custos obrigatórios.

## 2. Componentes escolhidos e licenças
| Função | Componente | Licença | Observação |
|---|---|---|---|
| Inventário de pacotes e SBOM | Syft | Apache-2.0 | Formato SPDX ou CycloneDX; compartilhado com seguranca/cadeia-de-software-segura |
| Verificação de licença | script próprio sobre a saída do Syft e a lista SPDX da OSI | licença do repositório | Código mínimo; lista da OSI e da FSF mantida em arquivo YAML |
| Varredura de segredos | Gitleaks | MIT | Roda no CI do repositório público |
| Aprovação de contribuição | DCO (Signed-off-by) | n/a | Menos manutenção que um CLA |
| Espelho da última versão aberta | Repositório de artefatos da Beta (OCI/APT já existentes no build) | n/a | Sem serviço novo |

## 3. Contratos
- **`docs/produto/politica-licencas.yaml`:** campos `permitidas` (identificadores SPDX), `exigem_adr` (lista), `proibidas_edicoes` (nomes de edições pagas), `criticos` (componentes a que a política OSI/FSF se aplica).
- **`docs/produto/inventario-licencas.csv`:** gerado, nunca editado à mão. Colunas `componente`, `versao`, `spdx`, `osi`, `fsf`, `edicao`, `origem`, `critico`, `excecao_adr`.
- **`docs/produto/custos-obrigatorios.csv`:** colunas `item`, `valor`, `moeda`, `periodicidade`, `quem_paga`, `funcao_liberada`, `conferido_em`, `fonte`.
- **`docs/produto/patches-locais.md`:** tabela `componente`, `patch`, `issue_upstream`, `prazo_reavaliacao`.
- **`docs/produto/forks.md`:** tabela `projeto`, `gatilho`, `data`, `decisao`, `adr`.
- **`docs/produto/espelho-licenca-aberta.csv`:** colunas `componente`, `ultima_versao_aberta`, `sha256`, `data`, `localizacao`.
- **Declaração de edição livre:** linha obrigatória no modelo de issue e no modelo de ADR (`Edição usada: <nome> (livre)`).
- **Arquivos de raiz:** `LICENSE`, `SECURITY.md`, `CONTRIBUTING.md`. O formato do SBOM pertence a seguranca/cadeia-de-software-segura, e esta spec só o consome.

## 4. Decisões
- ADR `docs/adr/produto/custo-zero-de-licenca.md`: nenhuma licença paga; custos obrigatórios de plataforma aceitos.
- ADR `docs/adr/produto/politica-de-licencas-osi-fsf.md` (Proposto): componentes críticos só OSI/FSF, com espelho da última versão aberta.
- ADR `docs/adr/produto/desenvolver-o-minimo.md`: integrar o existente, código novo só em lacuna, hard fork só com gatilho.
- ADR `docs/adr/produto/contribuicao-upstream-artcraft.md`: upstream first com o ArtCraft.
- ADR `docs/adr/produto/equipe-ia-e-comunidade.md`: verificação por CI em vez de revisão manual contínua.
- Escolha local: DCO em vez de CLA, por exigir menos administração. Reavaliar se o jurídico exigir cessão de direitos.
- Escolha local: gatilhos de hard fork são os do requisito R8, e cada fork precisa de ADR próprio.
- Escolha local: a licença do código próprio fica em aberto (Q1). Até a decisão, o CI valida só as licenças dos componentes.

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Projeto muda a licença para não livre (padrão visto em Fleet Premium, Dokploy proprietário, Stalwart Enterprise) | Declaração de edição livre; espelho da última versão aberta; alternativa registrada na tabela de #48 |
| Função necessária só existe na edição paga | Montar o equivalente ou deixar a função fora (R2) |
| Inventário falso-positivo ou incompleto | Comparar a saída com `dpkg -l`/`rpm -qa` e com o manifesto da imagem; relatório de cobertura |
| Pacote sem metadado de licença | Lista de exceções com prazo; revisão humana |
| Custo obrigatório sobe ou aparece sem aviso | Registro com data de conferência e revisão semestral |
| Patch local acumula e vira fork de fato | Revisão trimestral da tabela; prazo de reavaliação por patch |
| Equipe pequena não revisa tudo | Regra automática no CI; revisão humana só das exceções |
| Fluxo de contribuição do ArtCraft depende de terceiro | Registrar o bloqueio e usar o gatilho de R8 |

## 6. Estratégia de teste
- **Casos sintéticos no CI:** componente em edição paga (falha), licença fora da lista (falha), componente ausente do inventário (falha), componente livre com declaração (passa).
- **Cobertura do inventário:** comparar o número de pacotes do inventário com o de `dpkg -l` ou `rpm -qa` na imagem de laboratório.
- **Varredura de segredos:** Gitleaks no histórico completo antes de tornar público qualquer diretório.
- **Espelho:** baixar do espelho e conferir o SHA-256.
- **Texto público:** revisão humana de qualquer afirmação de economia contra o baseline.
