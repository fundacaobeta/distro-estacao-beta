# Decisões arquiteturais (ADRs)

Formato Michael Nygard (Contexto, Decisão, Status, Consequências). Uma decisão por arquivo, organizada por domínio e **sem numeração sequencial**. A ordem cronológica vem do campo `Data`.

**Status:** *Aceito* é decisão do dono do produto. *Aceito (delegado)* é decisão tomada pelo coordenador por delegação do dono, que pode revê-la a qualquer momento. *Proposto* é recomendação que ainda depende de confirmação ou de medição.

Cada ADR tem um único status. Quando uma decisão tem partes com status diferentes (por exemplo, uma aceita pelo dono, outra aceita por delegação e outra ainda proposta), cada parte vira uma ADR própria, com referência cruzada. Exceções: `identidade/servidor-de-dominio-ucs`, `laboratorio/pendrives-de-teste-bootaveis` e `seguranca/wazuh-5-agpl` (as decisões T34, T36 e T37 são Aceito (delegado)), descritas em seus próprios campos Status.


## produto

| ADR | Status |
|---|---|
| [Upstream first com o ArtCraft](produto/contribuicao-upstream-artcraft.md) | Aceito |
| [Custo zero de licença, com custos obrigatórios de plataforma aceitos](produto/custo-zero-de-licenca.md) | Aceito |
| [Desenvolver o mínimo e integrar projetos existentes](produto/desenvolver-o-minimo.md) | Aceito |
| [Equipe mínima: uma IA, uma ou duas pessoas e a comunidade](produto/equipe-ia-e-comunidade.md) | Aceito |
| [Licença MIT para o código e CC BY 4.0 para o conteúdo](produto/licenca-mit-para-o-codigo.md) | Aceito |
| [Modelo comercial: software aberto e operação gerenciada a 20% da nuvem](produto/modelo-comercial-aberto-20-por-cento.md) | Aceito |
| [Monorepo para a Estação Beta e o BETA Alicerce](produto/monorepo.md) | Aceito |
| [Nome da distro e do ecossistema: Estação Beta e BETA Alicerce](produto/nome-do-ecossistema.md) | Aceito |
| [Componentes críticos só com licença OSI ou FSF](produto/politica-de-licencas-osi-fsf.md) | Proposto |
| [Produto nacional com Betim como ambiente de homologação](produto/produto-nacional-betim-homologacao.md) | Aceito |
| [Dois sites públicos em `apps/`: um da Estação e um do BETA Alicerce](produto/dois-sites-estacao-e-alicerce.md) | Aceito |
| [Versão 0.1.0 e esquema de versionamento](produto/versao-0-1-0-e-versionamento.md) | Aceito (delegado) |

## estacao

| ADR | Status |
|---|---|
| [Base da distro](estacao/base-da-distro.md) | Proposto |
| [Imagens Fedora bootc usam uma release suportada](estacao/fedora-bootc-release-suportada.md) | Aceito (delegado) |
| [Chromium como navegador padrão](estacao/chromium-navegador-padrao.md) | Aceito |
| [Duas edições client: Lite e Comum](estacao/duas-edicoes-lite-e-comum.md) | Substituído por estacao/edicoes-lite-comum-escolar |
| [Três edições client: Lite, Comum e Escolar](estacao/edicoes-lite-comum-escolar.md) | Aceito |
| [Quarta edição client: a Workstation existe](estacao/quarta-edicao-workstation.md) | Aceito |
| [Workstation: desenho técnico (imagem própria, piso de 16 GB e GPU, camada de pacotes)](estacao/edicao-workstation.md) | Proposto |
| [Workstation: exceções às travas só por perfil, com auditoria](estacao/workstation-excecoes-as-travas.md) | Proposto |
| [Workstation: Mesa livre por padrão, driver proprietário da NVIDIA só por exceção](estacao/workstation-driver-nvidia.md) | Aceito (delegado) |
| [VSCodium é módulo opcional, ligado pela TI, e não padrão da Workstation](estacao/vscodium-modulo-opcional.md) | Aceito |
| [Prazo de correção do Chromium gerenciado: 7 dias, 48 horas se explorada, 30 dias sem correção](estacao/prazo-de-correcao-do-chromium.md) | Aceito (delegado) |
| [Orca fora da imagem Workstation: cada pessoa o instala no próprio ambiente](estacao/orca-fora-da-imagem-workstation.md) | Aceito (delegado) |
| [Fontes métricas livres e substitutas do Zorin](estacao/fontes-metricas-livres.md) | Aceito |
| [Imagem imutável gerada por CI é preferida](estacao/imutavel-preferido.md) | Aceito (delegado) |
| [O instalador pergunta o uso da máquina e aplica um perfil](estacao/instalador-pergunta-o-uso.md) | Aceito |
| [Kit de instalação Windows (XP, 7, 10 e 11) para as máquinas em convivência](estacao/kit-windows-convivencia.md) | Aceito |
| [Kit Windows: níveis de suporte por versão](estacao/kit-windows-niveis-por-versao.md) | Aceito (delegado) |
| [Chromium personalizado para a Beta, sem fork](estacao/navegador-personalizado-sem-fork.md) | Aceito |
| [Nenhuma instalação pelo usuário sem aprovação da TI](estacao/nenhuma-instalacao-sem-ti.md) | Aceito |
| [Visual inspirado no Zorin, sem derivar do Zorin](estacao/visual-inspirado-no-zorin.md) | Proposto |
| [Kerberos no Chromium sem canonicalização por CNAME](estacao/kerberos-spn-sem-cname.md) | Aceito |
| [Windows 10: prazo de saída por máquina, sem ESU pago](estacao/prazo-de-saida-do-windows-10.md) | Aceito (delegado) |
| [Windows 7 e XP: sem o BETA Agente, só inventário passivo e isolamento de rede](estacao/windows-7-e-xp-sem-agente.md) | Aceito (delegado) |
| [USB: armazenamento somente leitura por padrão, escrita por pedido à TI](estacao/usb-armazenamento-somente-leitura.md) | Aceito (delegado) |
| [Travas da #7: namespaces de usuário, noexec em /run/user e lista ampla de DoH](estacao/travas-userns-noexec-run-user-e-doh.md) | Aceito (delegado) |

## identidade

| ADR | Status |
|---|---|
| [Identidade multiprovedor com Keycloak como broker](identidade/identidade-multiprovedor-keycloak.md) | Aceito |
| [Governança de identidade mínima: folha comparada com o diretório, sem midPoint](identidade/governanca-de-identidade-minima-com-rh.md) | Aceito (delegado) |
| [Servidor de domínio: UCS como primeira opção](identidade/servidor-de-dominio-ucs.md) | Aceito (escolha delegada pelo dono; sujeita à prova de conceito) |
| [Zonas internas do tenant em subdomínio real do órgão, sem `.local` nem `.test`](identidade/zonas-internas-em-subdominio-real.md) | Aceito (delegado) |

## gestao

| ADR | Status |
|---|---|
| [BETA Agente próprio em Rust para Windows, Linux e macOS](gestao/agente-beta-em-rust.md) | Aceito |
| [Assinatura de pacotes com minisign e segredos com SOPS e age](gestao/assinatura-minisign-e-segredos-age.md) | Aceito |
| [BETA Control: UEM multiplataforma sobre componentes livres](gestao/beta-control-uem-multiplataforma.md) | Aceito |
| [Extensão de navegador para descoberta de SaaS e shadow TI](gestao/extensao-navegador-descoberta-saas.md) | Aceito |
| [Extensão de navegador: escopo de coleta](gestao/extensao-navegador-escopo-de-coleta.md) | Aceito (delegado) |
| [Git: GitHub por padrão ou Git próprio da prefeitura](gestao/git-github-ou-git-da-prefeitura.md) | Aceito |
| [OpenTofu em vez de Terraform](gestao/opentofu-em-vez-de-terraform.md) | Aceito (delegado) |
| [Telemetria de todo o parque](gestao/telemetria-de-todo-o-parque.md) | Aceito |
| [Telemetria: regras de dados (titularidade, retenção e acesso)](gestao/telemetria-regras-de-dados.md) | Proposto |
| [Toda a configuração como código](gestao/tudo-como-codigo.md) | Aceito |
| [Painel do BETA Control: Fleet Free compilado pela Beta, com SSO SAML 2.0](gestao/fleet-free-compilado-pela-beta.md) | Aceito (delegado) |
| [Commits do painel: bot com chave própria e trailer Solicitado-por](gestao/commits-do-painel-assinados-por-bot.md) | Aceito (delegado) |
| [osquery continua como coletor de inventário até a medição T3 de RAM](gestao/osquery-ate-a-medicao-t3.md) | Aceito (delegado) |
| [O limite de 2 agentes residentes continua: BETA Agente e osquery, sem Wazuh na Comum até a T3](gestao/limite-de-dois-agentes-residentes.md) | Aceito (delegado) |
| [Telemetria para a Fundação: só contagens agregadas por tenant](gestao/telemetria-agregada-para-a-fundacao.md) | Aceito (delegado) |

## aplicativos

| ADR | Status |
|---|---|
| [Compatibilidade com Windows: Wine ao máximo, ReactOS em alfa e convivência com Windows](aplicativos/compatibilidade-windows-wine.md) | Aceito |
| [Escritório somente com ArtCraft](aplicativos/escritorio-somente-artcraft.md) | Aceito |
| [Confiança na ICP-Brasil por finalidade e drivers de token só por guia](aplicativos/confianca-icp-brasil-por-finalidade.md) | Aceito |

## servidores

| ADR | Status |
|---|---|
| [Cloudflare somente para Workers e Access](servidores/cloudflare-somente-workers-e-access.md) | Aceito |
| [Edições servidor com Keycloak e Dokploy no núcleo Apache](servidores/edicoes-servidor-keycloak-dokploy.md) | Aceito |
| [BETA Workspace na versão 1.0, com a edição servidor e os módulos OpenTofu](servidores/workspace-na-versao-1.md) | Aceito |
| [Bitwarden nas estações com servidor Vaultwarden](servidores/gerenciador-de-senhas-vaultwarden.md) | Aceito |
| [Blocky como servidor DNS com filtragem padrão](servidores/dns-filtro-blocky.md) | Aceito |
| [Hipervisor: a Beta é neutra, e o Proxmox é opção documentada](servidores/hipervisor-neutro.md) | Aceito (delegado) |
| [Dokploy compilado pela Beta só com o núcleo Apache, com login pelo oauth2-proxy](servidores/dokploy-nucleo-compilado-pela-beta.md) | Aceito (delegado) |
| [BETA Workspace: sem editor no navegador, exceção de NAT na força bruta e Jitsi por OIDC](servidores/workspace-sem-editor-nat-e-jitsi-por-oidc.md) | Aceito (delegado) |
| [Reavaliar o Dokploy com uma prova de conceito do Coolify](servidores/reavaliar-dokploy-com-coolify.md) | Proposto |

## seguranca

| ADR | Status |
|---|---|
| [Aceitar o Wazuh 5.x com o motor em AGPL-3.0](seguranca/wazuh-5-agpl.md) | Aceito |
| [Scanner de CVE: Grype, e Checkov para configuração, sem Trivy](seguranca/grype-e-checkov-sem-trivy.md) | Aceito (delegado) |
| [Imagens OCI assinadas com cosign e chave própria, sem keyless](seguranca/cosign-com-chave-propria-para-imagens-oci.md) | Aceito (delegado) |
| [NAC e 802.1X ficam numa onda posterior à 1.0](seguranca/nac-802-1x-apos-a-versao-1.md) | Aceito (delegado) |
| [Antivírus nos pontos de passagem, não residente na estação Lite](seguranca/antivirus-nos-pontos-de-passagem.md) | Aceito (delegado) |

## laboratorio

| ADR | Status |
|---|---|
| [Pendrive universal de teste, com todas as distros candidatas](laboratorio/pendrives-de-teste-bootaveis.md) | Aceito (um pendrive universal; edições Lite e Comum; boot direto sem live, D8: Aceito (delegado)) |
| [Pendrive de teste: formato interno do manifesto `beta.pendrive/v2`](laboratorio/pendrive-manifesto-v2.md) | Proposto |
| [Avaliações de qualidade no GitHub Actions, com bloqueio gradual](laboratorio/avaliacoes-de-qualidade-no-github-actions.md) | Aceito |
| [Avaliações por IA em sessões do agente e meta do Scorecard](laboratorio/avaliacoes-por-ia-e-meta-do-scorecard.md) | Aceito (delegado) |
