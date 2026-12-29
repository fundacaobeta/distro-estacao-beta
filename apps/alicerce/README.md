# Site do BETA Alicerce

Site de produto do BETA Alicerce (identidade, gestão, servidores e segurança ao redor da Estação Beta), com documentação em `/docs`. Next 16, Fumadocs e OpenNext para Cloudflare. Spec: [produto/site-do-alicerce](../../docs/specs/produto/site-do-alicerce/spec.md). Decisão: [produto/dois-sites-estacao-e-alicerce](../../docs/adr/produto/dois-sites-estacao-e-alicerce.md).

O site não coleta dados, não usa cookies e não carrega nada de terceiros.

## Rodar

Requer Node 22 ou mais novo e Yarn 4 (`packageManager` em `package.json`).

```sh
cd apps/alicerce
yarn install        # o postinstall já roda o sync
yarn dev            # sync + next dev (porta 3000; use -p 3111 para a do Alicerce em testes locais)
yarn build          # sync + next build
yarn start          # serve o build
yarn typecheck      # sync + tsc --noEmit
yarn lint
yarn test           # node --test, sem rede
sh testar.sh        # o que o `make test-apps` roda (sem rede; pula tipos e lint se faltar node_modules)
```

## Estrutura do site

O site é um site de produto. O menu principal tem: O produto, Como funciona, Peças e portes, Segurança e privacidade, Testar, Estado e roteiro, Perguntas e Participar (`lib/menu.json`). A **Documentação** (`/docs`) é o último item do menu e fica visível em todas as páginas. Ela tem seis seções: Começar, Guias, Conceitos, Referência, Decisões e especificações (ADRs e specs, com status) e Estudos e medições, com busca e rótulo de nível de prova. `/tecnico` redireciona para `/docs`.

## De onde vem o conteúdo

- **Produto (à mão).** `conteudo-manual/produto/*.mdx`, escrito a partir dos fatos de specs, ADRs e estudos. Cada seção cita o lastro com o componente `Lastro`, que lê o nível de prova do ROADMAP. Dados vivos entram por marcadores `{/* SYNC:... */}` (versão, data do ROADMAP, contagens, níveis, portes, novidades). A home é `app/page.tsx`.
- **Técnico (gerado).** `scripts/sync-content.mjs` recria `content/docs/` (specs, planos, tarefas, ADRs, estudos) e `lib/alicerce-data.json` a cada execução. Fontes, sempre relativas à raiz do repositório: `docs/specs/{identidade,gestao,servidores,seguranca}/**`, `docs/adr/` dos mesmos domínios e algumas de `produto`, `docs/specs/ROADMAP.md`, e READMEs, ESTUDOs e RESULTADOS de `alicerce/**`, `config/`, `lab/deteccao`, `lab/dns` e `lab/antivirus`. Páginas técnicas escritas à mão ficam em `conteudo-manual/docs/`.
- **Versão.** O sync lê `../../VERSION`; se não existir, usa a constante `VERSAO_PADRAO` (0.1.0) e grava `lib/versao.json`. As novidades vêm de `docs/RELEASE-<versão>.md`, se existir (só o primeiro bloco); sem o arquivo, a seção some.

Tudo em `content/` e `lib/alicerce-data.json`, `lib/versao.json` fica fora do git.

## Publicar no Cloudflare (só documentação)

Nada disto foi executado, e o repositório não guarda conta nem domínio.

1. [humano] Defina o domínio e crie ou escolha a conta. Exporte `CLOUDFLARE_ACCOUNT_ID` e autentique-se com credencial própria.
2. Defina `NEXT_PUBLIC_AMBIENTE=producao` e `NEXT_PUBLIC_SITE_URL` (veja `.env.example`). Sem isso o site fica com `noindex`.
3. Em `wrangler.jsonc`, troque `exemplo.invalid` pelo domínio real e descomente `routes`.
4. `yarn preview` testa localmente; `yarn deploy` publica. A publicação externa depende da aprovação do dono do produto.

## Origem

O layout, os componentes de UI e a estrutura de sync foram adaptados do site do docs-license (`apps/site` daquele repositório). Não foram copiados o que é daquele produto (pedidos, banco D1, e-mail, pitch, gerador, os pacotes internos daquele repositório), a licença nem os textos jurídicos. **Licença: código MIT (`LICENSE`) e textos e ilustrações CC BY 4.0 (`LICENSE-CONTEUDO`), decisão do dono em 28/12/2026.**


## Diagramas (Mermaid)
Um bloco ```mermaid em qualquer página de `/docs` (gerada ou de `conteudo-manual`) ou de produto vira o componente `Mermaid` (`components/Mermaid.tsx`), pelo plugin `lib/remark-mermaid.mjs` ligado em `source.config.ts`. A biblioteca `mermaid` (versão fixa) é carregada só no navegador e só nas páginas com diagrama, do próprio site, sem CDN. O tema acompanha o do site. Sem JavaScript, ou se o desenho falhar, a página mostra o código do diagrama. Use `accTitle: ...` ou `title: ...` para dar nome acessível. Testes: `test/mermaid.test.mjs` (os que precisam de `node_modules` ou do build são pulados sem eles).

## Imagens
As ilustrações WebP ficam em `public/img/` (hero-alicerce, identidade, gestao, servidores, workspace, deteccao, configuracao-como-codigo e og-alicerce.png) e chegam por merge. Enquanto não existem, o componente `Imagem` mostra um bloco da marca. O sync (`yarn sync`, também rodado por `yarn build`) atualiza `lib/imagens.json`.
