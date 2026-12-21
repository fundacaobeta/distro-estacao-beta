# Estado da arte: servidores do BETA Alicerce

Data de acesso de todas as fontes: **2026-12-21**. A fonte é a API do GitHub (`https://api.github.com/repos/<dono>/<repo>`, campos `license`, `archived`, `pushed_at`, `releases/latest`, `security-advisories`), lida com `gh api`. Contagens de avisos valem para 2026-09-01 a 2026-12-21 e só cobrem avisos publicados no repositório do próprio projeto. "Não confirmado" marca o que não foi lido na fonte. O que vem de conhecimento geral está dito no texto.

ADRs lidas: `servidores/dokploy-nucleo-compilado-pela-beta`, `servidores/workspace-na-versao-1`, `servidores/workspace-sem-editor-nat-e-jitsi-por-oidc`, `servidores/gerenciador-de-senhas-vaultwarden`, `servidores/dns-filtro-blocky`, `gestao/opentofu-em-vez-de-terraform`, `produto/custo-zero-de-licenca`, `produto/desenvolver-o-minimo`.

## Conclusão

| Peça adotada | Veredito | Motivo curto |
|---|---|---|
| Dokploy compilado sem `/proprietary` | **Manter, com ressalva de segurança** | Alternativas livres existem, mas nenhuma é claramente melhor. O histórico de avisos de isolamento entre organizações pesa menos com uma instância por prefeitura. |
| Stalwart, Nextcloud, Jitsi | **Manter; parar de usar `latest` e `stable`** | Projetos ativos. Stalwart teve 4 avisos altos em dezembro e tem edição paga no mesmo repositório. |
| Vaultwarden | **Manter; atualizar para 1.38.0** | Ativo, 20 avisos no período, quase todos de gravidade média. |
| Blocky | **Manter; atualizar com urgência** | O módulo fixa v0.28.2 e a versão atual é v0.38.0, com 9 avisos corrigidos entre elas. |
| OpenTofu | **Manter; subir o piso** | Versão atual 1.13.12. Dois avisos de 2026-12, um alto (verificação de chave de bastion SSH). |

## 1. Plataforma de aplicativos: Dokploy contra Coolify, CapRover e Portainer

| Projeto | Versão estável hoje | Licença (arquivo no repositório) | Saúde | Avisos desde 2026-09 |
|---|---|---|---|---|
| Dokploy | v0.31.13 (2026-12-19) | Apache-2.0, exceto pastas `/proprietary` sob licença própria (`LICENSE.MD`, `LICENSE_PROPRIETARY.md`) | Ativo, 39.151 estrelas | **67**, de média a crítica (isolamento entre organizações, injeção de comando, escalada local no `install.sh`). Nenhum publicado em dezembro. Um crítico (`CVE-2026-129316`) sem versão corrigida no metadado. |
| Coolify | v4.7.13 (2026-12-19) | Apache-2.0 (API do GitHub) | Ativo, 68.524 estrelas | 9, com 2 críticos de 2026-12-01 (isolamento entre equipes e composição Docker), corrigidos nas 4.1.1 e 4.2.0 |
| CapRover | v1.17.0 (2026-12-12) | Apache-2.0 (`LICENSE`) | Ativo, 15.217 estrelas | Não consultado |
| Portainer CE | 2.45.6 (2026-12-17) | Zlib (API do GitHub) | Ativo, 39.025 estrelas | **42**, incluindo críticos. Edição Business é paga (conhecimento geral, não conferido hoje). |

Leitura.
- **Licença.** Só o Dokploy mistura código proprietário no repositório. Isso obriga a Beta a manter o patch de compilação (`alicerce/servidor/poc/nucleo/`). O Coolify e o CapRover são Apache-2.0 inteiros e dispensam esse patch. É o principal argumento a favor de reavaliar, e vem do `desenvolver-o-minimo`: um patch a menos para manter.
- **Segurança.** A quantidade de avisos do Dokploy é alta, mas a maioria é de autorização entre organizações. Com **uma instância por prefeitura** (`produto/custo-zero-de-licenca`), esse tipo de falha perde alcance. O ponto que não perde é o aviso de escalada local e de injeção de comando em quem já tem sessão autenticada. O oauth2-proxy na frente do painel, já previsto na ADR, reduz a superfície.
- **Funções.** Não foi medido nesta pesquisa se o Coolify cobre rollback com registry local, backup para o Garage e uma API de OpenTofu equivalente às do Dokploy. **Não confirmado.**
- **Decisão.** Nenhum argumento fecha a questão sem medir. Fica uma ADR Proposta para fazer uma prova de conceito comparativa de uma semana com Coolify (ver `docs/adr/servidores/reavaliar-dokploy-com-coolify.md`). Ela não muda a ADR Aceita (delegado) do Dokploy.

Fixação de versão: o módulo `alicerce/infra/modulos/aplicacao` usa a imagem da Beta `dokploy-nucleo:1.0.0` por padrão, e o patch parte da tag 0.31. A tag atual é v0.31.13. Ver `atualizacoes-propostas-alicerce.md`.

## 2. Workspace: Stalwart, Nextcloud, Jitsi

| Projeto | Versão estável hoje | Licença | Saúde | Avisos desde 2026-09 |
|---|---|---|---|---|
| Stalwart (`stalwartlabs/stalwart`) | v1.3.2 (2026-12-21) | Pasta `LICENSES/` traz AGPL-3.0-only, Apache-2.0, MIT, Unlicense **e `LicenseRef-SEL`** (a licença de edição Enterprise) | Ativo, 17.058 estrelas. Três versões em oito dias. | 28. Altos de dezembro: OAuth dinâmico com acesso total (`GHSA-qx64-f4gw-9jmj`, corrigido na 1.3.2), memória no parser de cabeçalhos e MTA-STS sem verificação de certificado (1.3.1), anexos ilimitados (1.2.4). |
| Nextcloud (`nextcloud/server`) | v35.0.4 (2026-12-10) | AGPL-3.0 | Ativo, 37.940 estrelas | 0 no repositório. Os avisos do Nextcloud saem em outro repositório de avisos, **não consultado**. |
| Jitsi Meet (`jitsi/jitsi-meet`) | release 2.0.11653 (2026-12-21) | Apache-2.0 | Ativo, 30.459 estrelas | Não consultado |

Leitura.
- O Stalwart tem edição paga no mesmo repositório, e a ADR de custo zero já a exclui. Falta uma trava técnica: a PoC em `alicerce/workspace/poc/compose.yaml` usa `stalwartlabs/stalwart:latest`. Com ritmo de três versões em oito dias e quatro avisos altos em um mês, `latest` não é aceitável fora de laboratório.
- O Jitsi usa a tag `stable` nas imagens `jitsi/prosody`, `jitsi/jicofo`, `jitsi/jvb` e `jitsi/web`. Mesmo risco de reprodutibilidade.
- Alternativas maduras para correio (Mox, Mailcow, Mailu) e para chat (Zulip, Matrix) **não foram avaliadas nesta rodada** (limite de buscas). Não há evidência de que alguma troque o Stalwart com ganho.
- O módulo `alicerce/infra/modulos/workspace` já recusa por regex editores de escritório (LibreOffice, Collabora, ONLYOFFICE), de acordo com `aplicativos/escritorio-somente-artcraft`. A referência a `collabora/code:latest` que aparece em `tests/workspace.tftest.hcl` é o caso de teste dessa recusa, não uso.

## 3. Gerenciador de senhas: Vaultwarden

| Versão estável hoje | Licença | Saúde | Avisos desde 2026-09 |
|---|---|---|---|
| **1.38.0** (2026-12-20). `licencas.yaml` registra 1.37.5 (2026-11-01). | AGPL-3.0 | Ativo, 72.999 estrelas, push em 2026-12-20 | 20. Um alto em 2026-10-28 (membro revogado mantém leitura na organização, corrigido na 1.37.4). Os demais são médios ou baixos, entre eles esgotamento de memória sem autenticação e tokens de "lembrar dispositivo" do 2FA, corrigidos na 1.37.4 e 1.37.5. |

O projeto é não oficial em relação à Bitwarden (conhecimento geral), e a ADR já adota os clientes oficiais. O risco real é a deriva de compatibilidade entre cliente e servidor a cada versão do cliente. A mitigação é fixar o par (servidor, cliente) e testar antes de empacotar o `.deb`. Quem opera instância de tenant deve estar na 1.38.0 ou mais.

## 4. DNS com filtro: Blocky, Technitium, AdGuard Home

| Projeto | Versão estável hoje | Licença | Saúde | Avisos |
|---|---|---|---|---|
| Blocky | **v0.38.0** (2026-12-04). O módulo fixa v0.28.2. | Apache-2.0 | Ativo, 7.343 estrelas | 9 desde 2026-09, todos de gravidade média, corrigidos em v0.37.0 e v0.38.0 |
| Technitium DNS | v15.6.2 (2026-10-17) | GPL-3.0 | Ativo, 10.652 estrelas. Release mais antiga: dois meses. | 0 publicados |
| AdGuard Home | v1.0.3 (2026-12-21) | GPL-3.0 | Ativo, 39.446 estrelas | 2 desde 2026-06 |

Leitura. O Blocky continua adequado: configuração em arquivo, sem banco, bom para GitOps (`gestao/tudo-como-codigo`). Technitium e AdGuard Home trazem painel web, mas o painel vira estado fora do repositório do tenant, o que a ADR evita. Não há razão para trocar. A numeração v1.0.x do AdGuard Home é incomum em relação à série anterior. O motivo **não foi confirmado**. O que muda é a versão: v0.28.2 está dez versões menores atrás e fora de correção de segurança. O módulo `unbound` também está defasado (`klutchell/unbound:1.22.0` contra 1.26.3 nas notas de `licencas.yaml`).

## 5. OpenTofu

| Versão estável hoje | Licença | Saúde | Avisos desde 2026-09 |
|---|---|---|---|
| **1.13.12** (2026-12-17) | MPL-2.0 | Ativo, 31.306 estrelas, push em 2026-12-19 | 2. Alto `GHSA-fcgm-g35j-h6rw` (2026-12-04): chave de bastion SSH fixada é ignorada. Corrigido nas 1.12.13 e 1.13.11. Médio `GHSA-6v8p-grxf-g7q5` (2026-12-17): módulo de terceiros lê arquivo arbitrário. Corrigido nas 1.12.14 e 1.13.12. |

Os módulos exigem `>= 1.9.0` (`versions.tf`). Esse piso é de compatibilidade e continua certo para o HCL. O piso de **execução** do CI e da imagem de operação deve ser ≥ 1.13.12 ou ≥ 1.12.14. Não confirmado: se algum módulo da Beta usa SSH com bastion (o aviso só afeta quem usa).

## 6. O que dá para integrar em vez de desenvolver

- Se a prova de conceito com Coolify mostrar paridade, a Beta deixa de manter o patch `/proprietary` do Dokploy. Hoje é o maior código próprio de servidor.
- DNS, senhas, correio, vídeo e arquivos já são integração pura (configuração e módulos). O único código próprio relevante é o empacotamento.

## Fontes

- API do GitHub dos repositórios `Dokploy/dokploy`, `coollabsio/coolify`, `caprover/caprover`, `portainer/portainer`, `stalwartlabs/stalwart`, `nextcloud/server`, `jitsi/jitsi-meet`, `dani-garcia/vaultwarden`, `0xERR0R/blocky`, `TechnitiumSoftware/DnsServer`, `AdguardTeam/AdGuardHome`, `opentofu/opentofu`, acesso 2026-12-21.
- Arquivos `LICENSE.MD` (Dokploy), `LICENSE` (CapRover) e `LICENSES/` (Stalwart), lidos pela API do GitHub em 2026-12-21.
