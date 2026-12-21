# Estado da arte: segurança e cadeia de software do BETA Alicerce

Data de acesso de todas as fontes: **2026-12-21**. A fonte é a API do GitHub (`https://api.github.com/repos/<dono>/<repo>`, campos `license`, `archived`, `pushed_at`, `releases/latest`, `security-advisories`) lida com `gh api`, mais as páginas citadas. Contagens de avisos valem para 2026-09-01 a 2026-12-21 e só cobrem avisos publicados no repositório do próprio projeto. "Não confirmado" marca o que não foi lido na fonte.

ADRs e specs lidas: `seguranca/wazuh-5-agpl`, `seguranca/antivirus-nos-pontos-de-passagem`, `seguranca/cosign-com-chave-propria-para-imagens-oci`, `seguranca/grype-e-checkov-sem-trivy`, `produto/custo-zero-de-licenca`, `produto/desenvolver-o-minimo`, `docs/specs/seguranca/deteccao-e-resposta/plan.md`, `ci/cadeia/ESTUDO.md`.

## Conclusão

| Peça adotada | Veredito | Motivo curto |
|---|---|---|
| Wazuh 5.x | **Manter a decisão; tratar a 5.0.0 como recém-lançada** | A 5.0.0 saiu em 2026-12-15 e troca o protocolo agente-manager e o motor de análise. Os avisos altos de dezembro citam correções só na linha 4.14. |
| OpenSearch | **Manter** (é o armazenamento do Wazuh) | Apache-2.0, 1 aviso médio no período. |
| Security Onion | **Continua fora** | A licença do repositório é a Elastic License 2.0. |
| ClamAV com espelho próprio | **Manter** | Há duas linhas ativas (1.5.5 e 1.4.7). |
| cosign com chave própria | **Manter; subir de v3.1.6 para v3.1.7** | A v3.1.6 corrigiu quatro avisos médios em 2026-12-03. |
| Syft, Grype | **Manter; subir versões** | Syft v1.58.0 já em uso; Grype v0.124.0 contra v0.122.1 registrada. |
| SLSA | **Não adotar o gerador oficial**; usar atestado in-toto assinado com a chave própria | O gerador oficial depende de Sigstore público, que a ADR recusa. Ver o item 3. |
| Scorecard | **Manter** | v5.7.0 é a atual e é a usada. |

## 1. Detecção e resposta: Wazuh, Security Onion, OpenSearch

| Projeto | Versão estável hoje | Licença | Saúde | Avisos desde 2026-09 |
|---|---|---|---|---|
| Wazuh (`wazuh/wazuh`) | **v5.0.0** (2026-12-15). Linha 4.x em manutenção: `v4.14.12-rc2` (2026-12-15) e `v4.10.6-rc2` (2026-12-16). | Arquivo `LICENSE`: duas licenças. O motor (`src/engine/`) é AGPL-3.0; o restante, GPL-2.0, com bibliotecas em dupla. | Ativo, 18.342 estrelas | **45**. Altos de 2026-12-09 corrigidos na **4.14.10**: escrita arbitrária de arquivo por syslog sem autenticação (`CVE-2026-147500`), travessia de caminho pelo nome do agente (`CVE-2026-147499`), seguimento de link simbólico no logcollector (`CVE-2026-147497`). Alto de 2026-12-11 sem versão corrigida listada: `GHSA-r3pp-6jmj-frmq` (membros JSON duplicados no endpoint de eventos). |
| Security Onion (`Security-Onion-Solutions/securityonion`) | 3.5.0-20261208 (2026-12-09) | **Elastic License 2.0** (arquivo `LICENSE`) | Ativo, 5.075 estrelas | Não consultado |
| OpenSearch (`opensearch-project/OpenSearch`) | 3.10.1 e 2.19.9 (2026-12-16) | Apache-2.0 | Ativo, 14.177 estrelas | 1, médio |

Leitura.
- **Wazuh 5.** As notas da v5.0.0 (`https://github.com/wazuh/wazuh/releases/tag/v5.0.0`, via API, 2026-12-21) descrevem um transporte HTTPS novo entre agente e manager, que substitui o protocolo antigo, e o motor de análise reescrito (`wazuh-manager-analysisd`). É uma mudança de arquitetura com seis dias de vida. A ADR `seguranca/wazuh-5-agpl` adota a 5.x e já registra o ponto de telemetria da CTI. O que esta pesquisa acrescenta: **não foi confirmado** se os três avisos altos corrigidos na 4.14.10 se aplicam à 5.0.0, e há um aviso alto da 5.x sem correção listada. Recomendação, que não muda a ADR: manter a 5.x no laboratório e no piloto, e só levar para uma prefeitura depois de uma 5.0.x posterior, com o aviso `GHSA-r3pp-6jmj-frmq` resolvido. Quem decide a linha de produção é o dono `[humano]`.
- **Security Onion** é uma plataforma completa e madura, mas o repositório traz a Elastic License 2.0 (não é OSI nem FSF). Está fora pelo `produto/custo-zero-de-licenca` e pela proposta `produto/politica-de-licencas-osi-fsf`. A lista de componentes embutidos no Security Onion e as licenças de cada um **não foram lidas**.
- **OpenSearch** é Apache-2.0 e ativo. O Wazuh 5 empacota o próprio indexador (conhecimento geral, não conferido hoje). Troca de armazenamento não se justifica.
- **Integrar em vez de desenvolver.** Wazuh cobre SIEM, FIM, vulnerabilidades e resposta ativa. A spec `seguranca/deteccao-e-resposta` já limita o código próprio a regras, decoders e empacotamento.

## 2. Antivírus: ClamAV

| Versão estável hoje | Licença | Saúde | Avisos |
|---|---|---|---|
| **1.5.5** e **1.4.7** (ambas de 2026-11-18). Duas linhas recebem correção. | GPL-2.0 | Ativo, 7.900 estrelas, push 2026-12-20 | 0 no GitHub. Os avisos de CVE do ClamAV saem no blog da Talos, **não consultado**. |

A ADR `seguranca/antivirus-nos-pontos-de-passagem` não fixa a linha. Para operar o espelho e os `clamd` dos servidores, a escolha é a 1.4.x (suporte longo, conhecimento geral, **não confirmado nas notas oficiais**) ou a 1.5.x. Fica registrado como decisão técnica a fechar na prova em VM que a própria ADR já pede. Não há motivo para ADR nova.

## 3. Cadeia de software: cosign, Syft, Grype, SLSA, Scorecard

| Projeto | Versão estável hoje | Em uso no repositório (`ci/cadeia/ESTUDO.md`) | Licença | Avisos |
|---|---|---|---|---|
| cosign | **v3.1.7** (2026-12-17) | v3.1.6 | Apache-2.0 | 4 médios de 2026-12-03, corrigidos na 3.1.6 (verificação de atestado, carimbo RFC 3161, registry local) |
| Syft | v1.58.0 (2026-12-16) | v1.58.0 | Apache-2.0 | 1 médio em 2026-09-17, corrigido na 1.52.0 |
| Grype | **v0.124.0** (2026-12-17) | v0.122.1 | Apache-2.0 | 1 alto em 2025-11-24 (vazamento de credencial na saída JSON); nenhum desde 2026-09 |
| Scorecard | v5.7.0 (2026-11-19) | v5.7.0 | Apache-2.0 | Não consultado |
| SLSA GitHub Generator | v2.1.0 (**2025-02-24**); último push 2026-12-02 | não usado | Não confirmado | Não consultado |
| Checkov | 3.4.15 (2026-12-13) | não registrada | Não confirmado (a ADR diz Apache-2.0) | Não consultado |

Leitura.
- **cosign.** A ADR manda chave própria e sem Rekor público. A v3.1.7 traz suporte a chaves ECDSA P-384 (notas da release: `https://github.com/sigstore/cosign/releases/latest`, 2026-12-21), útil só para quem usa a infraestrutura pública. Para a Beta, o ganho da v3.1.7 é a correção cumulativa da 3.1.6. Os quatro avisos de dezembro afetam a **verificação** (atestados e carimbo), que é o lado que as prefeituras executam. Atualizar a ferramenta de verificação tem prioridade sobre a de assinatura.
- **Grype.** A versão registrada está duas minors atrás. A ADR `grype-e-checkov-sem-trivy` tira o Trivy por causa de um incidente (`GHSA-69fq-xp46-6x23`, citado no ESTUDO). Nada na pesquisa muda isso.
- **SLSA.** O gerador oficial de proveniência tem a última release em fevereiro de 2025. Pelo que a ADR de cosign decide (sem keyless, sem Rekor público), o gerador oficial, que se apoia no Sigstore público, não cabe. O caminho coerente é o que o `ci/cadeia` já tem: atestado in-toto assinado com a chave própria. O nível SLSA alcançável sem keyless **não foi confirmado** aqui. A spec `seguranca/cadeia-de-software-segura` deve declarar a meta em termos do que se verifica, não de um nível.
- **Scorecard.** Versão atual em uso. A linha de base registrada no ESTUDO é nota 4,0.

## 4. O que dá para integrar em vez de desenvolver

- Syft, Grype, Checkov, OSV-Scanner (v2.8.0, 2026-12-17, contra v2.7.1 em uso), cosign, Scorecard e in-toto cobrem a cadeia inteira. O código próprio é o `gate.py` e a orquestração em `ci/cadeia/`.
- Nenhuma peça avaliada aqui pede substituição. As atualizações estão em `atualizacoes-propostas-alicerce.md`.

## Fontes

- API do GitHub dos repositórios `wazuh/wazuh`, `Security-Onion-Solutions/securityonion`, `opensearch-project/OpenSearch`, `Cisco-Talos/clamav`, `sigstore/cosign`, `anchore/syft`, `anchore/grype`, `ossf/scorecard`, `slsa-framework/slsa-github-generator`, `bridgecrewio/checkov` e `google/osv-scanner`, acesso 2026-12-21.
- Arquivos `LICENSE` de `wazuh/wazuh` e `Security-Onion-Solutions/securityonion`, lidos pela API do GitHub em 2026-12-21.
- `https://github.com/sigstore/cosign/releases/latest`, acesso 2026-12-21. A página de visão geral de assinatura em `https://docs.sigstore.dev/cosign/signing/overview/` não devolveu o trecho procurado sobre Rekor v2, então nada foi concluído sobre ele.
