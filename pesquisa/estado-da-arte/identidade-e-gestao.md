# Estado da arte: identidade e gestão do BETA Alicerce

Data de acesso de todas as fontes: **2026-12-21**. Quando a tabela diz "API do GitHub", a fonte é `https://api.github.com/repos/<dono>/<repo>` (campos `license`, `archived`, `pushed_at`), `.../releases/latest` e `.../security-advisories`, consultados com `gh api`. Contagens de avisos valem para publicações de 2026-09-01 a 2026-12-21 e só cobrem avisos publicados no próprio repositório; CVE sem aviso no GitHub não aparece. "Não confirmado" marca o que não foi lido na fonte nesta rodada.

ADRs lidas: `produto/desenvolver-o-minimo`, `produto/custo-zero-de-licenca`, `identidade/identidade-multiprovedor-keycloak`, `identidade/servidor-de-dominio-ucs`, `gestao/beta-control-uem-multiplataforma`, `gestao/fleet-free-compilado-pela-beta`.

## Conclusão

| Peça adotada | Veredito | Motivo curto |
|---|---|---|
| Keycloak como broker | **Manter, mas atualizar a versão fixada** | Projeto saudável e Apache-2.0. O repositório fixa `26.4` e a linha atual é 26.8.4. Houve aviso crítico em 2026-11-19. |
| UCS (Nubus) como servidor de domínio | **Manter como proposta sob prova de conceito; risco de termos aberto** | A Univention move assinaturas para a marca Nubus. Os termos da edição gratuita não foram confirmados. |
| Fleet Free compilado pela Beta | **Manter; acompanhar tag** | Há `fleet-v5.0.1` (2026-12-19). Avisos de 2026 em SAML e MDM Apple exigem conferir o fork. |
| OpenUEM como fallback | **Manter como fallback** | Apache-2.0, ativo, ainda abaixo de 1.0. |
| Authentik, Zitadel, Rudder | **Não trocar** | Sem ganho que justifique reabrir decisões aceitas. |

## 1. Diretório e domínio: Samba AD, FreeIPA, UCS

| Projeto | Versão estável hoje | Licença | Saúde (API do GitHub) | Observação |
|---|---|---|---|---|
| Samba (`samba-team/samba`) | 4.25.3 (2026-12-10, valor de `pesquisa/componentes/licencas.yaml`, não relido hoje) | GPL-3.0 | Não arquivado, último push 2026-12-21, 1.167 estrelas (espelho) | É o motor de AD usado pelo UCS e pelo laboratório. |
| FreeIPA (`freeipa/freeipa`) | tag mais recente lida: `release-4-13-7` | GPL-3.0 | Último push 2026-12-17 | Sem releases no GitHub, só tags. Conhecimento geral, não conferido hoje: não entrega GPO para Windows nem ingresso de Windows como AD completo. Por isso não substitui Samba AD no cenário de convivência. |
| UCS / Nubus (`univention/univention-corporate-server`) | Número da versão do UCS: **não confirmado** (o repositório não publica releases) | AGPL-3.0 no repositório | Último push 2026-12-21, não arquivado | Veja o risco abaixo. |

Risco do UCS. A página oficial do produto (`https://www.univention.com/products/ucs/`, acesso 2026-12-21) diz que o UCS é "o ambiente de operação para o Nubus", que as assinaturas de IAM passam a ser geridas sob o produto Nubus e que os contratos existentes migram gradualmente para o nome Nubus. A página não fala de edição gratuita nem de termos de uso para operar várias prefeituras. A ADR `identidade/servidor-de-dominio-ucs` já trata isso como critério eliminatório da prova de conceito `[humano]`. Esta pesquisa confirma que o critério continua aberto e que a saída (Samba AD mais Keycloak, ambos livres e ativos) está disponível. Não há motivo para nova ADR agora.

## 2. Broker de identidade: Keycloak 26 contra Authentik e Zitadel

| Projeto | Versão estável hoje | Licença | Saúde | Avisos desde 2026-09 |
|---|---|---|---|---|
| Keycloak | **26.8.4** (2026-12-21) | Apache-2.0 | Último push 2026-12-21, 38.481 estrelas | 2 publicados. Crítico `CVE-2026-18963` (2026-11-19): tomada de conta sem autenticação pelo fluxo de redefinição de credenciais, corrigido na 26.4.15. Alto `CVE-2026-90997`. |
| Authentik | 2026.11.1 (2026-12-17) | MIT, com pasta `authentik/enterprise/` sob licença própria (arquivo `LICENSE` do repositório) | Ativo (push 2026-12-21) | 16, com mais de um crítico |
| Zitadel | v4.22.1 (2026-12-16) | AGPL-3.0 | Ativo | 28, com ao menos um crítico |

Leitura. O Keycloak tem a menor contagem de avisos, licença sem pasta paga e a maior comunidade, e a ADR já o escolheu pelo suporte a SAML, OIDC e brokering de AD, Entra e Google. O Authentik tem código "enterprise" no mesmo repositório, risco que a regra de custo zero já evita no Fleet e no Dokploy. O Zitadel é AGPL e teve mais avisos no período. Nada disso justifica reabrir a ADR.

Achado que mexe no repositório: `alicerce/infra/modulos/keycloak-servidor/variables.tf` fixa `quay.io/keycloak/keycloak:26.4`, e `alicerce/identidade/laboratorio-ad/scripts/06-keycloak.sh` e `alicerce/control/poc/fleet/keycloak-saml.sh` usam a mesma linha. É uma tag de linha, não de versão. Ela traz as correções 26.4.x que a Keycloak publicar, mas o ciclo de suporte da linha 26.4 **não foi confirmado**, e a tag flutuante impede reproduzir um build. Ver `atualizacoes-propostas-alicerce.md`.

## 3. Gestão de dispositivos: Fleet Free, OpenUEM, Rudder

| Projeto | Versão estável hoje | Licença | Saúde | Avisos desde 2026-09 |
|---|---|---|---|---|
| Fleet (`fleetdm/fleet`) | **fleet-v5.0.1** (2026-12-19). A ADR compila `fleet-v5.0.0` (2026-12-08). | MIT no núcleo e licença própria em `ee/` (arquivo `LICENSE`) | Ativo, 7.403 estrelas | 21. Crítico `GHSA-94f5-6j6w-r3rh` (2026-10-30): login SAML como qualquer usuário, corrigido na 4.88.2. Altos em MDM Apple e papéis (`GHSA-457h-jqcr-p2jc`, corrigido na 4.94.0). |
| OpenUEM (`open-uem/openuem-console`) | v0.12.0 (2026-03-07); último push 2026-11-29 | Apache-2.0 | Ativo, 133 estrelas, abaixo de 1.0 | Não consultado |
| Rudder (`Normation/rudder`) | 9.2.2 (2026-12-03) | GPL-3.0 | Ativo, 748 estrelas | Não consultado |

Leitura.
- **Fleet.** As correções citadas saíram em tags 4.x. **Não foi confirmado** que a tag `fleet-v5.0.0` as inclui nem que `fleet-v5.0.1` altera algo que o patch `semee/` quebre. A verificação é uma rodada de `fleet/build-semee.sh` na tag nova, como a ADR já manda. O aviso crítico de SAML pesa porque o painel da Beta usa justamente SAML com o Keycloak.
- **OpenUEM.** A ADR o deixa como fallback. Sem 1.0 e com 133 estrelas, ele é o elo mais fraco da cadeia, e a decisão atual (Fleet Free sem `ee/`) já se apoia nessa avaliação.
- **Rudder.** É gestão de configuração de servidores (regras declarativas; o detalhe de implementação é conhecimento geral, não conferido), não UEM de estações com macOS, Android e iOS. Ele não substitui o Fleet. Só compete com Ansible e OpenTofu para servidores, e a ADR `gestao/tudo-como-codigo` já resolve isso com os dois. Sem ação.

## 4. O que dá para integrar em vez de desenvolver

- O painel e o agente já são projetos existentes (Fleet, osquery). O código próprio é o fork mecânico `semee/` (23 pacotes de substituto). Esse fork é o maior custo recorrente de manutenção da gestão e cresce a cada tag do Fleet. O gatilho de saída já existe na ADR: voltar ao OpenUEM se o build deixar de ser mantível. Recomendação operacional: rodar o `build-semee.sh` contra cada tag de segurança do Fleet e registrar o tempo gasto, para o dono decidir com número se o fork continua barato.
- Nada em identidade pede código novo além do que a spec `identidade/servidor-de-identidade` já define.

## Fontes

- API do GitHub, repositórios e avisos citados acima, acesso 2026-12-21.
- `https://www.univention.com/products/ucs/`, acesso 2026-12-21.
- Arquivos `LICENSE` de `goauthentik/authentik` e `fleetdm/fleet`, lidos pela API do GitHub em 2026-12-21.
