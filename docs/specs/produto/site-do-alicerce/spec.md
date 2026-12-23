# Spec produto/site-do-alicerce — Site do BETA Alicerce

## Contexto
O BETA Alicerce é o ecossistema de servidor e gestão ao redor da Estação ([produto/nome-do-ecossistema](../../../adr/produto/nome-do-ecossistema.md)). O conteúdo está espalhado em specs, ADRs, READMEs e estudos. Gestores de TI, secretários de administração, integradores e a comunidade precisam de um lugar único para ler o que existe, o que foi provado e o que falta. O site segue o modelo do docs-license (Next, Fumadocs, OpenNext e Cloudflare) e a decisão [produto/dois-sites-estacao-e-alicerce](../../../adr/produto/dois-sites-estacao-e-alicerce.md). Esta spec cobre só o site do Alicerce; o da Estação tem spec própria. O primeiro desenho do site despejava specs e ADRs na navegação; ele foi refeito como site de produto. O dono pediu os dois: aparência de produto e documentação de verdade ao lado, em `/docs`, com link "Documentação" visível no cabeçalho.

## Objetivo
Publicar, a partir do próprio repositório, um **site de produto** em português, acessível, sem rastreamento e sem fonte externa. Quem chega (gestor, TI de prefeitura, escola, integrador, comunidade) entende o que é o BETA Alicerce, para quem serve, como funciona, como testar hoje, em que estágio está e como participar. A documentação fica em `/docs`, com link "Documentação" em todas as páginas, organizada por tarefa e público.

## Requisitos
- **R1. Estrutura de produto.** O menu principal tem: O produto, Como funciona, Peças e portes, Segurança e privacidade, Testar, Estado e roteiro, Perguntas e Participar, e, por último, **Documentação** (`/docs`). Ele não contém "ADR" nem "spec". O menu vem de `lib/menu.json` e aparece no cabeçalho de todas as páginas, inclusive as de `/docs`.
- **R2. Conteúdo de produto à mão.** As páginas de produto ficam em `apps/alicerce/conteudo-manual/produto/` (MDX), escritas a partir de fatos de specs, ADRs e estudos. Cada seção cita o lastro e o estágio (componente `Lastro`, que lê o nível do ROADMAP). Dados vivos (versão, data, contagens, níveis, portes, novidades) entram por marcadores `{/* SYNC:... */}`.
- **R3. Home.** Hero com imagem, título, subtítulo e dois botões (Testar, Documentação); faixa de confiança honesta (versão, nível de prova, código aberto, custo zero de licença); seções alternadas de imagem e texto; cartões de peças com imagem; como funciona em 3 passos; antes e depois sem números; estágio; FAQ curto; chamada final. Faixa de estágio honesta em todas as páginas de produto.
- **R4. Documentação em `/docs`.** `scripts/sync-content.mjs` lê docs/specs e docs/adr de identidade, gestão, servidores e segurança, o ROADMAP, READMEs, ESTUDOs e esquemas de contrato, junta ao conteúdo manual de `conteudo-manual/docs/` e gera `content/docs/**`, `lib/alicerce-data.json` e `lib/imagens.json`, ignorados pelo git. Seis seções (abas da barra lateral): Começar, Guias, Conceitos, Referência, Decisões e especificações (ADRs e specs por assunto, com status) e Estudos e medições. Há busca e rótulo de nível de prova (specs) ou de status (ADRs). `/tecnico` e seus subcaminhos redirecionam (308) para `/docs`, com os caminhos antigos mapeados em `next.config.mjs`.
- **R5. Nível de prova.** Toda spec exibe o nível do ROADMAP com a data. Nenhuma página sugere prova em máquina real que o ROADMAP não registre. ADR *Proposto* aparece como proposta.
- **R6. Versão.** O rodapé e a página Estado mostram a versão, lida de `lib/versao.json`, que o sync gera de `VERSION` na raiz do repositório (ou de uma constante, se o arquivo não existir). A seção "Novidades" lê `docs/RELEASE-<versão>.md` e some se o arquivo não existir.
- **R7. Ilustrações e identidade.** Ilustrações SVG feitas à mão e imagens WebP em `public/img/` (nomes fixos: hero-alicerce, identidade, gestao, servidores, workspace, deteccao, configuracao-como-codigo e og-alicerce.png), geradas fora deste app e integradas por merge. O componente `Imagem` usa o arquivo se existir e, senão, um bloco SVG da marca, sem imagem quebrada. A meta Open Graph só inclui og-alicerce.png se o arquivo existir no build. Ícones lucide, tema claro e escuro, índigo como destaque, só fontes do sistema, sem imagem de terceiros.
- **R8. Testar sem rodeio.** A página Testar descreve o que dá para experimentar hoje (laboratórios do repositório) e diz o que ainda não existe (imagem, instalador, VM, painel de demonstração, máquina real). Nenhum link de download.
- **R9. Privacidade.** O site não coleta dados, não usa cookies nem serviços de terceiros em tempo de execução. A página de privacidade diz isso.
- **R10. Acessibilidade.** `lang="pt-BR"`, contraste AA nos dois temas, foco visível, navegação por teclado, link de pular, `prefers-reduced-motion`.
- **R11. Independência e publicação.** O app tem `package.json`, `yarn.lock` e `.yarnrc.yml` próprios, sem workspace na raiz. O `wrangler.jsonc` usa placeholders. O repositório não guarda domínio, conta nem segredo.
- **R12. Testes.** `yarn test` e `apps/alicerce/testar.sh` rodam sem rede e cobrem o sync, links internos e âncoras, caminhos absolutos, rastreadores, frases proibidas, o menu principal com Documentação, o redirecionamento de `/tecnico`, o fallback de imagem, `<img>` sem alt, os ids citados em `Lastro` e a versão.
- **R13. Texto.** Português claro, siglas explicadas na primeira vez, sem promessa de prazo, preço, economia ou conformidade jurídica, sem afirmar parceria ou apoio de órgão, sem status de trabalho em texto de leitor. Betim é o ambiente de homologação, não cliente. A licença do código do app segue pendente.

## Critérios de aceite
- **CA1 (R4).** `yarn sync` gera spec, plano e tarefas por spec dos quatro domínios e uma página por ADR; rodar duas vezes dá o mesmo resultado.
- **CA2 (R5).** Nenhuma spec fica sem nível, e o teste falha se o conteúdo afirmar prova em máquina real sem negação.
- **CA3 (R5).** O teste falha se uma ADR proposta não tiver "(proposta)" no título.
- **CA4 (R1).** O teste falha se o menu principal contiver "ADR" ou "spec", ou se faltar página para um item do menu, ou se faltar Documentação apontando para `/docs`.
- **CA5 (R2).** O teste falha se um id de spec, ADR ou estudo citado em `Lastro` não existir nos dados.
- **CA6 (R6).** O teste confere que a versão do site é a do `VERSION` (ou 0.1.0) e que a ausência de `docs/RELEASE-<versão>.md` não quebra o sync.
- **CA7 (R8, R9).** O teste falha com link de download, URL de rastreador, CDN ou fonte externa.
- **CA8 (R11).** `yarn install`, `yarn typecheck`, `yarn lint`, `yarn build` e `yarn test` passam, e `curl` devolve 200 em `/`, `/produto`, `/testar`, `/estado` `/docs`, uma página de `/docs`, e redirecionamento de `/tecnico` com `yarn start`.
- **CA9 (R12).** O teste de links falha com link interno ou âncora quebrados.
- **CA10 (R13).** Blocos ```mermaid de `/docs` e das páginas de produto são desenhados no navegador, sem rede nem CDN, nos temas claro e escuro. Sem JavaScript ou com erro, a página mostra o código-fonte do diagrama. Os testes provam o plugin, o sync e o HTML gerado.

## Fora de escopo
- O site da Estação Beta (`apps/estacao`).
- Deploy, domínio, conta Cloudflare e redirecionamentos.
- Download de imagens e pendrives.
- Geração das imagens WebP (outra worktree).
- Reescrever specs e ADRs: elas entram na documentação técnica como estão.
- Formulários, contas de usuário e qualquer API além da busca local.
- Tradução para outros idiomas.

## Dependências
- `produto/dois-sites-estacao-e-alicerce`: decisão dos dois sites.
- `docs/specs/ROADMAP.md`: fonte do estado e da data.
- Todas as specs e ADRs de identidade, gestão, servidores e segurança, que são a fonte do conteúdo.
