# Changelog

Todas as mudanças relevantes do repositório ficam neste arquivo. O formato segue o [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/) e o versionamento segue o [SemVer](https://semver.org/lang/pt-BR/) na forma 0.y.z, conforme [produto/versao-0-1-0-e-versionamento](docs/adr/produto/versao-0-1-0-e-versionamento.md). As notas completas, com evidências e limites, estão em [docs/RELEASE-0.1.0.md](docs/RELEASE-0.1.0.md).

## [0.1.0] - Não publicada

Primeira versão do ecossistema Estação Beta e BETA Alicerce. É um protótipo testado em contêiner e no CI do GitHub; o pendrive x86 deu boot em QEMU no CI. Nada foi provado em máquina real.

### Adicionado

- Licença MIT para o código (`LICENSE`) e CC BY 4.0 para imagens geradas e textos (`LICENSE-CONTEUDO`), por decisão do dono em 28/12/2026. Escopo em `docs/LICENCAS.md`.

#### Estação
- Imagens em Debian 13, Fedora bootc 43 e AlmaLinux 10 bootc (edição Lite nas três bases, Comum no Debian) e desenho da edição Workstation, com imagem Debian arm64 construída e verificada em contêiner.
- Políticas da estação: travas contra instalação sem a TI, regras de rede, auditoria, Chromium gerenciado e certificados (ICP-Brasil, Kerberos).
- Instalador por perfil de uso e primeiro boot.
- Kit Windows (instalação e GPO) para máquinas em convivência.
- Pacotes próprios: fontes métricas e tema.

#### BETA Alicerce
- Agente Beta em Rust e contrato de telemetria `beta.telemetria/v1`.
- Extensão de navegador.
- Provas de conceito em contêiner: gestão de dispositivos (Fleet e OpenUEM), identidade (Samba AD e Keycloak), servidor de aplicações (Dokploy), imagem de servidor, infraestrutura como código (OpenTofu), gerenciador de senhas (Vaultwarden) e workspace (Stalwart, Nextcloud e Jitsi).

#### Configuração como código
- Contrato do tenant (esquema e núcleo 1.0.0), quatro tenants de exemplo, composição, validação, geração de pacote e assinatura.

#### Laboratório
- Rodada 1 de medições (RAM, fidelidade do ArtCraft, agentes), laboratórios de detecção, antivírus, Wine e DNS.
- Pendrive de teste com seis candidatas, gravador e manifesto `beta.pendrive/v2`, com boot UEFI em QEMU no CI.
- Bancada x86 e contrato `beta.bancada/v1`.

#### Qualidade e segurança
- Avaliações de qualidade (`make avaliar`) e placar.
- Cadeia de software: varreduras com ferramentas de digest fixado, SBOM e linha de base.
- Pesquisa de compras públicas e modelo de termo de referência.

#### Documentação
- Specs e ADRs por domínio, ROADMAP, notas da versão e esquema de versionamento.
- Scripts de preparação da versão (`ci/release/preparar.sh`), sem publicação.

[0.1.0]: https://github.com/fundacaobeta/distro-estacao-beta/releases/tag/v0.1.0
