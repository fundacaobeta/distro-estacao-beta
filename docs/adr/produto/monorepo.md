# Monorepo para a Estação Beta e o BETA Alicerce

- **Domínio:** produto
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #43, #20 (fundacaobeta/distro-estacao-beta)

## Contexto
O produto tem muitos componentes: imagens da distro, políticas, fontes, instalador, configuração do tenant, identidade, gestão de dispositivos, servidores, infraestrutura como código, laboratório e pesquisa. Eles dependem de contratos compartilhados (perfil, identidade, tenant). A equipe é uma IA, uma ou duas pessoas e a comunidade (`produto/equipe-ia-e-comunidade`). O dono pediu para reorganizar em monorepo.

## Decisão
Todo o código e a documentação do núcleo ficam **num único repositório**, organizado por produto e domínio: `estacao/` (distro client), `alicerce/` (ecossistema servidor), `config/` (contrato e núcleo do tenant), `ferramentas/`, `lab/`, `pesquisa/`, `modelos/`, `ci/` e `docs/`. Uma mudança de contrato e todos os seus consumidores entram no mesmo pull request. O CI roda por caminho alterado, com scripts portáveis em `ci/` (`gestao/git-github-ou-git-da-prefeitura`). Uma release do ecossistema é uma tag única que versiona tudo junto. **Os repositórios de tenant das prefeituras continuam separados** e herdam o núcleo por tag assinada (`gestao/tudo-como-codigo`). O monorepo guarda só um tenant de exemplo.

## Status
Aceito.

## Consequências
- Um `Makefile` na raiz expõe `make test`, `make validar` e `make docs`, que chamam os testes de cada área.
- O nome do repositório no GitHub (`distro-estacao-beta`) fica mais estreito que o conteúdo. Renomear é decisão do dono `[humano]`, e o GitHub redireciona o nome antigo.
- Arquivos grandes (corpus, imagens, resultados brutos) não entram no repositório. Entram manifestos com URL e sha256.
- O CI por caminho evita rodar os testes do repositório inteiro a cada mudança.
