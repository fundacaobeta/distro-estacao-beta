# Atualizações de versão propostas para o BETA Alicerce

Data da consulta: **2026-12-21**. Esta lista **não altera** `alicerce/**`, `config/**` nem `estacao/**`. Cada linha diz qual versão está fixada hoje, qual é a atual e o comando que confirma a atual. A aplicação de cada item é uma mudança própria, com teste, e depende de aprovação. Análise e fontes: `identidade-e-gestao.md`, `servidores.md` e `seguranca-e-cadeia.md`, nesta pasta.

Convenção dos comandos: `ULT` = `gh api repos/<dono>/<repo>/releases/latest --jq '[.tag_name,.published_at[:10]]|join(" ")'`. Para imagens, o segundo comando confirma que a tag existe no registro (`docker buildx imagetools inspect <imagem>:<tag>`), o que **não foi executado** nesta consulta.

## Prioridade alta (aviso de segurança publicado)

| Peça | Fixado hoje (onde) | Atual | Motivo | Comando de verificação |
|---|---|---|---|---|
| Keycloak | `26.4` (`alicerce/infra/modulos/keycloak-servidor/variables.tf`, `alicerce/identidade/laboratorio-ad/scripts/06-keycloak.sh`, `alicerce/control/poc/fleet/keycloak-saml.sh`) | 26.8.4 (2026-12-21) | Crítico `CVE-2026-18963` (2026-11-19), corrigido na 26.4.15. A tag de linha não identifica a versão. Suporte da linha 26.4: não confirmado. | `gh api repos/keycloak/keycloak/releases/latest --jq .tag_name` e `gh api repos/keycloak/keycloak/security-advisories --jq '.[]\|select(.cve_id=="CVE-2026-18963")\|.vulnerabilities[0].patched_versions'` |
| Blocky | `ghcr.io/0xerr0r/blocky:v0.28.2` (`alicerce/infra/modulos/dns-filtro/variables.tf`) | v0.38.0 (2026-12-04) | 9 avisos médios corrigidos em v0.37.0 e v0.38.0 | `gh api repos/0xERR0R/blocky/releases/latest --jq .tag_name` |
| Vaultwarden | 1.37.5 (`pesquisa/componentes/licencas.yaml`) | 1.38.0 (2026-12-20) | Linha 1.37.x recebeu correções de um alto e vários médios. Atualizar o par com os clientes Bitwarden. | `gh api repos/dani-garcia/vaultwarden/releases/latest --jq .tag_name` |
| Stalwart | `stalwartlabs/stalwart:latest` (`alicerce/workspace/poc/compose.yaml`) | v1.3.2 (2026-12-21) | Altos de dezembro: `GHSA-qx64-f4gw-9jmj` (1.3.2), `GHSA-m4r2-2mw2-rcfv` e `GHSA-6v92-3hf7-wpfg` (1.3.1). `latest` impede reproduzir. | `gh api repos/stalwartlabs/stalwart/releases/latest --jq .tag_name` |
| OpenTofu (execução no CI e na imagem de operação; o piso `>= 1.9.0` dos módulos fica) | não registrada | 1.13.12 (2026-12-17) | Alto `GHSA-fcgm-g35j-h6rw` (1.13.11) e médio `GHSA-6v8p-grxf-g7q5` (1.13.12) | `gh api repos/opentofu/opentofu/releases/latest --jq .tag_name` |
| cosign | v3.1.6 (`ci/cadeia/ESTUDO.md`) | v3.1.7 (2026-12-17) | A 3.1.6 corrigiu quatro avisos de verificação. A v3.1.7 traz P-384. Priorizar a ferramenta usada para **verificar**. | `gh api repos/sigstore/cosign/releases/latest --jq .tag_name` |
| Dokploy | tag 0.31 como base do patch (`alicerce/servidor/poc/nucleo/`) | v0.31.13 (2026-12-19) | 67 avisos desde 2026-09. Conferir se o patch `/proprietary` ainda se aplica à tag nova. | `gh api repos/Dokploy/dokploy/releases/latest --jq .tag_name` |
| Fleet | `fleet-v5.0.0` (`alicerce/control/poc/ESTUDO.md`, ADR do painel) | fleet-v5.0.1 (2026-12-19) | Rodar `fleet/build-semee.sh` na tag nova e conferir `go list -deps` sem `ee/` (CA11). Avisos altos de dezembro em MDM Apple e papéis. | `gh api repos/fleetdm/fleet/releases/latest --jq .tag_name` |

## Prioridade média (defasagem sem aviso conhecido)

| Peça | Fixado hoje (onde) | Atual | Comando de verificação |
|---|---|---|---|
| Grype | v0.122.1 (`ci/cadeia/ESTUDO.md`) | v0.124.0 (2026-12-17) | `gh api repos/anchore/grype/releases/latest --jq .tag_name` |
| OSV-Scanner | v2.7.1 (`ci/cadeia/ESTUDO.md`) | v2.8.0 (2026-12-17) | `gh api repos/google/osv-scanner/releases/latest --jq .tag_name` |
| Unbound | `klutchell/unbound:1.22.0` (`alicerce/infra/modulos/dns-filtro/variables.tf`) | 1.26.3 (2026-12-09, tag `release-1.26.3` do upstream). Existência da tag da imagem `klutchell`: não confirmada. | `gh api repos/NLnetLabs/unbound/releases/latest --jq .tag_name` |
| restic | `restic/restic:0.18.0` (`alicerce/infra/modulos/backup/variables.tf`) | 0.20.0 (2026-11-19) | `gh api repos/restic/restic/releases/latest --jq .tag_name` |
| GLAuth | `ghcr.io/glauth/glauth:v2.4.0` (`alicerce/infra/modulos/diretorio/variables.tf`) | `GLAuth-v2.5.5` (2026-11-21). O nome da tag da imagem pode diferir. | `gh api repos/glauth/glauth/releases/latest --jq .tag_name` |
| Jitsi | `jitsi/*:stable` (`alicerce/workspace/poc/compose.yaml`) | release 2.0.11653 (2026-12-21). Tag equivalente da imagem: não confirmada. | `gh api repos/jitsi/jitsi-meet/releases/latest --jq .tag_name` |
| Registry local | `registry:2` (edição servidor, segundo a ADR do Dokploy) | `distribution` v3.1.4 (2026-12-08). Compatibilidade da v3 com o rollback do Dokploy: não confirmada. | `gh api repos/distribution/distribution/releases/latest --jq .tag_name` |

## Sem ação (já na atual)

| Peça | Fixado | Comando |
|---|---|---|
| Valkey | `valkey/valkey:8.1.13-alpine3.25`. A linha 8.1 está em 8.1.13. A linha mais nova é a 9.2.2. | `gh api repos/valkey-io/valkey/releases --jq '[.[].tag_name]\|map(select(startswith("8.1")))\|.[0]'` |
| oauth2-proxy | `v7.15.6` | `gh api repos/oauth2-proxy/oauth2-proxy/releases/latest --jq .tag_name` |
| Syft | v1.58.0 | `gh api repos/anchore/syft/releases/latest --jq .tag_name` |
| Scorecard | v5.7.0 | `gh api repos/ossf/scorecard/releases/latest --jq .tag_name` |

## Retida de propósito

| Peça | Motivo |
|---|---|
| Wazuh 5.0.0 (atual, 2026-12-15) | Versão com seis dias e arquitetura nova. Não subir produção até uma 5.0.x posterior e até saber se os avisos corrigidos na 4.14.10 valem para a 5.0.0. Comando: `gh api repos/wazuh/wazuh/releases --jq '[.[].tag_name]\|.[0:6]'`. |
| ClamAV | Escolher entre 1.4.7 e 1.5.5 na prova em VM. Comando: `gh api repos/Cisco-Talos/clamav/releases --jq '[.[].tag_name]\|.[0:4]'`. |

## Limites

- Todas as versões vêm de `releases/latest` do GitHub em 2026-12-21. Pré-lançamentos ficam de fora. Tags de imagem em registro (Quay, GHCR, Docker Hub) não foram consultadas.
- Esta lista não testa compatibilidade. Cada troca precisa passar pelo `testar.sh` da área e, nos casos de Keycloak, Fleet e Dokploy, pela prova que a ADR correspondente descreve.
