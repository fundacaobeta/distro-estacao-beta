# Spec produto/site-da-estacao — Site público da Estação Beta

## 1. Contexto
O repositório é público e o conteúdo da Estação está só em specs, ADRs e READMEs. Gestor municipal, TI de prefeitura, escola e comunidade precisam de uma porta de entrada em português claro, que diga o que existe e o que ainda não foi provado. O dono decidiu ter dois sites, um da Estação e um do BETA Alicerce, com o modelo de site do repositório `docs-license` (`produto/dois-sites-estacao-e-alicerce`, Aceito). Esta spec cobre só o site da Estação, em `apps/estacao/`. O site do Alicerce tem spec própria.

## 2. Objetivo
Entregar um site de **produto** (Next, Fumadocs, publicável no Cloudflare) que explique a Estação a gestor, TI de prefeitura, escola, integrador e comunidade: o que é, para quem, como funciona, como testar, em que estágio está e como participar. Specs, ADRs e estudos ficam numa seção separada, a documentação técnica (`/tecnico`), gerada do repositório. O site mostra o nível de prova de cada parte tirado do ROADMAP, a versão do produto, não coleta dados e não publica nenhuma imagem.

## 3. Requisitos

### Conteúdo
- **R1. Fonte única da documentação.** A documentação em `/docs` vem do repositório, gerada por `apps/estacao/scripts/sync-content.mjs`: `docs/specs/<dominio>/<feature>/spec.md` das seções do site, `docs/adr/{estacao,aplicativos,hardware,laboratorio,produto}/`, o ROADMAP e os README, ESTUDO e guias de `estacao/`, `lab/pendrive/`, `lab/bancada-x86/`, `ferramentas/inventario/` e `pesquisa/compras/`. A pasta gerada (`content/docs/`), as páginas de produto preenchidas (`content/produto/`) e os JSON (`lib/dados.json`, `lib/versao.json`) não são versionados e são recriados a cada execução.
- **R2. Conteúdo de produto escrito à mão.** As páginas de produto ficam em `apps/estacao/conteudo-manual/produto/` (MDX), escritas a partir dos fatos do repositório. Cada afirmação sobre o que o produto faz tem lastro em spec, ADR ou estudo, e o texto diz o estágio (só documento, desenho, provado em contêiner, bloqueado, provado em máquina real). Dados vivos (níveis de prova, contagens, status de ADR, edições, versão, novidades) entram por marcadores `@@...@@` e por componentes que leem `lib/dados.json`.
- **R3. Estrutura.** Menu principal: Início, O produto, Como funciona, Edições, Segurança e privacidade, Testar, Estado e roteiro, Perguntas frequentes, Participar e, por último, **Documentação** (`/docs`, botão fixo também na barra de produto das páginas de documentação). O menu **não** lista specs nem ADRs. `/docs` tem seis seções, por tarefa e público: Começar, Guias, Conceitos, Referência, Decisões e especificações (ADRs com status e specs por assunto) e Estudos e medições. `/tecnico/**` redireciona de forma permanente para o novo endereço (mapa gerado pelo sync em `lib/redirecionamentos.json`, usado por `next.config.mjs`).
- **R4. Edições.** A página de edições lista Lite, Comum, Escolar e Workstation. Para a Workstation, mostra que a existência da edição é *Aceito* e que o desenho técnico é *Proposto*, com os status lidos das ADRs `estacao/quarta-edicao-workstation` e `estacao/edicao-workstation`.
- **R5. Nível de prova.** Toda página de spec traz o nível de prova do ROADMAP (só documento, desenho com teste estático, provado em contêiner, provado em máquina real ou bloqueado), com a data do commit do ROADMAP. Enquanto nenhum item do ROADMAP estiver em "provado em máquina real", o site diz que nenhum resultado do repositório vem de máquina real, e a frase some sozinha se isso mudar. O site não afirma teste, validação ou funcionamento em máquina real.
- **R6. ADRs com status.** Cada ADR dos domínios do site vira uma página com o status. ADR *Proposto* leva o rótulo de proposta e aparece em grupo próprio no índice. As ADRs de modelo comercial ficam fora, para o site não prometer preço nem economia.
- **R7. Guias públicos sem nome de pessoa.** Os dois guias de quem testa (`lab/pendrive/` e `lab/bancada-x86/`) saem como guias genéricos: sem nome de pessoa e sem o modelo nem o número da issue de uma máquina específica. As trocas ficam em regras do sync, e o sync falha se uma regra deixar de casar com a fonte.
- **R8. Links.** Links relativos do repositório viram links entre páginas do site; os que apontam para outros arquivos viram links para o GitHub (`https://github.com/fundacaobeta/distro-estacao-beta`); os que não têm destino são removidos e registrados como aviso.
- **R9. Baixar.** A página Testar e a página técnica Baixar não oferecem link de imagem nem de pendrive. Elas dizem que as imagens ainda não têm publicação assinada (chave minisign pendente) e descreve como se verifica um arquivo quando existir (assinatura e SHA-256).
- **R10. Texto do leitor.** Português claro, siglas explicadas na primeira vez, sem status de trabalho ("em preparação"), sem promessa de prazo, preço, economia ou conformidade jurídica. Betim é o ambiente de homologação, e não é cliente. O site não afirma parceria nem apoio de órgão.

### App
- **R11. Modelo.** Mesmo modelo do `docs-license`: Next 16, Fumadocs (busca, navegação, tema claro e escuro), OpenNext para Cloudflare, yarn 4 com `nodeLinker: node-modules`, testes `node --test`. App independente: próprio `package.json`, `yarn.lock` e `.yarnrc.yml`, sem workspace na raiz do repositório.
- **R12. Fora do modelo.** Não entram pedidos, banco, e-mail, rotas de API além da busca, pitch, gerador, pacotes `@acordo/*`, licença nem textos jurídicos do modelo, nem o domínio e o id de conta da Cloudflare do modelo.
- **R13. Privacidade.** Sem rastreamento, sem cookies, sem fontes nem JavaScript de terceiros. O site tem uma página de privacidade curta e verdadeira.
- **R14. Acessibilidade.** Contraste AA, foco visível, navegação por teclado, link de pular para o conteúdo, `lang="pt-BR"`, sem animação obrigatória e `prefers-reduced-motion` respeitado.
- **R15. Identidade.** Base sóbria da Fundação Beta com destaque em azul, tema claro e escuro, cartões, ícones lucide, ilustrações SVG próprias, fontes do sistema (nenhuma fonte é carregada de servidor externo) e nenhuma imagem de terceiros.
- **R20. Imagens.** Ilustrações WebP em `public/img/` (hero-estacao, edicao-lite, edicao-comum, edicao-escolar, edicao-workstation, seguranca, instalador, pendrive, windows-convivencia, hardware-antigo e og-estacao.png), com procedência em `public/img/PROCEDENCIA.md`. O componente `Imagem` usa o arquivo se existir (lista em `lib/imagens.json`, gerada pelo sync) e senão um bloco azul da marca; toda imagem tem `alt` descritivo; a meta Open Graph só aponta para og-estacao.png se o arquivo existir.
- **R19. Versão.** O rodapé e a página Estado mostram a versão, lida de `lib/versao.json`, que o sync gera do arquivo `VERSION` da raiz (ou da constante `0.1.0` se ele não existir). "Novidades" é lido de `docs/RELEASE-<versão>.md`; sem o arquivo, o site diz que não há notas.
- **R16. Configuração sem segredo.** `wrangler.jsonc` usa marcador `exemplo.invalid` e a variável `CLOUDFLARE_ACCOUNT_ID`. Enquanto o domínio não existir, o site pede aos buscadores que não indexem (`NEXT_PUBLIC_AMBIENTE=dev`).
- **R21. Diagramas Mermaid.** Blocos ```` ```mermaid ```` nas páginas de `/docs` (vindas de specs, ADRs, READMEs e estudos) e nas páginas de produto são desenhados no navegador pelo componente `Mermaid`, com tema claro e escuro, `securityLevel: 'strict'`, cores da marca e fonte do sistema. A biblioteca (`mermaid`, MIT, versão fixa) vem do build, é importada só na página que tem diagrama e não usa CDN. Sem JavaScript ou com erro, aparece o código-fonte em `<pre>`. O diagrama tem `role="img"` e nome acessível (`accTitle`, `title` ou "Diagrama de ..."). `/como-funciona` traz o fluxo do instalador por perfil de uso.

### Qualidade
- **R17. Testes.** `yarn test` verifica: o sync gera o esperado; nenhum link interno quebrado (conteúdo gerado, páginas à mão e código do app); nenhum caminho absoluto; nenhuma URL de rastreador ou de fonte externa; nenhuma frase que afirme prova em máquina real; nenhum nome de pessoa; ADR proposta rotulada; Workstation com os dois status; dados do JSON coerentes com o ROADMAP; o menu principal não contém "ADR" nem "spec" e `/tecnico` existe; os selos das páginas de produto citam só specs do ROADMAP; versão e novidades.
- **R18. `testar.sh`.** `apps/estacao/testar.sh` roda sem rede. Sem `node_modules`, roda só o sync e os testes que não dependem do Next e avisa "pulado". Com `node_modules`, roda também `tsc` e `eslint`.

## 4. Critérios de aceite
- **CA1 (R1, R2).** `node scripts/sync-content.mjs` recria `content/docs/` e `lib/dados.json` sem passos manuais, e uma segunda execução produz os mesmos arquivos.
- **CA2 (R3, R4).** A página de edições (produto) mostra as quatro edições, e a Workstation aparece com *Aceito* para a existência e *Proposto* para o desenho.
- **CA3 (R5).** Cada spec do site mostra o nível de prova e a data do ROADMAP, e `yarn test` falha se uma página afirmar prova em máquina real fora de negação.
- **CA4 (R6).** Toda ADR de `estacao`, `aplicativos`, `hardware`, `laboratorio` e `produto` (menos as de modelo comercial) tem página, e as Propostas têm o rótulo.
- **CA5 (R7).** Nenhum arquivo gerado contém nome de pessoa, modelo de máquina específico nem número de issue de máquina específica nos guias.
- **CA6 (R8, R17).** O teste de links não encontra link interno quebrado.
- **CA7 (R9).** A página Baixar não tem link para `.iso`, `.img` nem `.qcow2`.
- **CA8 (R11, R12, R16).** `yarn build`, `yarn typecheck` e `yarn lint` passam; a home, `/produto`, `/testar`, `/estado`, `/docs`, uma página de `/docs` e `/privacidade` respondem 200 em `yarn start`, e `/tecnico` redireciona para `/docs`.
- **CA9 (R13, R14).** Nenhuma URL de rastreador ou de terceiros no HTML nem no código; foco visível e link de pular presentes.
- **CA11 (R3, R20).** O teste falha se faltar Documentação no menu apontando para `/docs`, se `/tecnico` deixar de redirecionar, se faltar uma das seis seções, se uma `<Imagem>` ou `<img>` não tiver `alt` ou se o fallback de imagem sumir.
- **CA12 (R21).** O plugin `lib/remark-mermaid.mjs` converte só blocos `mermaid`; o sync preserva os blocos; depois do build, as páginas com diagrama têm o componente (`data-mermaid`) e `<noscript>` com o código; no navegador o `<svg>` aparece em tema claro, escuro e a 390 px, sem erro de console nem requisição externa.
- **CA10 (R18).** `sh apps/estacao/testar.sh` sai com 0 e imprime a linha `RESUMO ok=N falhou=0 pulado=N`.

## 5. Fora de escopo
- Site do BETA Alicerce.
- Publicação: domínio, conta, deploy e DNS são tarefas `[humano]`. O repositório não faz deploy nem contata a Cloudflare.
- Link de download de imagem ou de pendrive (publicação externa depende do dono).
- Texto jurídico da página de privacidade além do que o site faz de fato. A revisão é `[humano]`.
- Licença do código do app: MIT, e CC BY 4.0 para textos e ilustrações (decisão do dono em 28/12/2026, `produto/licenca-mit-para-o-codigo`). O app não copia a licença do modelo.
- Tradução, comentários, formulários e qualquer coleta de dados.
- Páginas de plano e tarefas de cada spec (ficam no GitHub, com link).

## 6. Dependências
- ADRs: `produto/dois-sites-estacao-e-alicerce` (Aceito), `produto/custo-zero-de-licenca`, `produto/desenvolver-o-minimo`, `produto/nome-do-ecossistema`, `produto/produto-nacional-betim-homologacao`, `estacao/quarta-edicao-workstation`, `estacao/edicao-workstation`.
- ROADMAP (`docs/specs/ROADMAP.md`) para os níveis de prova e as evidências.
- Modelo de site do repositório `docs-license` (somente leitura).

## 7. Perguntas em aberto
1. **Domínio e hospedagem:** qual endereço e qual conta da Cloudflare? Sem resposta, o site fica com marcador e sem indexação.
2. **Licença do código do app:** resolvida em 28/12/2026 (MIT; ver `produto/licenca-mit-para-o-codigo`).
3. **Cor e tipografia definitivas:** a ADR `estacao/visual-inspirado-no-zorin` está Proposta. O site usa azul e fontes do sistema até haver decisão.
4. **Revisão da página de privacidade** pelo encarregado ou pelo jurídico.
