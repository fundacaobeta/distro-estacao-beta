# Site da Estação Beta (`apps/estacao`)

Site público da Estação Beta para gestor municipal, TI de prefeitura, escola e comunidade. Next 16 com Fumadocs, publicável no Cloudflare. Spec: [produto/site-da-estacao](../../docs/specs/produto/site-da-estacao/spec.md). Decisão: `produto/dois-sites-estacao-e-alicerce`.

É um app independente: tem o seu `package.json`, `yarn.lock` e `.yarnrc.yml`, e não há workspace na raiz do repositório.

## De onde vem o conteúdo
Tudo vem do próprio repositório, por `scripts/sync-content.mjs` (só Node, sem rede):

- `docs/specs/<dominio>/<feature>/spec.md` das seções do site, `docs/adr/{estacao,aplicativos,hardware,laboratorio,produto}/`, `docs/specs/ROADMAP.md` e os README, ESTUDO e guias de `estacao/`, `lab/pendrive/`, `lab/bancada-x86/`, `ferramentas/inventario/` e `pesquisa/compras/`.
- O sync grava `content/docs/**` e `lib/dados.json` (ignorados pelo git, recriados a cada execução). O nível de prova de cada spec vem do ROADMAP, com a data do commit dele.
- Os guias de quem testa saem sem nome de pessoa e sem o modelo da máquina de referência. As regras ficam em `REGRAS_GUIA` e em `NOMES_GERAIS`, no sync, e o sync falha se uma regra deixar de casar.
- As ADRs de modelo comercial não entram.
- Páginas à mão (poucas) ficam em `conteudo-manual/`. Elas só recebem marcadores `@@...@@` que o sync preenche (lista em [plan.md](../../docs/specs/produto/site-da-estacao/plan.md)). As quatro edições estão em `conteudo-manual/edicoes.json`, e o status de cada decisão sai sempre da ADR.

Para mudar o texto de uma spec, ADR ou README, mude o arquivo de origem. Nunca edite `content/docs/`.

## Como rodar
Requer Node 20 ou mais novo e yarn 4 (`corepack enable`).

```sh
cd apps/estacao
yarn install        # o postinstall já roda o sync
yarn dev            # sync + next dev (http://localhost:3000)
yarn build          # sync + next build
yarn start          # serve o build
yarn typecheck      # sync + tsc
yarn lint
yarn test           # node --test: sync, links, conteúdo, dados
sh testar.sh        # tudo acima sem rede (usa node_modules se existir)
```

`sh testar.sh` roda o sync e os testes sem precisar do Next. Com `node_modules`, roda também o `tsc` e o `eslint`; `BETA_COM_BUILD=1` acrescenta o `next build`. Sem `node_modules`, avisa "pulado". A última linha tem o formato `RESUMO ok=N falhou=N pulado=N`, que o `ci/testar.sh` conta.

## O que os testes garantem
Links internos sem quebra (conteúdo e código do app), nenhum caminho absoluto, nenhuma URL de rastreador ou de fonte externa, nenhum cookie, nenhum nome de pessoa, nenhuma frase que afirme prova em máquina real, ADR proposta rotulada, Workstation com *Aceito* (a edição existe) e *Proposto* (o desenho), e dados coerentes com o ROADMAP.

## Variáveis de ambiente
Veja `.env.example`.

| Variável | Para quê | Padrão |
|---|---|---|
| `NEXT_PUBLIC_SITE_URL` | Endereço do site (sitemap, robots, canonical) | `https://estacao.exemplo.invalid` |
| `NEXT_PUBLIC_AMBIENTE` | `dev` pede aos buscadores que não indexem; `producao` libera | `dev` |

## Publicar no Cloudflare (só documentação)
Este repositório não faz deploy e nada aqui contata a Cloudflare. Publicar é decisão do dono (tarefas `[humano]` da spec). Quando for o caso:

1. Defina `CLOUDFLARE_ACCOUNT_ID` e o token da Cloudflare no ambiente de quem publica, fora do repositório. Não grave segredo em `wrangler.jsonc`.
2. Em `wrangler.jsonc`, troque o marcador `estacao.exemplo.invalid` pelo domínio decidido.
3. `NEXT_PUBLIC_AMBIENTE=producao NEXT_PUBLIC_SITE_URL=https://<dominio> yarn cf:build` gera `.open-next/`.
4. `yarn preview` testa localmente com o `wrangler dev`. `yarn deploy` publica.

## Privacidade e acessibilidade
Sem rastreamento, sem cookies, sem fontes nem scripts de terceiros. Fontes do sistema, contraste AA, foco visível, link de pular para o conteúdo, `lang="pt-BR"` e `prefers-reduced-motion` respeitado. O texto da página `/privacidade` descreve só o que o site faz e depende de revisão humana (tarefa `[humano]` da spec).

## Origem do modelo e licença
A estrutura (Next, Fumadocs, OpenNext, o `sync-content` e os testes `node --test`) segue o modelo do repositório `docs-license` (`apps/site`). Código, textos e identidade visual deste app são próprios; não foram copiados a licença nem os textos jurídicos do modelo. **A licença do código deste app ainda depende da decisão do dono do repositório.**
