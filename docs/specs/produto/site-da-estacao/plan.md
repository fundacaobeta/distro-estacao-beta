# Plano — produto/site-da-estacao

## 1. Arquitetura
```
conteudo-manual/produto/*.mdx (à mão)       docs/specs, docs/adr, ROADMAP, READMEs, ESTUDOs, guias, VERSION, docs/RELEASE-*.md
conteudo-manual/*.mdx, edicoes.json                         │
        └──────────────── scripts/sync-content.mjs ─────────┘
                          │ (sem rede, só Node)
   ┌──────────────────────┼──────────────────────────┐
content/produto/**   content/docs/** (técnico)   lib/dados.json, lib/versao.json
   │                      │                            │
   └── fumadocs-mdx (.source: coleções produto e docs) ─┴─> Next 16 (app/) ── opennextjs-cloudflare (só documentado)
```
Rotas: `/`, `/produto`, `/como-funciona`, `/edicoes`, `/seguranca`, `/testar`, `/estado`, `/faq` e `/participar` (grupo `app/(site)`, layout de página inicial com o menu de produto); `/privacidade`; `/docs/**` (layout de documentação com barra lateral, fora do menu). A busca (`/api/search`) indexa as duas coleções.

Páginas geradas da documentação técnica são Markdown comum; as de produto são MDX, com os componentes `Selo` e `PainelNiveis` (estágio lido de `lib/dados.json`), `CartoesEdicoes`, `Passos`, `LinhaDoTempo`, `Pergunta` e seis ilustrações SVG próprias (`components/Ilustracoes.tsx`), que usam só as cores do tema.

## 2. Componentes escolhidos e licenças
| Componente | Papel | Licença | Observação |
|---|---|---|---|
| Next.js 16 | Framework | MIT | Mesma versão do modelo |
| Fumadocs (core, mdx, ui) | Docs, busca e navegação | MIT | Mesma versão do modelo |
| React 19, Tailwind 4, lucide-react | Interface | MIT, MIT, ISC | |
| `@opennextjs/cloudflare`, `wrangler` | Empacotar para Cloudflare | MIT, MIT ou Apache-2.0 | Só ferramenta de build; deploy é `[humano]` |
| `mermaid` 13.0.0 | Diagramas no navegador | MIT (conferido no registro npm) | Versão fixa; import dinâmico só no cliente; sem CDN |
| `scripts/sync-content.mjs` | Gerar conteúdo | Autoria própria | Só biblioteca padrão do Node |

As licenças acima vêm do que o modelo já usa e não foram reconferidas nos pacotes: **não verificado** nesta spec. O `yarn.lock` fixa as versões. O app não leva a licença do modelo.

### Diagramas (R21)
`lib/remark-mermaid.mjs` (remark, sem dependências) troca cada bloco `mermaid` por `<Mermaid chart="..." />`, com o texto como atributo de string no AST, o que evita reanálise de `{`, `<` e `>`. Está em `remarkPlugins` do `source.config.ts` e vale para `content/docs` e `content/produto`. `components/Mermaid.tsx` (cliente) segue a classe `dark` do `<html>` com `useSyncExternalStore`, renderiza uma vez por vez (a configuração do Mermaid é global) e mostra `<pre>` em caso de erro ou sem JS. Mesmos nomes de arquivo do `apps/alicerce`, para extração futura a um pacote comum.

## 3. Contratos
- **Entrada.** `docs/specs/ROADMAP.md`: linhas de tabela com três colunas (spec com link, dependências e estado) sob `## Onda N: ...`, a seção `## Estado` (legenda) e a linha `Resumo (...)`. O nível sai do início do estado: `só documento`, `protótipo provado em contêiner`, `provado em máquina real`, `bloqueado` ou `desenho...`. Estado não reconhecido vira "não classificado" e o teste falha.
- **ADR.** Primeira linha `# Título`, linhas `- **Data:**` e `- **Status:**`. O status vira uma das classes `aceito`, `aceito-delegado`, `proposto`, `substituido`, `rejeitado`.
- **Seções.** `SECOES` no sync lista, por seção, as specs, as ADRs relacionadas e os documentos do repositório. O sync falha se uma spec ou um arquivo configurado não existir.
- **Marcadores nas páginas à mão.** `@@VERSAO@@`, `@@NOVIDADES@@`, `@@INDICE_TECNICO@@`, `@@MEMBROS@@`, `@@EDICOES_TABELA@@`, `@@ESTADO_TABELA@@`, `@@ESTADO_LEGENDA@@`, `@@ESTADO_RESUMO@@`, `@@ESTADO_CONTAGEM@@`, `@@DATA_ROADMAP@@`, `@@NENHUM_REAL@@`, `@@ADRS_TABELA@@`, `@@STATUS:<dominio/adr>@@` e `@@NIVEL:<dominio/spec>@@`. Marcador desconhecido derruba o sync.
- **Edições.** `conteudo-manual/edicoes.json` cadastra nome, público, piso e imagem de cada edição e as ADRs que a definem. O status vem sempre da ADR.
- **Versão.** `VERSION` na raiz (criado pelo release) com `X.Y.Z`; sem ele vale `VERSAO_PADRAO` (`0.1.0`). Vai para `lib/versao.json`. `@@NOVIDADES@@` traz o primeiro bloco de `docs/RELEASE-<versão>.md` (primeiro parágrafo e itens) com link para o texto completo.
- **Menu.** `lib/menu.json` é a única fonte do menu principal; o teste verifica que ele não cita ADR nem spec e que termina em Documentação (`/docs`). O sync grava `lib/redirecionamentos.json` (rotas antigas de `/tecnico` para as novas) e `lib/imagens.json`; `next.config.mjs` usa o primeiro, com um coringa `/tecnico/:resto*` para `/docs`. `components/Imagem.tsx` cai num SVG azul quando o WebP não existe; `components/BarraProduto.tsx` abre o layout da documentação.
- **Saída.** `content/docs/**`, `content/produto/**`, `lib/versao.json` e `lib/dados.json` (`versao`, `roadmap`, `geradoDe`, `niveis`, `nenhumResultadoDeMaquinaReal`, `edicoes`, `specs`, `adrs`, `documentos`, `paginas`).
- **Data.** A data do ROADMAP é a do último commit que o alterou (`git log`). Sem git, o site diz que a data não está disponível.

## 4. Decisões
- **Produto à mão, técnico gerado.** O texto de produto não sai de specs por cópia: é escrito e checado contra elas, e os testes impedem marcador solto, selo de spec inexistente e frase de prova em máquina real. A documentação técnica continua gerada.
- **Menu de produto, técnico à parte.** A documentação técnica sai do menu para o site não parecer um despejo de ADRs.
- **Markdown simples para o conteúdo gerado.** Evita quebra do MDX com `{`, `<` e tabelas das specs. O sync ainda escapa `<` fora de código.
- **Remoção de nomes no sync, não na fonte.** Os guias de origem seguem como estão no repositório e o site publica a versão genérica. Cada regra tem de casar, senão o sync falha. Uma limpeza dos próprios guias é sugestão para o coordenador, não parte desta spec.
- **Sem fonte web.** Fontes do sistema, para não carregar nada de terceiros. As fontes livres da Estação (`estacao/pacotes/fontes/`) são para documentos do usuário e não entram no site.
- **ADRs de modelo comercial fora.** O site não promete preço nem economia (R10).
- **Cache do yarn fora do repositório** (`enableGlobalCache: true`), para não versionar `.yarn/cache`.

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| O ROADMAP muda de formato | O parser falha alto (spec fora do ROADMAP, estado não classificado) em vez de publicar errado |
| Texto novo de spec afirma prova em máquina real | `yarn test` rejeita a frase fora de negação |
| Um guia ganha nome de pessoa ou de máquina | Teste de nomes e regras do sync que falham quando não casam |
| Dependências do Node com vulnerabilidade | Dependabot do repositório e `yarn.lock` fixo; não verificado se o `dependabot.yml` já cobre `apps/` |
| Site publicado antes da revisão da privacidade | Tarefa `[humano]` T9 antes do deploy |

## 6. Estratégia de teste
- `test/sync.test.mjs`: páginas geradas, ADRs, rótulo de proposta, edições, níveis, determinismo.
- `test/links.test.mjs`: links internos do conteúdo e do código do app.
- `test/conteudo.test.mjs`: caminhos absolutos, rastreadores, cookies, nomes, frases proibidas, parceria, preço, link de download.
- `test/dados.test.mjs`: JSON de dados contra o ROADMAP.
- `test/produto.test.mjs`: menu com Documentação e sem ADR nem spec, redirecionamento de `/tecnico`, páginas de produto completas, selos válidos, versão e novidades, acessibilidade no CSS.
- `yarn build`, `yarn typecheck`, `yarn lint` e uma checagem com `curl` em `yarn start`.
