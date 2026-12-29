# Plano — produto/site-do-alicerce

## 1. Arquitetura
- **App independente** em `apps/alicerce`: Next 16, Fumadocs 16, Tailwind 4, OpenNext para Cloudflare. Versões fixadas como no modelo (docs-license).
- **Duas coleções Fumadocs** (`source.config.ts`): `produto` (`content/produto`, servida na raiz por `app/[slug]/page.tsx`, com `dynamicParams = false`) e `docs` (`content/docs`, servida em `/docs` pelo `DocsLayout`, com abas na barra lateral e `BarraProduto` no topo). A busca (`/api/search`) indexa as duas, no servidor do próprio site.
- **Páginas de produto**: MDX à mão em `conteudo-manual/produto/`, copiado pelo sync para `content/produto/`. Componentes: `Lastro` (spec, ADR e estudo com nível e status lidos de `lib/alicerce-data.json`), `Peca`, `Passos`, `Pergunta`, `Comandos` e as ilustrações SVG de `components/Ilustracoes.tsx` (início, portes, estágios, defesas). A home (`app/page.tsx`) é TSX.
- **Menu** em `lib/menu.json`, usado pelo cabeçalho (`lib/layout.shared.tsx`) e pelo rodapé. Tem as páginas de produto e a Documentação (`/docs`) como último item, também no rodapé. Redirecionamentos de `/tecnico` em `next.config.mjs`.
- **Sync** (`scripts/sync-content.mjs`, só biblioteca padrão do Node): lê o repositório por caminho relativo à raiz, reescreve links relativos (rota do site, URL do GitHub ou texto puro), escapa `<` e `{` fora de código e grava `content/docs` e `lib/imagens.json` (imagens presentes em `public/img`). Copia o conteúdo manual e resolve marcadores `{/* SYNC:NOME */}`: dados simples (`VERSAO`, `DATA_ROADMAP`, `N_*`) e blocos (`RESUMO`, `NIVEIS`, `FRENTES`, `PORTES`, `ESTADO`, `NOVIDADES`, e as listas por domínio).
- **Versão**: o sync prefere `VERSION` da raiz e cai na constante `VERSAO_PADRAO`. Grava `lib/versao.json` (versão e se há novidades) e lê `docs/RELEASE-<versão>.md` para a seção de novidades, que some quando o arquivo não existe.
- **Nível de prova** é lido do início do texto da coluna Estado do ROADMAP (`só documento`, `protótipo provado em contêiner`, `provado em máquina real`, `bloqueado`). Texto fora desses padrões vira "Ver o ROADMAP".
- **Estudos** vêm de uma lista curada em `ESTUDOS`, com aviso de possível defasagem.
- **Visual**: índigo como destaque, tokens `fd-*` nos dois temas, fontes do sistema, `prefers-color-scheme` respeitado.

## 2. Decisões
- `.md` para o conteúdo técnico copiado (evita erros de MDX com `{` e `<`) e `.mdx` para as páginas à mão.
- Afirmação de produto sempre com lastro visível e estágio; o texto fala em "desenho" quando algo só está em spec.
- ADRs do domínio produto entram só as que afetam o Alicerce (lista fixa no sync).
- O modelo foi copiado só no que serve: layout, componentes de UI e CSS. Fora: pedidos, D1, e-mail, pitch, gerador, pacotes de outros repositórios, licença e logo do modelo.
- Licença do código do app: MIT; textos e ilustrações CC BY 4.0 (decisão do dono em 28/12/2026).

## 3. Testes
`test/site.test.mjs` (sync, links e âncoras, texto, estrutura de produto) e `test/codigo.test.mjs` (código do app). `testar.sh` roda sync, testes, `tsc` e `eslint` quando há `node_modules`, e avisa "pulado" quando não há.

## 4. Riscos
- Texto de produto pode ficar defasado quando o ROADMAP mudar de nível uma spec; os números e etiquetas vêm do sync, mas as frases de "o que funciona" e "o que falta" são à mão (T11).
- Um README antigo pode contradizer o ROADMAP (alguns dizem "ainda não tem código"). O site avisa nas páginas de estudo e o estado vale o do ROADMAP.
- O nível de prova depende do formato do ROADMAP; mudança de formato cai em "Ver o ROADMAP" até o sync ser ajustado.

- **Imagens.** `components/Imagem.tsx` consulta `lib/imagens.json` (via `lib/imagens.ts`) e cai num SVG da marca com `role="img"` e `aria-label` quando o WebP não existe.

- **Diagramas Mermaid.** `lib/remark-mermaid.mjs` (remark próprio, sem dependência) troca ```mermaid por `<Mermaid chart={"..."}/>`, com o texto como literal JSON, e está ligado em `source.config.ts`. `components/Mermaid.tsx` é cliente: importa `mermaid` (13.0.0, MIT, versão fixa) por `import()` só quando a página tem diagrama, usa `securityLevel: 'strict'`, tema `base` com cores índigo, segue a classe `dark` do `<html>` e re-renderiza ao trocar. Falha ou JS desligado mostram o código em `<pre>` (`<noscript>` e erro capturado). O `aria-label` vem de `accTitle` ou `title`, ou do texto resumido. O sync não altera blocos de código. Testes em `test/mermaid.test.mjs`.
