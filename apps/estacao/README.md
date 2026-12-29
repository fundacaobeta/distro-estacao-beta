# Site da Estação Beta (`apps/estacao`)

Site de produto da Estação Beta para gestor municipal, TI de prefeitura, escola, integrador e comunidade. Páginas de produto escritas à mão (início, produto, como funciona, edições, segurança e privacidade, testar, estado e roteiro, perguntas, participar) e, à parte, a documentação técnica em `/tecnico`. Next 16 com Fumadocs, publicável no Cloudflare. Spec: [produto/site-da-estacao](../../docs/specs/produto/site-da-estacao/spec.md). Decisão: `produto/dois-sites-estacao-e-alicerce`.

É um app independente: tem o seu `package.json`, `yarn.lock` e `.yarnrc.yml`, e não há workspace na raiz do repositório.

## De onde vem o conteúdo
- **Produto (à mão):** `conteudo-manual/produto/*.mdx`. O texto é escrito a partir dos fatos de specs, ADRs e estudos, e diz o estágio de cada coisa. Dados vivos entram por marcadores `@@VERSAO@@`, `@@NOVIDADES@@`, `@@NENHUM_REAL@@`, `@@DATA_ROADMAP@@`, `@@STATUS:<adr>@@`, `@@NIVEL:<spec>@@` e por componentes que leem `lib/dados.json` (`<Selo spec="...">`, `<PainelNiveis />`, `<CartoesEdicoes />`). O menu principal vem de `lib/menu.json`.
- **Documentação em `/docs` (gerada):** `scripts/sync-content.mjs` (só Node, sem rede) lê `docs/specs/<dominio>/<feature>/spec.md` das seções do site, `docs/adr/{estacao,aplicativos,hardware,laboratorio,produto}/`, `docs/specs/ROADMAP.md` e os README, ESTUDO e guias de `estacao/`, `lab/pendrive/`, `lab/bancada-x86/`, `ferramentas/inventario/` e `pesquisa/compras/`, e grava `content/docs/**` (rota `/tecnico`).
- **Versão:** `lib/versao.json`, gerado de `VERSION` na raiz do repositório (ou `0.1.0` se não existir). "Novidades" vem de `docs/RELEASE-<versão>.md`, se existir.
- Gerados e ignorados pelo git: `content/docs/`, `content/produto/`, `lib/dados.json`, `lib/versao.json`. O nível de prova de cada spec vem do ROADMAP, com a data do commit dele.
- Os guias de quem testa saem sem nome de pessoa e sem o modelo da máquina de referência (`REGRAS_GUIA` e `NOMES_GERAIS`, no sync, que falha se uma regra deixar de casar). As ADRs de modelo comercial não entram.
- As quatro edições estão em `conteudo-manual/edicoes.json`, e o status de cada decisão sai sempre da ADR. As páginas de conceito ficam em `conteudo-manual/*.mdx`. `/docs` tem seis seções (Começar, Guias, Conceitos, Referência, Decisões e especificações, Estudos e medições); `/tecnico/**` redireciona para lá (`lib/redirecionamentos.json`, gerado). As ilustrações ficam em `public/img/` e o componente `Imagem` usa um bloco azul quando um arquivo falta.

Para mudar o texto de uma spec, ADR ou README, mude o arquivo de origem. Nunca edite `content/`.

## Como rodar
Requer Node 20 ou mais novo e yarn 4 (`corepack enable`).

```sh
cd apps/estacao
yarn install        # o postinstall já roda o sync
yarn dev            # sync + next dev (http://localhost:3000; use -p para outra porta)
yarn build          # sync + next build
yarn start          # serve o build
yarn typecheck      # sync + tsc
yarn lint
yarn test           # node --test: sync, links, conteúdo, dados
sh testar.sh        # tudo acima sem rede (usa node_modules se existir)
```

`sh testar.sh` roda o sync e os testes sem precisar do Next. Com `node_modules`, roda também o `tsc` e o `eslint`; `BETA_COM_BUILD=1` acrescenta o `next build`. Sem `node_modules`, avisa "pulado". A última linha tem o formato `RESUMO ok=N falhou=N pulado=N`, que o `ci/testar.sh` conta.

## Diagramas Mermaid
Blocos ```` ```mermaid ```` em specs, ADRs, README, estudos (copiados pelo sync) e em `conteudo-manual/**/*.mdx` viram `<Mermaid chart="..." />` pelo plugin `lib/remark-mermaid.mjs` (ligado em `source.config.ts`). O componente cliente `components/Mermaid.tsx` importa o pacote `mermaid` (MIT, versão fixa) só na página que tem diagrama, sem CDN nem rede. Segue o tema claro/escuro, usa `securityLevel: 'strict'` e a cor azul da marca, rola na horizontal em tela pequena e, sem JavaScript ou com erro, mostra o código em `<pre>`. Para nomear o diagrama para leitor de tela, use `accTitle:` (e `accDescr:`) no próprio bloco. Teste a fixture em `test/fixtures/mermaid.md`.

## O que os testes garantem
O menu principal com Documentação (`/docs`) e sem ADR nem spec, redirecionamento de `/tecnico`, fallback e `alt` das imagens, versão e novidades, selos só de specs do ROADMAP, links internos sem quebra (produto, técnico e código do app), nenhum caminho absoluto, nenhuma URL de rastreador ou de fonte externa, nenhum cookie, nenhum nome de pessoa, nenhuma frase que afirme prova em máquina real, ADR proposta rotulada, Workstation com *Aceito* (a edição existe) e *Proposto* (o desenho), dados coerentes com o ROADMAP e os diagramas Mermaid (plugin, sync e, depois do build, o componente nas páginas; sem `node_modules` ou sem build esses testes são pulados).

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
A estrutura (Next, Fumadocs, OpenNext, o `sync-content` e os testes `node --test`) segue o modelo do repositório `docs-license` (`apps/site`). Código, textos e identidade visual deste app são próprios; não foram copiados a licença nem os textos jurídicos do modelo. **Licença: código MIT (`LICENSE`) e textos e ilustrações CC BY 4.0 (`LICENSE-CONTEUDO`), decisão do dono em 28/12/2026.**
