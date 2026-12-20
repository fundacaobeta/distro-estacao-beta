# Site do BETA Alicerce

Site de documentação do BETA Alicerce (identidade, gestão, servidores e segurança ao redor da Estação Beta). Next 16, Fumadocs e OpenNext para Cloudflare. Spec: [produto/site-do-alicerce](../../docs/specs/produto/site-do-alicerce/spec.md). Decisão: [produto/dois-sites-estacao-e-alicerce](../../docs/adr/produto/dois-sites-estacao-e-alicerce.md).

O site não coleta dados, não usa cookies e não carrega nada de terceiros.

## Rodar

Requer Node 22 ou mais novo e Yarn 4 (`packageManager` em `package.json`).

```sh
cd apps/alicerce
yarn install        # o postinstall já roda o sync
yarn dev            # sync + next dev
yarn build          # sync + next build
yarn start          # serve o build
yarn typecheck      # sync + tsc --noEmit
yarn lint
yarn test           # node --test, sem rede
sh testar.sh        # o que o `make test-apps` roda (sem rede; pula tipos e lint se faltar node_modules)
```

## De onde vem o conteúdo

Nada em `content/docs/` e `lib/alicerce-data.json` é escrito à mão: `scripts/sync-content.mjs` recria os dois a cada execução (ambos ficam fora do git). Fontes, sempre relativas à raiz do repositório:

- `docs/specs/{identidade,gestao,servidores,seguranca}/**` e `docs/adr/` dos mesmos domínios, mais algumas ADRs de `produto`;
- `docs/specs/ROADMAP.md` (nível de prova e data de cada spec);
- READMEs, ESTUDOs e RESULTADOS de `alicerce/**`, `config/`, `lab/deteccao`, `lab/dns` e `lab/antivirus` (lista curada em `ESTUDOS`, no script).

Páginas escritas à mão ficam em `conteudo-manual/` (início, glossário, arquitetura, baixar, abertura de cada frente, estado e contribuir). Os marcadores `{/* SYNC:... */}` recebem listas geradas.

## Publicar no Cloudflare (só documentação)

Nada disto foi executado, e o repositório não guarda conta nem domínio.

1. [humano] Defina o domínio e crie ou escolha a conta. Exporte `CLOUDFLARE_ACCOUNT_ID` e autentique-se com credencial própria.
2. Defina `NEXT_PUBLIC_AMBIENTE=producao` e `NEXT_PUBLIC_SITE_URL` (veja `.env.example`). Sem isso o site fica com `noindex`.
3. Em `wrangler.jsonc`, troque `exemplo.invalid` pelo domínio real e descomente `routes`.
4. `yarn preview` testa localmente; `yarn deploy` publica. A publicação externa depende da aprovação do dono do produto.

## Origem

O layout, os componentes de UI e a estrutura de sync foram adaptados do site do docs-license (`apps/site` daquele repositório). Não foram copiados o que é daquele produto (pedidos, banco D1, e-mail, pitch, gerador, pacotes `@acordo/*`), a licença nem os textos jurídicos. **A licença do código deste app ainda depende da decisão do dono do repositório.**
