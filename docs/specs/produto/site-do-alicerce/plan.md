# Plano — produto/site-do-alicerce

## 1. Arquitetura
- **App independente** em `apps/alicerce`: Next 16, Fumadocs 16, Tailwind 4, OpenNext para Cloudflare. Versões fixadas como no modelo (docs-license).
- **Sync** (`scripts/sync-content.mjs`, só biblioteca padrão do Node): lê o repositório por caminho relativo à raiz, reescreve links relativos (rota do site, URL do GitHub ou texto puro quando o alvo não existe), escapa `<` fora de código e grava páginas `.md` com cabeçalho JSON. Marcadores `{/* SYNC:... */}` nas páginas à mão recebem listas geradas (specs, estudos, ADRs, estado, portes).
- **Dados** em `lib/alicerce-data.json` (ignorado): contagem por nível, specs com nível, ADRs com status, portes e um mapa rota → fonte. O componente `EtiquetaDePagina` usa o mapa para mostrar status, nível de prova e link da fonte em cada página copiada.
- **Nível de prova** é lido do início do texto da coluna Estado do ROADMAP (`só documento`, `protótipo provado em contêiner`, `provado em máquina real`, `bloqueado`). Texto fora desses padrões vira "Ver o ROADMAP".
- **Estudos** vêm de uma lista curada em `ESTUDOS` (README, ESTUDO e RESULTADOS de `alicerce/**`, `config/`, `lab/deteccao`, `lab/dns`, `lab/antivirus`). Eles ganham aviso de possível defasagem.
- **Busca** pelo `createFromSource` do Fumadocs, executada no servidor do próprio site.
- **Diagrama** em componente React com SVG e classes de tema, sem biblioteca.

## 2. Decisões
- `.md` para o conteúdo copiado (evita erros de MDX com `{` e `<` dos textos de origem) e `.mdx` só para as páginas à mão.
- ADRs do domínio produto entram só as que afetam o Alicerce (lista fixa no sync).
- O modelo foi copiado só no que serve: layout, componentes de UI e CSS. Fora: pedidos, D1, e-mail, pitch, gerador, pacotes `@acordo/*`, licença e logo do modelo.
- Licença do código do app: depende do dono do repositório; nenhum arquivo de licença do modelo foi copiado.

## 3. Testes
`test/site.test.mjs` (sync, links, texto) e `test/codigo.test.mjs` (código do app). `testar.sh` roda sync, testes, `tsc` e `eslint` quando há `node_modules`, e avisa "pulado" quando não há.

## 4. Riscos
- Um README antigo pode contradizer o ROADMAP (alguns dizem "ainda não tem código"). O site avisa nas páginas de estudo e o estado vale o do ROADMAP.
- O nível de prova depende do formato do ROADMAP; mudança de formato cai em "Ver o ROADMAP" até o sync ser ajustado.
