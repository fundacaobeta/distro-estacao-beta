# Spec seguranca/cadeia-de-software-segura — Verificação, assinatura e proveniência da cadeia de software e DAST

## 1. Contexto

A Beta entrega imagem de desktop, imagens de servidor, módulos OpenTofu e imagens OCI de apps. Cada prefeitura herda o risco do nosso build (#39). Em março de 2026 um scanner de segurança, o Trivy, foi o vetor de um ataque a CI (GHSA-69fq-xp46-6x23), o que obriga a pinagem por SHA e scanners sem segredos. A #40 acrescenta o teste dinâmico (DAST) dos apps do catálogo e do que a Beta opera, e separa o que a Beta entrega do que é de terceiros, que envolve risco jurídico (Código Penal, art. 154-A). Não há comentário "Decisão do dono" nessas issues; as sugestões entram como premissa.

## 2. Objetivo

Todo artefato publicado pela Beta sai de um pipeline que roda verificações, bloqueia o que a política manda, e é publicado com SBOM, assinatura e proveniência verificáveis por terceiro, inclusive offline. Os apps do catálogo e os domínios que a Beta opera passam por DAST sem tocar sistema de terceiros sem autorização escrita.

## 3. Requisitos

- **R1.** A lógica do pipeline fica em scripts versionados (`make` ou `just`). O YAML do CI só os chama, para trocar de plataforma reescrevendo pouco.
- **R2.** Endurecimento do CI: actions referenciadas por SHA de commit, permissões mínimas, job de scanner sem segredos, binários dos scanners verificados e espelhados.
- **R3.** Verificações por tipo de repositório: segredos (gitleaks) em pre-commit, CI e histórico; SAST de linguagem (ShellCheck, hadolint, Bandit, gosec onde houver a linguagem; Semgrep CE e CodeQL); SCA e SBOM (Syft e Grype); IaC (Checkov). O Trivy não é usado ([seguranca/grype-e-checkov-sem-trivy](../../../adr/seguranca/grype-e-checkov-sem-trivy.md)).
- **R4.** Política de bloqueio: segredo bloqueia em PR e release. CVE crítico ou alto com correção em dependência direta bloqueia. CVE alto sem correção avisa no PR e libera na release com exceção assinada (VEX) com validade. Misconfig alta em IaC ou Dockerfile bloqueia. Médio e baixo avisam. Artefato sem assinatura, SBOM ou proveniência bloqueia a release.
- **R5.** Toda exceção tem responsável, justificativa e data de expiração.
- **R6.** Toda release publica SBOM (CycloneDX ou SPDX) anexo, assinatura minisign Ed25519 com chave própria ([gestao/assinatura-minisign-e-segredos-age](../../../adr/gestao/assinatura-minisign-e-segredos-age.md)) e proveniência in-toto, com nível SLSA 2 na primeira release e nível 3 como alvo. As imagens OCI são assinadas com cosign e chave própria, sem keyless e sem Rekor público ([seguranca/cosign-com-chave-propria-para-imagens-oci](../../../adr/seguranca/cosign-com-chave-propria-para-imagens-oci.md)).
- **R7.** Um terceiro verifica assinatura, SBOM e proveniência de uma release de teste, inclusive sem acesso ao log público (órgão offline).
- **R8.** CVEs de pacotes Debian: debsecan no build da imagem como gate de release. Na frota, a fonte é o detector de vulnerabilidades da spec `seguranca/deteccao-e-resposta`, com um relatório por tenant. Sem duas fontes concorrentes na frota.
- **R9.** Regras do Semgrep (licença Semgrep Rules) só no CI interno. Elas não vão para a distro, e não se oferece "scan como serviço" a prefeituras.
- **R10.** Imagens de terceiros no catálogo só entram depois de passar no gate e são reassinadas pela Beta, ou ficam sem suporte.
- **R11.** DAST do que a Beta entrega e opera: ZAP baseline passivo em PR, ZAP ativo autenticado em pré-produção efêmera antes de promover a release, Nuclei de exposição semanal e com taxa baixa nos domínios que a Beta opera.
- **R12.** DAST autenticado usa realm de teste clonado por OpenTofu, com usuários sintéticos por papel e matriz de acesso (cada papel tenta as rotas dos outros). Nunca credencial de produção. Fluxo gov.br testado com provedor simulado.
- **R13.** Varredura ativa em produção só com janela combinada, backup recente, contato de plantão e autorização escrita. Sistema de terceiros (ERP, tributário) fica fora do serviço da Beta. A Beta pode oferecer um kit (ZAP e Nuclei configurados) que o órgão ou o fornecedor executa.
- **R14.** Existe um modelo de termo de autorização com os 8 itens mínimos da #40, revisado por advogado, antes de qualquer teste fora do escopo da Beta.
- **R15.** Licenças das ferramentas: lista com o que pode ser redistribuído na distro. A Beta usa só gratuitas, mais CodeQL nos repositórios públicos.
- **R16.** Nota mínima do OpenSSF Scorecard nos repositórios da Beta, com publicação do resultado.
- **R17. Prazos de correção de CVE (tabela única).** Esta spec é a dona dos prazos. As outras specs só referenciam.

  | Caso | Crítico | Alto |
  |---|---|---|
  | Pacote que a Beta substituiu (`estacao/base-e-build` R4) | corrigir em 72 horas | 7 dias |
  | Dependência ou imagem da Beta com correção disponível | corrigir antes da release (R4) | corrigir antes da release (R4) |
  | Exceção aprovada por VEX (R4 e R5), prazo máximo de validade | 7 dias | 30 dias |

  Os valores são proposta até o dono confirmar (pergunta 3).

## 4. Critérios de aceite

- **CA1 (R1, R2).** Verificação automática reprova qualquer `uses:` sem SHA de 40 caracteres e qualquer job de scanner com acesso a segredo.
- **CA2 (R3, R4, R5).** Casos de teste (segredo plantado, dependência com CVE crítico corrigível, Dockerfile com misconfig alta, CVE alto sem correção) produzem exatamente o resultado da tabela de bloqueio. Exceção sem data de validade é rejeitada.
- **CA3 (R6).** Release de teste tem SBOM, assinatura e proveniência SLSA nível 2 comprovados por verificador independente.
- **CA4 (R7).** Verificação em máquina sem acesso à internet termina com sucesso usando só o pacote publicado (chave pública e atestações).
- **CA5 (R8).** O gate de release falha com um pacote Debian com CVE corrigível plantado. A frota gera um relatório único por tenant.
- **CA6 (R9, R15).** A varredura de licenças da imagem não encontra regras do Semgrep. A lista de licenças das ferramentas existe e está revisada.
- **CA7 (R10).** Uma imagem de terceiros sem assinatura da Beta não é publicada no catálogo.
- **CA8 (R11, R12).** App de exemplo com ZAP baseline em PR e ZAP ativo autenticado em pré-produção efêmera; realm de teste criado por OpenTofu; teste automatizado de autorização falha ao dar a um papel acesso indevido.
- **CA9 (R13, R14).** Política de taxa e janela publicada. Termo de autorização com os 8 itens, revisado por advogado.
- **CA10 (R16).** Scorecard de cada repositório com nota igual ou acima do mínimo definido na tarefa de medição.
- **CA12 (R17).** Os prazos da tabela estão no registro de exceções, e uma exceção de teste com validade maior que o prazo é recusada.
- **CA11 (R6).** Pacote de SBOM de uma release entra no Dependency-Track (fase opcional) e um CVE simulado gera alerta.

## 5. Fora de escopo

- Teste de código de sistemas que a prefeitura contrata de terceiros (serviço da Beta).
- Detecção e resposta em produção (`seguranca/deteccao-e-resposta`).
- Escolha da base e do formato da imagem (`estacao/base-e-build`).
- Contrato do tenant (`gestao/configuracao-como-codigo`) e do realm (`identidade/servidor-de-identidade`).
- SAST comercial.
- Builds reprodutíveis bit a bit da imagem completa (meta de longo prazo; só pacotes `.deb` próprios na primeira fase).

## 6. Dependências

- Specs: `estacao/base-e-build` (pipeline de release e assinatura), `servidores/servidor-de-aplicacao` (catálogo), `seguranca/deteccao-e-resposta`, `gestao/configuracao-como-codigo` (dono do contrato do tenant; os módulos de tenant são verificados aqui), `identidade/servidor-de-identidade` (dono do contrato de identidade; o realm de teste segue esse contrato), `produto/governanca-e-licencas`, `laboratorio/laboratorio-e-benchmarks`.
- ADRs: `seguranca/grype-e-checkov-sem-trivy`, `seguranca/cosign-com-chave-propria-para-imagens-oci`, `gestao/assinatura-minisign-e-segredos-age`, `produto/custo-zero-de-licenca`, `produto/politica-de-licencas-osi-fsf`, `produto/equipe-ia-e-comunidade`, `produto/desenvolver-o-minimo`, `estacao/imutavel-preferido`, `gestao/tudo-como-codigo`, `gestao/opentofu-em-vez-de-terraform`, `gestao/git-github-ou-git-da-prefeitura`.

## 7. Perguntas em aberto

Sem decisão do dono nas issues. As sugestões estão no plano como premissa.

1. **Onde roda o CI (#39, P1).** Sugestão: GitHub Actions no início com scripts portáveis, e runner próprio efêmero para build e assinatura de release quando houver consórcio com código privado ou órgão offline.
2. **Dependency-Track: instância única da Fundação ou uma por consórcio (#39, pergunta 4).** Dados de inventário de prefeitura são sensíveis. A instância é opcional por causa da manutenção.
3. **Quem aprova exceção de CVE e em quanto tempo (#39, pergunta 6).** Prazos de exceção sugeridos: crítico em 7 dias, alto em 30 (R17).
4. ~~Como o órgão offline verifica assinatura sem log público (#39, pergunta 8).~~ Decidido em [gestao/assinatura-minisign-e-segredos-age](../../../adr/gestao/assinatura-minisign-e-segredos-age.md): minisign com chave própria da Fundação e de cada tenant, sem cosign keyless. Quem guarda a chave é definido na cerimônia de chaves (#45).
5. **A Beta publica Scorecard, SBOM e VEX no contrato com o órgão (#39, pergunta 3)?**
6. **Escopo do DAST (#40, P1).** Sugestão: só o que a Beta entrega e opera, mais o kit; serviço para sistemas do órgão só depois do modelo jurídico.
7. **Quem assina e guarda o termo de autorização (#40, P3).** Sugestão: consórcio quando houver, Fundação nos demais casos.
8. **Resultados do DAST: onde ficam, quem acessa e prazo de divulgação; fluxo para achado grave em fornecedor que não colabora (#40, perguntas 5 e 6).**
9. **Termos de uso da Cloudflare para teste de segurança nos domínios atrás dela.** Só importa se houver Workers ou Access no caminho (ADR de Cloudflare).
