# Tarefas — seguranca/cadeia-de-software-segura

`[humano]` marca o que um agente de IA não faz sozinho.

## Fase 1 — Prova de conceito e medição

- [ ] T1 Medir o Scorecard de cada repositório da Beta. Resultado: linha de base e proposta de nota mínima (CA10).
- [ ] T2 Montar um repositório de casos plantados (segredo, CVE crítico corrigível, CVE alto sem correção, misconfig alta, ação sem SHA). Resultado: base de CA1 e CA2.
- [ ] T3 Fazer uma release de teste com Syft, assinatura minisign (pacote, canal e manifesto), cosign com chave própria na imagem OCI (sem keyless nem Rekor) e atestação in-toto, e verificar em máquina sem internet. Resultado: verificação offline provada (CA3, CA4).
- [ ] T4 Confirmar a licença e a versão de cada ferramenta marcada como "não verificado" no plano (gitleaks, ShellCheck, hadolint, Bandit, gosec, Checkov, debsecan, OSV-Scanner, Scorecard, ZAP, Forgejo). Resultado: lista de licenças e o que pode ser redistribuído na distro (CA6).
- [ ] T5 Testar o ZAP baseline e ativo autenticado contra um app de exemplo com Keycloak de teste, com realm criado por OpenTofu. Resultado: CA8.
- [ ] T6 Testar se um build de imagem pode ser reproduzido por um segundo builder para pacotes `.deb` próprios. Resultado: hash igual ou lista das diferenças.
- [ ] T7 Testar se o Forgejo Runner executa os scripts portáveis sem reescrever o YAML além do necessário. Resultado: lista de ajustes.

## Fase 2 — Núcleo do pipeline

- [ ] T8 Mover a lógica do pipeline para scripts `make` ou `just` e deixar o YAML só chamando. Resultado: CI verde nos dois, GitHub Actions e Forgejo, em teste (R1).
- [ ] T9 Fixar todas as actions por SHA, definir permissões mínimas e separar jobs de scanner sem segredos. Escrever o verificador automático. Resultado: CA1.
- [ ] T10 Espelhar e verificar os binários dos scanners. Resultado: o CI não baixa scanner sem checar assinatura ou hash.
- [ ] T11 Implementar `politica-verificacao.yaml`, o formato de exceção e o leitor. Resultado: CA2.
- [ ] T12 Implementar gitleaks em pre-commit, CI e histórico, com regra para `tenant.yaml` e estado do OpenTofu sem segredo.
- [ ] T13 Implementar SAST, SCA e IaC conforme R3, em repositório público e privado. Resultado: tabela de verificações por tipo de repositório.
- [ ] T14 Implementar debsecan como gate de build. Resultado: CA5.
- [ ] T15 Implementar SBOM, assinatura, proveniência SLSA nível 2 e o pacote de verificação offline. Resultado: CA3 e CA4 repetíveis em toda release.
- [ ] T16 Implementar o gate de imagem de terceiros no catálogo com reassinatura pela Beta. Resultado: CA7.
- [ ] T17 Implementar o DAST de PR, de pré-produção e o semanal do Nuclei com taxa baixa. Resultado: CA8.
- [ ] T18 Escrever o teste de autorização por papel e a matriz de acesso (R12). Resultado: CA8.
- [ ] T19 Escrever o kit ZAP e Nuclei para o órgão ou fornecedor executar, com relatório. Resultado: documento e imagem do kit.
- [ ] T20 Registrar com `estacao/base-e-build` o que o pipeline de release verifica e assina (a ligação sugerida com o pipeline de release).

## Fase 3 — Aprovações, jurídico e operação

- [ ] T21 `[humano]` Dono responde as perguntas em aberto 1 a 8 e 9 se houver Cloudflare no caminho.
- [ ] T22 `[humano]` Advogado revisa o modelo de termo de autorização com os 8 itens e a regra de divulgação coordenada (CA9).
- [ ] T23 `[humano]` Aprovar prazos de correção por severidade e quem aprova exceção.
- [ ] T24 `[humano]` Guardar a chave de assinatura offline em lugar seguro, se T3 mandar usar chave própria, com procedimento de rotação.
- [ ] T25 `[humano]` Pessoa externa à equipe verifica a release de teste sem ajuda (CA3).
- [ ] T26 Dependency-Track opcional: subir, receber SBOM e testar CVE simulado (CA11). Só se a pergunta 2 liberar.
- [ ] T27 Publicar Scorecard, SBOM e VEX conforme a decisão da pergunta 5.
- [ ] T28 Atualizar a spec e o ROADMAP com as perguntas fechadas.
