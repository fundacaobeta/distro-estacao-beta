# Decisões arquiteturais (ADRs)

Formato Michael Nygard (Contexto, Decisão, Status, Consequências). Uma decisão por arquivo, organizada por domínio e **sem numeração sequencial**. A ordem cronológica vem do campo `Data`.

**Status:** *Aceito* é decisão do dono do produto. *Proposto* é recomendação que ainda depende de confirmação ou de medição.


## produto

| ADR | Status |
|---|---|
| [Upstream first com o ArtCraft](produto/contribuicao-upstream-artcraft.md) | Aceito |
| [Custo zero de licença, com custos obrigatórios de plataforma aceitos](produto/custo-zero-de-licenca.md) | Aceito |
| [Desenvolver o mínimo e integrar projetos existentes](produto/desenvolver-o-minimo.md) | Aceito |
| [Equipe mínima: uma IA, uma ou duas pessoas e a comunidade](produto/equipe-ia-e-comunidade.md) | Aceito |
| [Modelo comercial: software aberto e operação gerenciada a 20% da nuvem](produto/modelo-comercial-aberto-20-por-cento.md) | Aceito |
| [Monorepo para a Estação Beta e o BETA Alicerce](produto/monorepo.md) | Aceito |
| [Nome da distro e do ecossistema: Estação Beta e BETA Alicerce](produto/nome-do-ecossistema.md) | Aceito |
| [Componentes críticos só com licença OSI ou FSF](produto/politica-de-licencas-osi-fsf.md) | Proposto |
| [Produto nacional com Betim como ambiente de homologação](produto/produto-nacional-betim-homologacao.md) | Aceito |

## estacao

| ADR | Status |
|---|---|
| [Base da distro](estacao/base-da-distro.md) | Proposto |
| [Chromium como navegador padrão](estacao/chromium-navegador-padrao.md) | Aceito |
| [Duas edições client: Lite e Comum](estacao/duas-edicoes-lite-e-comum.md) | Substituído por estacao/edicoes-lite-comum-escolar |
| [Três edições client: Lite, Comum e Escolar](estacao/edicoes-lite-comum-escolar.md) | Aceito |
| [Fontes métricas livres e substitutas do Zorin](estacao/fontes-metricas-livres.md) | Aceito |
| [Imagem imutável gerada por CI é preferida](estacao/imutavel-preferido.md) | Proposto |
| [O instalador pergunta o uso da máquina e aplica um perfil](estacao/instalador-pergunta-o-uso.md) | Aceito |
| [Kit de instalação Windows (XP, 7, 10 e 11) para as máquinas em convivência](estacao/kit-windows-convivencia.md) | Aceito (existência e versões); Proposto (níveis por versão) |
| [Chromium personalizado para a Beta, sem fork](estacao/navegador-personalizado-sem-fork.md) | Aceito |
| [Nenhuma instalação pelo usuário sem aprovação da TI](estacao/nenhuma-instalacao-sem-ti.md) | Aceito |
| [Visual inspirado no Zorin, sem derivar do Zorin](estacao/visual-inspirado-no-zorin.md) | Proposto |
| [Kerberos no Chromium sem canonicalização por CNAME](estacao/kerberos-spn-sem-cname.md) | Aceito |

## identidade

| ADR | Status |
|---|---|
| [Identidade multiprovedor com Keycloak como broker](identidade/identidade-multiprovedor-keycloak.md) | Aceito |
| [Servidor de domínio: UCS como primeira opção](identidade/servidor-de-dominio-ucs.md) | Aceito (escolha delegada pelo dono; sujeita à prova de conceito) |

## gestao

| ADR | Status |
|---|---|
| [BETA Agente próprio em Rust para Windows, Linux e macOS](gestao/agente-beta-em-rust.md) | Aceito |
| [Assinatura de pacotes com minisign e segredos com SOPS e age](gestao/assinatura-minisign-e-segredos-age.md) | Aceito |
| [BETA Control: UEM multiplataforma sobre componentes livres](gestao/beta-control-uem-multiplataforma.md) | Aceito |
| [Extensão de navegador para descoberta de SaaS e shadow TI](gestao/extensao-navegador-descoberta-saas.md) | Aceito (existência); Proposto (escopo de coleta) |
| [Git: GitHub por padrão ou Git próprio da prefeitura](gestao/git-github-ou-git-da-prefeitura.md) | Aceito |
| [OpenTofu em vez de Terraform](gestao/opentofu-em-vez-de-terraform.md) | Proposto |
| [Telemetria de todo o parque](gestao/telemetria-de-todo-o-parque.md) | Aceito (escopo); Proposto (regras de dados) |
| [Toda a configuração como código](gestao/tudo-como-codigo.md) | Aceito |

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

## seguranca

| ADR | Status |
|---|---|
| [Aceitar o Wazuh 5.x com o motor em AGPL-3.0](seguranca/wazuh-5-agpl.md) | Aceito |

## laboratorio

| ADR | Status |
|---|---|
| [Pendrive universal de teste, com todas as distros candidatas](laboratorio/pendrives-de-teste-bootaveis.md) | Aceito (um pendrive universal; edições Lite e Comum); Proposto (formato interno) |
| [Avaliações de qualidade no GitHub Actions, com bloqueio gradual](laboratorio/avaliacoes-de-qualidade-no-github-actions.md) | Aceito |
