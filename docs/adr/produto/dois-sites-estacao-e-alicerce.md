# Dois sites públicos em `apps/`: um da Estação e um do BETA Alicerce

- **Domínio:** produto
- **Data:** 2026-12-18
- **Status:** Aceito
- **Fontes:** pedido do dono de 18/12/2026; `produto/nome-do-ecossistema`, `produto/monorepo`, `produto/desenvolver-o-minimo`; modelo de site do repositório `docs-license` (Next, Fumadocs, OpenNext/Cloudflare)

## Contexto
O repositório é público e o produto tem dois públicos. A Estação interessa a gestor municipal, escola e TI de prefeitura. O Alicerce interessa a quem opera servidores, identidade e gestão. Hoje o conteúdo está só em specs, ADRs e READMEs. O dono pediu dois sites, um para cada produto, com o modelo de site do `docs-license`.

## Decisão
1. Existem dois sites, `apps/estacao` e `apps/alicerce`, cada um um app independente (próprio `package.json` e `yarn.lock`), sem workspace na raiz do repositório.
2. O conteúdo vem do próprio repositório, gerado por script (`scripts/sync-content.mjs`) a partir de specs, ADRs, ROADMAP, READMEs e ESTUDOs. Só poucas páginas são escritas à mão, em `conteudo-manual/`.
3. Os sites dizem o nível de prova de cada parte, tirado do ROADMAP. Nenhum resultado do repositório vem de máquina real, e o site não pode sugerir o contrário.
4. Sem rastreamento, sem cookies, sem JavaScript nem fonte de terceiros.
5. O repositório não faz deploy. Domínio, conta e publicação são tarefas `[humano]`.
6. Cada site tem uma spec em `docs/specs/produto/` e um `testar.sh` sem rede. A área `apps` entra no `make test`.

## Status
Aceito. Decisão do dono em 18/12/2026.

## Consequências
- O código dos dois apps é parecido e fica duplicado. Um pacote compartilhado só entra se a duplicação custar mais do que mantê-lo (`produto/desenvolver-o-minimo`).
- Node e yarn entram como ferramentas de desenvolvimento do repositório. O CI instala as dependências só da área `apps`.
- A licença do código dos apps depende da decisão de licença do código do repositório, ainda aberta.
- Publicar o site é publicação externa e exige aprovação específica do dono.
