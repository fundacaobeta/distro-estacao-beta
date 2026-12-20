# Spec produto/site-do-alicerce — Site do BETA Alicerce

## Contexto
O BETA Alicerce é o ecossistema de servidor e gestão ao redor da Estação ([produto/nome-do-ecossistema](../../../adr/produto/nome-do-ecossistema.md)). O conteúdo está espalhado em specs, ADRs, READMEs e estudos. Gestores de TI, secretários de administração, integradores e a comunidade precisam de um lugar único para ler o que existe, o que foi provado e o que falta. O site segue o modelo do docs-license (Next, Fumadocs, OpenNext e Cloudflare) e a decisão [produto/dois-sites-estacao-e-alicerce](../../../adr/produto/dois-sites-estacao-e-alicerce.md). Esta spec cobre só o site do Alicerce; o da Estação tem spec própria.

## Objetivo
Publicar, a partir do próprio repositório, um site estático-first em português, acessível, sem rastreamento e sem fonte externa, que apresenta as quatro frentes (identidade, gestão, servidores, segurança), o estado do projeto com o nível de prova de cada spec, as decisões com status e o caminho para contribuir.

## Requisitos
- **R1. Conteúdo gerado.** `apps/alicerce/scripts/sync-content.mjs` lê docs/specs e docs/adr dos domínios identidade, gestão, servidores e segurança, o ROADMAP, READMEs e ESTUDOs selecionados, e gera `content/docs/**` e `lib/alicerce-data.json`. A pasta gerada é ignorada pelo git e recriada a cada execução.
- **R2. Páginas à mão.** Só início, glossário, arquitetura, baixar, introdução de cada frente, estado e contribuir ficam em `apps/alicerce/conteudo-manual/`. Elas citam o ROADMAP para tudo o que é estado.
- **R3. Nível de prova.** Toda spec exibe o nível do ROADMAP (só documento, provado em contêiner, provado em máquina real, bloqueado), com a data do ROADMAP. Nenhuma página sugere prova em máquina real que o ROADMAP não registre.
- **R4. ADRs.** Cada ADR aparece com o status literal. ADR *Proposto* aparece como proposta no título e na faixa da página.
- **R5. Arquitetura.** Há uma página com diagrama em SVG escrito à mão, com título, descrição e alternativa em texto.
- **R6. Baixar.** A página não publica link de imagem nem de pendrive. Explica que não há publicação assinada (chave minisign pendente) e como a verificação funcionará.
- **R7. Privacidade.** O site não coleta dados, não usa cookies nem serviços de terceiros em tempo de execução. A página de privacidade diz isso.
- **R8. Acessibilidade.** `lang="pt-BR"`, contraste AA nos dois temas, foco visível, navegação por teclado, link de pular, sem animação obrigatória.
- **R9. Identidade visual.** Mesma base da Estação, com índigo como cor de destaque. Fontes do sistema, ícone SVG próprio.
- **R10. Independência.** O app tem `package.json`, `yarn.lock` e `.yarnrc.yml` próprios (`nodeLinker: node-modules`), sem workspace na raiz.
- **R11. Publicação.** O `wrangler.jsonc` usa placeholders (`exemplo.invalid`, `CLOUDFLARE_ACCOUNT_ID`). O repositório não guarda domínio, conta nem segredo.
- **R12. Testes.** `yarn test` e `apps/alicerce/testar.sh` rodam sem rede e cobrem o sync, os links internos, caminhos absolutos, rastreadores e frases proibidas.
- **R13. Texto.** Português claro, siglas explicadas na primeira vez, sem promessa de prazo, preço, economia ou conformidade jurídica, sem afirmar parceria ou apoio de órgão. Betim é o ambiente de homologação, não cliente.

## Critérios de aceite
- **CA1 (R1).** `yarn sync` gera uma página de spec, plano e tarefas por spec dos quatro domínios e uma página por ADR desses domínios; rodar duas vezes dá o mesmo resultado.
- **CA2 (R3).** Nenhuma spec fica sem nível, e o teste falha se o conteúdo afirmar prova em máquina real sem negação.
- **CA3 (R4).** O teste falha se uma ADR proposta não tiver "(proposta)" no título.
- **CA4 (R5, R6).** As páginas de arquitetura e baixar existem; a de baixar não tem link de imagem.
- **CA5 (R7, R9).** O teste varre o código e o conteúdo e falha com URL de rastreador, CDN ou fonte externa.
- **CA6 (R10, R11).** `yarn install`, `yarn typecheck`, `yarn lint`, `yarn build` e `yarn test` passam, e `curl` na home e numa página de docs devolve 200 com `yarn start`.
- **CA7 (R12).** O teste de links internos falha com um link quebrado.

## Fora de escopo
- O site da Estação Beta (`apps/estacao`).
- Deploy, domínio, conta Cloudflare e redirecionamentos.
- Download de imagens e pendrives.
- Formulários, contas de usuário e qualquer API além da busca local.
- Tradução para outros idiomas.

## Dependências
- `produto/dois-sites-estacao-e-alicerce`: decisão dos dois sites.
- `docs/specs/ROADMAP.md`: fonte do estado e da data.
- Todas as specs e ADRs de identidade, gestão, servidores e segurança, que são a fonte do conteúdo.
