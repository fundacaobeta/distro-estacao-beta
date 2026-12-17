# Scanner de CVE: Grype, e Checkov para configuração, sem Trivy

- **Domínio:** seguranca
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #39, #40 (fundacaobeta/distro-estacao-beta); decisão D7 delegada; incidente GHSA-69fq-xp46-6x23

## Contexto
Em março de 2026 o Trivy foi o vetor de um ataque a CI (GHSA-69fq-xp46-6x23). A spec `seguranca/cadeia-de-software-segura` já listava Syft, Grype e Checkov e excluía o Trivy, mas a escolha não estava registrada como decisão.

## Decisão
O scanner de CVE e de SCA é o **Grype** (Apache-2.0), com SBOM do Syft. O scanner de configuração (IaC, Dockerfile) é o **Checkov** (Apache-2.0). O **Trivy não é usado** em nenhum ponto do pipeline.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- Um scanner de SCA, um de segredos e um de IaC, o que mantém a equipe mínima.
- Os binários são fixados por SHA, verificados e espelhados, e rodam em job sem segredos.
- Um teste de proibidos em `config/proibidos.yaml` pode barrar o Trivy no CI.
- A licença e a versão do Checkov e do Grype entram na tarefa T4 da spec.
