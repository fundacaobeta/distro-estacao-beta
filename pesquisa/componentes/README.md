# Componentes: licenças e edições

Pesquisa de 2026-12-17 sobre 53 componentes candidatos. Os dados completos e as URLs de cada fonte estão em [`licencas.yaml`](licencas.yaml). `sh testar.sh` valida o arquivo (campos obrigatórios, veredito válido, fonte em URL, os 53 componentes presentes), sem rede.

**Método.** Licença e versão vieram de `gh api` (leitura) e do arquivo LICENSE de cada repositório. Edições pagas vieram das páginas oficiais de preço e de edições quando elas puderam ser extraídas. Não houve Docker nem download de imagem. O que não foi conferido na fonte está marcado `nao_verificado` no YAML.

**Lacunas desta rodada** (nada disso foi inventado):
- RAM mínima documentada só foi lida para o Keycloak (1250 MB por Pod). Nos demais, `ram_minima` é `nao_verificado`.
- A coluna de linguagem vem do conhecimento geral sobre cada projeto, não da documentação.
- Mudança de licença nos últimos 3 anos: confirmada no texto atual só para Wazuh (v5) e Teleport (restrição nos binários). Zabbix (GPL para AGPL em 2024) e NetBird (divisão BSD e AGPL) dependem de conferir o histórico. Nos demais, `nao_verificado`.
- Páginas de preço não lidas: Smallstep e Fleet (a lista de recursos por plano), OPNsense Business, Bareos, Proxmox, GLPI Network, Grafana Enterprise.
- Datas de versão ausentes (`?`) nos projetos sem release no GitHub (FreeIPA, Guacamole, Foreman, OPNsense, Ceph, Proxmox).

## Tabela

| Componente | SPDX do núcleo | Edição paga | Versão (data) | Veredito |
|---|---|---|---|---|
| Keycloak | Apache-2.0 | não | 26.8.3 (2026-12-15) | custo zero ok |
| FreeIPA | GPL-3.0-or-later | não | 4.13.7 (?) | custo zero ok |
| Samba (inclui Samba AD DC) | GPL-3.0-or-later | não | 4.25.3 (2026-12-10) | custo zero ok |
| SSSD | GPL-3.0-or-later | não | 2.13.2 (2026-11-06) | custo zero ok |
| midPoint (Evolveum) | EUPL-1.2 | sim | 4.8.12 LTS (?) | ok com ressalva |
| Apache Guacamole | Apache-2.0 | não | 1.6.0 (?) | custo zero ok |
| OpenBao | MPL-2.0 | não | 2.7.3 (2026-11-19) | custo zero ok |
| step-ca (Smallstep) | Apache-2.0 | sim | 0.31.0 (2026-12-16) | custo zero ok |
| Fleet (fleetdm) | MIT | sim | 5.0.0 (2026-12-08) | ok com ressalva |
| Headwind MDM (Community) | Apache-2.0 | sim | 5.41.4 (2026-11-06) | ok com ressalva |
| NanoMDM | MIT | não | 0.9.0 (2025-12-25) | custo zero ok |
| MicroMDM | MIT | não | 1.13.1 (2025-10-17) | custo zero ok |
| Ansible (ansible-core) | GPL-3.0-or-later | sim | 2.22.1 (2026-11-30) | custo zero ok |
| AWX | Apache-2.0 | sim | 24.6.1 (2024-07-02) | fora |
| GLPI | GPL-3.0-or-later | sim | 12.0.3 (2026-12-02) | ok com ressalva |
| GLPI Agent | GPL-2.0-or-later | não | 1.22 (2026-12-15) | custo zero ok |
| MeshCentral | Apache-2.0 | não | 1.3.2 (2026-11-25) | custo zero ok |
| RustDesk Server (OSS) | AGPL-3.0 | sim | 1.1.16 (2026-07-20) | ok com ressalva |
| Foreman | GPL-3.0-or-later | sim | tag 3.x (?) | custo zero ok |
| OpenSCAP | LGPL-2.1-or-later | não | 1.4.6 (2026-10-22) | custo zero ok |
| SCAP Security Guide (ComplianceAsCode/content) | BSD-3-Clause | não | 0.1.83 (2026-11-27) | custo zero ok |
| Wazuh | GPL-2.0-only | nao (serviços de suporte e nuvem) | 5.0.0 (2026-12-15) | ok com ressalva |
| osquery | Apache-2.0 OR GPL-2.0-only | não | 5.24.1 (2026-10-29) | custo zero ok |
| PacketFence | GPL-2.0 | não verificado | 15.2.0 (2026-08-24) | custo zero ok |
| FreeRADIUS | GPL-2.0 | não | 3.2.11 (2026-11-26) | custo zero ok |
| OPNsense (Community Edition) | BSD-2-Clause | sim | tag 26.x (?) | custo zero ok |
| Unbound | BSD-3-Clause | não | 1.26.3 (2026-12-09) | custo zero ok |
| Squid | GPL-2.0-or-later | não | 7.8 (2026-10-30) | custo zero ok |
| WireGuard | GPL-2.0 | não | wireguard-tools v1.0.20260223 (2026-02-23) | custo zero ok |
| NetBird | BSD-3-Clause | sim | 0.85.1 (2026-12-11) | ok com ressalva |
| Headscale | BSD-3-Clause | não | 0.29.8 (2026-11-26) | custo zero ok |
| Suricata e regras ET Open | GPL-2.0 | sim | 8.0.9 (2026-12-15) | custo zero ok |
| Zeek | BSD-3-Clause | não | 9.0.2 (2026-12-02) | custo zero ok |
| Grafana | AGPL-3.0 | sim | 13.4.0 (2026-12-08) | custo zero ok |
| Prometheus | Apache-2.0 | não | 3.17.0 (2026-12-11) | custo zero ok |
| Zabbix | AGPL-3.0 | nao (suporte comercial) | 8.0.0 (?) | ok com ressalva |
| Grafana Loki | AGPL-3.0 | sim | 3.7.11 (2026-11-27) | custo zero ok |
| VictoriaLogs | Apache-2.0 | sim | 1.56.0 (2026-12-11) | custo zero ok |
| NetBox | Apache-2.0 | sim | 4.7.7 (2026-12-08) | custo zero ok |
| Oxidized | Apache-2.0 | não | 0.38.1 (2026-12-04) | custo zero ok |
| restic | BSD-2-Clause | não | 0.20.0 (2026-11-19) | custo zero ok |
| Bareos | AGPL-3.0-only | sim | 26.0.0 (2026-12-16) | ok com ressalva |
| Proxmox VE | AGPL-3.0 | sim | 9.3 (?) | ok com ressalva |
| Proxmox Backup Server | AGPL-3.0 | sim | nao_verificado (?) | ok com ressalva |
| Ceph | LGPL-2.1 OR LGPL-3.0 | não | Umbrella (?) | custo zero ok |
| OpenZFS | CDDL-1.0 | não | 2.4.5 (2026-12-03) | ok com ressalva |
| DFIR-IRIS | LGPL-3.0 | não verificado | 2.4.29 (2026-08-10) | custo zero ok |
| Open Policy Agent | Apache-2.0 | não | 1.23.3 (2026-12-16) | custo zero ok |
| conftest | Apache-2.0 | não | 0.71.1 (2026-10-06) | custo zero ok |
| Clevis | GPL-3.0-or-later | não | 25 (2026-11-18) | custo zero ok |
| Tang | GPL-3.0-or-later | não | 16 (2026-10-29) | custo zero ok |
| Teleport Community Edition | AGPL-3.0 | sim | 18.11.10 (2026-11-16) | fora |
| Vaultwarden | AGPL-3.0 | não | 1.37.5 (2026-11-01) | ok com ressalva |

## Fora

- **Teleport Community Edition.** Os binários oficiais têm licença comercial gratuita só para empresas com menos de 100 funcionários e menos de US$ 10 milhões de receita por ano. O código AGPL só é livre ao compilar sozinho, sem suporte e sem as funções da pasta `e/`. SSO por OIDC, SAML e AD fica só no Enterprise. Fonte: matriz de edições e README do repositório.
- **AWX.** Licença Apache-2.0, mas sem release desde 2024-07-02 (o README fala em releases pausadas) e instalação voltada ao operador do Kubernetes. O desenho não tem Kubernetes. O Ansible puro cobre servidores e Windows.

## Ok com ressalva

- **midPoint.** Código EUPL-1.2. Documentação CC BY-NC-ND, que não pode ser adaptada nos manuais da Beta. Se as releases de manutenção LTS ficam só para assinantes: não verificado.
- **Fleet.** Núcleo MIT, mas `ee/` só pode ir a produção com assinatura. Premium: US$ 7,00 por host por mês, cerca de US$ 588 mil por ano para 7 mil hosts. A PoC de #54 precisa listar o que o plano Free trava.
- **Headwind MDM.** Community Apache-2.0. Controle remoto e filtro de URL são add-on pago (US$ 990).
- **GLPI.** Núcleo GPL-3.0. Plugins avançados (como o GLPI AI e fluxos) são do GLPI Network.
- **RustDesk Server.** O OSS é AGPL-3.0, sem console de usuários, grupos e permissões. Isso fica no Server Pro, pago por ano.
- **Wazuh.** A v5 passou o motor para AGPL-3.0 e as bibliotecas para licença dupla GPL-2.0 ou AGPL-3.0. Sem modificação própria, o efeito prático é pequeno, mas conta como mudança de licença (#48).
- **NetBird.** Cliente BSD-3-Clause, servidor de gestão AGPL-3.0. Aprovação de dispositivos, postura e MDM são listadas no plano Business da nuvem. Falta conferir o que o servidor hospedado tem.
- **Zabbix.** AGPL-3.0, com troca de licença provável em 2024 e documentação que não pode ser redistribuída.
- **Bareos.** AGPL-3.0, com pacotes de assinatura e pacote da comunidade. O que a assinatura inclui a mais não foi confirmado.
- **Proxmox VE e Proxmox Backup Server.** AGPL-3.0. O repositório `no-subscription` é gratuito, mas a documentação do fabricante o indica para testes e não para produção.
- **OpenZFS.** CDDL-1.0, incompatível com a GPL do kernel. No Debian 13, `zfs-dkms` está em `contrib`. Para Alma 10 há repositório EL10 do OpenZFS. DKMS pode quebrar a cada kernel, e Secure Boot exige assinar o módulo.
- **Vaultwarden.** Projeto não oficial. Já existe decisão pelo Bitwarden (#70).

## Perfis de conformidade (OpenSCAP e SCAP Security Guide)

| Alvo | Perfis no repositório `ComplianceAsCode/content` |
|---|---|
| Debian 13 | **CIS sim:** `cis_level1_server`, `cis_level1_workstation`, `cis_level2_server`, `cis_level2_workstation`. Também `anssi_bp28_*` e `standard`. |
| Ubuntu 24.04 | `cis_level1_*`, `cis_level2_*` (servidor e estação) e `stig` |
| Fedora | `cis`, `cis_server_l1`, `cis_workstation_l1`, `cis_workstation_l2`, `ospp`, `pci-dss` |
| Alma 10 | Não há produto `almalinux10` no repositório. `almalinux9` e `rhel10` têm `cis`, `cis_server_l1`, `cis_workstation_l1` e `cis_workstation_l2`. Se o pacote do Alma 10 traz conteúdo próprio: não verificado. |

Os perfis são da comunidade ComplianceAsCode. Não equivalem ao benchmark oficial do CIS, que é publicado em outro documento com outra licença.
