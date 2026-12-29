# Tarefas — produto/site-da-estacao

Marca `[humano]`: tarefa que um agente de IA não executa sozinho.

## Fase 1: app e conteúdo gerado
- [x] T1 Criar `apps/estacao/` a partir do modelo (Next 16, Fumadocs, OpenNext), sem os pedidos, o banco, o pitch, o gerador nem os pacotes do modelo. Resultado: `yarn install` e `yarn build` passam.
- [x] T2 Escrever `scripts/sync-content.mjs` (specs, ADRs, ROADMAP, READMEs, ESTUDOs e guias; links reescritos; nomes removidos). Resultado: R1, R7, R8, CA1, CA5.
- [x] T3 Escrever as páginas à mão e o cadastro das edições (`conteudo-manual/`). Resultado: R2, R4, R9, R10.
- [x] T4 Páginas do app: início, docs, privacidade, sitemap, robots, busca e ícone próprio. Resultado: R13, R14, R15.
- [x] T5 Identidade visual: azul, fontes do sistema, foco visível e link de pular. Resultado: R14, R15.

## Fase 2: testes
- [x] T6 `yarn test` com testes de sync, links, conteúdo e dados. Resultado: R17, CA3, CA4, CA6, CA7, CA9.
- [x] T7 `apps/estacao/testar.sh` sem rede, com o marcador `RESUMO ok= falhou= pulado=`. Resultado: R18, CA10.
- [x] T8 `yarn build`, `yarn typecheck` e `yarn lint` passam, e a home, as páginas de produto, `/tecnico` e `/privacidade` respondem 200 em `yarn start`. Resultado: CA8.

## Fase 2b: redesenho como site de produto
- [x] T16 Mover a documentação técnica para `/tecnico` e tirar specs e ADRs do menu. Resultado: R3, teste do menu.
- [x] T17 Escrever as oito páginas de produto, a home, as ilustrações SVG e os componentes de selo, passos, linha do tempo e perguntas. Resultado: R2, R3, R15.
- [x] T18 Versão e novidades (`lib/versao.json`, `VERSION`, `docs/RELEASE-<versão>.md`). Resultado: R19.
- [x] T19 Testes novos (`test/produto.test.mjs`) e links de produto no teste de links. Resultado: R17.
- [x] T21 Mover a documentação de `/tecnico` para `/docs` (seis seções), com redirecionamentos, menu, sitemap e testes. Resultado: R3, CA11.
- [x] T22 Landing de produto, componente `Imagem` com fallback e as imagens reais nas páginas. Resultado: R20.
- [x] T23 Barra de produto na documentação; capturas em 1440 e 390 px sem rolagem horizontal. Resultado: R3.
- [x] T24 Renderizar blocos mermaid (componente `Mermaid`, plugin remark, testes) e acrescentar o fluxo do instalador em `/como-funciona`. Resultado: R21, CA12; capturas em claro, escuro e 390 px conferidas, sem erro de console nem requisição externa.
- [ ] T25 Tirar o `{ todo: 'aguardando imagens transparentes' }` de `apps/estacao/test/imagens-transparentes.test.mjs` depois do merge das ilustrações WebP com fundo transparente (Codex). O estilo (halo, `drop-shadow`, sem moldura) já está no componente `Imagem`. Resultado: o teste passa sem `todo`.
- [ ] T20 `[humano]` Revisar o texto das páginas de produto (afirmações, estágio e tom) antes de publicar. Resultado: texto aprovado, ou ajustes pedidos.

## Fase 3: publicação (depende de pessoa)
- [ ] T9 `[humano]` Revisar a página de privacidade (encarregado ou jurídico). Resultado: texto aprovado, ou ajustes pedidos.
- [ ] T10 `[humano]` Decidir o domínio e a conta da Cloudflare. Resultado: endereço definido e `CLOUDFLARE_ACCOUNT_ID` configurado fora do repositório.
- [x] T11 `[humano]` Decidir a licença do código do app (feito em 28/12/2026: MIT, ver `produto/licenca-mit-para-o-codigo`). Resultado: arquivo de licença no app, na regra do repositório.
- [ ] T12 `[humano]` Aprovar a publicação externa e fazer o deploy (`yarn deploy`, com `NEXT_PUBLIC_AMBIENTE=producao` e `NEXT_PUBLIC_SITE_URL`). Resultado: site no ar. O agente não faz deploy.
- [ ] T13 `[humano]` Conferir no site publicado o contraste, a navegação por teclado e a leitura com leitor de tela. Resultado: lista de ajustes.

## Fase 4: manutenção
- [ ] T14 Incluir a área `apps` no `Makefile` e no CI (`make test-apps`). Resultado: o CI roda `apps/estacao/testar.sh` quando o app muda. É do coordenador.
- [ ] T15 Conferir as licenças das dependências na fonte e registrar em `plan.md`. Resultado: seção 2 sem "não verificado".
