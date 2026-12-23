# Plano — seguranca/cadeia-de-software-segura

## 1. Arquitetura

```
PR ──► [CI: scripts make/just]
        ├─ job sem segredos: gitleaks, ShellCheck, hadolint, Semgrep CE, CodeQL, Checkov, Syft+Grype
        └─ DAST de PR: ZAP baseline + Nuclei (app em contêiner efêmero)
Release ──► [runner de release, isolado e efêmero (premissa; ver P1)]
        ├─ reexecuta as verificações e a política de bloqueio
        ├─ debsecan na imagem
        ├─ ZAP ativo autenticado em pré-produção efêmera (realm de teste por OpenTofu)
        ├─ SBOM (Syft) + assinatura (minisign) + proveniência (in-toto, SLSA 2)
        └─ publica artefato + pacote de verificação offline (chave pública, atestações, SBOM, VEX)
Operação: Nuclei semanal e de baixa taxa nos domínios da Beta
Opcional: Dependency-Track recebe SBOM e reavalia contra CVEs novos
```

Diagrama da cadeia:

```mermaid
flowchart TD
  PR["Pull request"] --> J1["Job sem segredos: gitleaks, ShellCheck, hadolint, Semgrep, CodeQL, Checkov, Syft e Grype"]
  PR --> J2["DAST de PR: ZAP baseline e Nuclei"]
  REL["Release"] --> RUN["Runner isolado e efêmero"]
  RUN --> V["Reexecuta verificações e política de bloqueio"]
  V --> D["debsecan na imagem e ZAP ativo em pré-produção"]
  D --> A["SBOM, assinatura minisign e proveniência in-toto"]
  A --> PUB["Artefato e pacote de verificação offline"]
  OPS["Operação: Nuclei semanal"] -.-> PUB
  PUB -.->|"opcional"| DT["Dependency-Track"]
```

- A lógica está em scripts. O CI só chama.
- Scanner e assinatura ficam separados: o job que lê código de PR nunca tem a chave de assinatura nem segredo.
- O gate de CVE de pacote Debian fica no build. Na frota, a detecção é de `seguranca/deteccao-e-resposta`.
- Os artefatos cobertos: imagem de desktop, imagens de servidor, módulos OpenTofu, imagens OCI do catálogo e pacotes `.deb` próprios.

## 2. Componentes escolhidos e licenças

| Componente | Função | Licença | Observação |
|---|---|---|---|
| gitleaks | Segredos | MIT (não verificado) | pre-commit, CI e histórico. Push protection do GitHub nos repositórios públicos |
| ShellCheck, hadolint | SAST de shell e Dockerfile | GPL-3.0 (ShellCheck), GPL-3.0 (hadolint); não verificado | Os mais úteis, pois a distro é feita de scripts e Dockerfiles |
| Bandit, gosec | SAST de Python e Go | Apache-2.0 (não verificado) | Só onde a linguagem existe |
| Semgrep CE | SAST | Motor LGPL-2.1; regras da Semgrep sob Semgrep Rules License v1.0 | Só CI interno, regras próprias e abertas. Não redistribuir |
| CodeQL | SAST | Termos do CodeQL CLI (gratuito para código aberto) | Só nos repositórios públicos |
| Syft e Grype | SBOM e SCA | Apache-2.0 | Binários verificados e espelhados |
| Checkov | IaC e Dockerfile | Apache-2.0 (não verificado) | Escolhido no lugar do Trivy config por causa do incidente de março de 2026 |
| debsecan | CVE em pacotes Debian | GPL (não verificado) | Só no build |
| minisign | Assinatura com chave própria (ADR gestao/assinatura-minisign-e-segredos-age) | ISC | O cosign keyless foi rejeitado porque depende do Sigstore e do Rekor públicos |
| in-toto, SLSA | Atestações e níveis | Apache-2.0 | L2 na primeira release, L3 alvo |
| OSV-Scanner | Segunda fonte de dados | Apache-2.0 (não verificado) | Opcional |
| OpenSSF Scorecard | Nota de práticas | Apache-2.0 (não verificado) | Medir e publicar |
| OWASP ZAP | DAST | Apache-2.0 (não verificado na fonte oficial) | Automation Framework por YAML |
| Nuclei | Exposição e TLS | MIT | `-rate-limit` reduzido |
| Dependency-Track | Visão contínua de SBOM | Apache-2.0 | Opcional: manutenção extra de um servidor |
| GitHub Actions | Execução de CI | Serviço gratuito em repositório público | Referenciar por SHA |
| Forgejo e Forgejo Runner | CI soberano | GPL-3.0 (não verificado) | Só se P1 mandar. Sintaxe do Actions não é 100% compatível |

Excluídos: SonarQube Community (analisadores sob licença própria; opcional para qualidade), Trivy (incidente; sai do gate, não se usa como base), Snort e ET Pro (outro domínio), Nikto (pouco acrescenta). Todo item "não verificado" é conferido na tarefa T4.

## 3. Contratos

| Contrato | Dono | Situação |
|---|---|---|
| Política de bloqueio e exceção (VEX) | Este plano | `politica-verificacao.yaml` no repositório; exceções em `excecoes/*.yaml` com `responsavel`, `justificativa`, `expira_em` e `cve` ou `regra` |
| Pacote de verificação offline | Este plano | Diretório publicado com cada release: `minisign.pub`, `sbom.cdx.json`, `provenance.intoto.jsonl`, `vex.json`, `LEIA-ME` com o comando de verificação |
| Termo de autorização de teste | Este plano | `docs/` ou anexo contratual com os 8 itens mínimos; revisão jurídica `[humano]` |
| Identidade (realm de teste) | `identidade/servidor-de-identidade` | Apenas referenciado; o realm de teste é clone do padrão por OpenTofu, e o contrato do realm não muda |
| Tenant | `gestao/configuracao-como-codigo` | Apenas referenciado; os módulos de tenant são alvo das verificações de IaC |
| Pipeline de release da imagem | `estacao/base-e-build` | Apenas referenciado: esta spec define o que o pipeline verifica, aquela define o que ele constrói |
| Catálogo de apps | `servidores/servidor-de-aplicacao` | Apenas referenciado |

## 4. Decisões

ADRs referenciadas: `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf` (Proposto: ferramentas de CI com regras source-available não são distribuídas), `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `estacao/imutavel-preferido`, `gestao/tudo-como-codigo`, `gestao/opentofu-em-vez-de-terraform`, `gestao/git-github-ou-git-da-prefeitura`.

Escolhas locais (premissas das sugestões de #39 e #40, revogáveis):

- **L1.** GitHub Actions no início, com scripts portáveis e endurecimento do R2. Runner próprio efêmero e isolado para build e assinatura de release quando houver consórcio com código privado ou órgão offline.
- **L2.** Política de bloqueio da tabela (opção b de #39). Bloquear o que não tem correção paralisa a release sem reduzir o risco.
- **L3.** Meta de primeira release: assinatura mais SBOM mais SLSA nível 2. Nível 3 e reprodutibilidade completa dependem do formato da imagem (ADR `estacao/imutavel-preferido`, Aceito (delegado)).
- **L4.** Só ferramentas gratuitas, mais CodeQL nos repositórios públicos.
- **L5.** DAST: só o que a Beta entrega e opera, mais um kit para o órgão; serviço sobre sistemas do órgão só depois de modelo jurídico aprovado (#40, P1). Varredura ativa em produção só em janela e com termo (P2). O termo fica com o consórcio quando houver (P3).
- **L6.** Menos peças por equipe mínima: um scanner de SCA (Grype), um de segredos (gitleaks), um de IaC (Checkov). Dependency-Track só na fase opcional.
- **L7.** O comentário sugerido em #3 sobre o pipeline não é escrito aqui; a ligação com `estacao/base-e-build` vira tarefa.

## 5. Riscos e mitigação

| Risco | Mitigação |
|---|---|
| Scanner comprometido (caso Trivy) | SHA de commit, job sem segredos, binário verificado e espelhado, sem scanner único |
| Bloqueio por falso positivo trava release | Exceção assinada com validade; revisão semanal por agente; aprovação `[humano]` |
| Dependência de plataforma estrangeira (GitHub) | Scripts portáveis e runner próprio de release quando preciso |
| Verificação offline impossível com Rekor público | Pacote de verificação com chave própria ou TUF (T4 e pergunta 4) |
| Regras Semgrep vazarem para a distro | CA6 de varredura de licença |
| DAST em produção derruba serviço frágil | Taxa baixa, janela, condição de parada, backup recente |
| Risco penal e contratual ao escanear terceiros (CP art. 154-A) | Escopo só da Beta por padrão (L5), termo com 8 itens, revisão jurídica. Isto não é parecer jurídico |
| Teste autenticado toca dado pessoal | Usuários sintéticos, realm de teste, nunca produção |
| DAST gera alarme falso no SIEM | Origem fixa dos testes e aviso prévio ao `seguranca/deteccao-e-resposta` |
| Termos de uso de WAF/CDN proíbem teste | Pergunta 9; só relevante com Cloudflare no caminho |
| Carga de manutenção das ferramentas | Agente de IA mantém pinos e atualiza por PR; pessoas só aprovam exceção |

## 6. Estratégia de teste

- **Política:** repositório de casos de teste com artefatos plantados (segredo, CVE crítico corrigível, CVE alto sem correção, misconfig, ação sem SHA). Cada um deve dar o resultado da tabela (CA1, CA2).
- **Release de teste:** verificada por pessoa externa à equipe e por máquina offline (CA3, CA4). `[humano]` externo.
- **Debian:** pacote vulnerável plantado deve reprovar o build (CA5).
- **Licença:** varredura de regras Semgrep e de conteúdo proibido na imagem (CA6).
- **DAST:** app de exemplo com falhas conhecidas (por exemplo cabeçalhos ausentes e rota sem autorização) deve ser reprovado (CA8).
- **Scorecard:** medir a linha de base antes de fixar o mínimo (CA10).
- **Dependency-Track (fase opcional):** CVE simulado gera alerta (CA11).
