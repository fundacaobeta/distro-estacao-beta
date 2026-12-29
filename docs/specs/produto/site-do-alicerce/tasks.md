# Tarefas — produto/site-do-alicerce

Marca `[humano]`: tarefa que um agente de IA não executa sozinho.

## Fase 1 — App e conteúdo
- [x] T1 Criar `apps/alicerce` com Next, Fumadocs, estilos e componentes. Resultado: `yarn build` passa.
- [x] T2 Escrever o sync e as páginas à mão. Resultado: `content/docs` gerado com páginas de spec, plano, tarefas, ADR e estudo.
- [x] T3 Escrever os testes e o `testar.sh`. Resultado: `sh apps/alicerce/testar.sh` passa sem rede.
- [x] T4 Escrever o README do app com desenvolvimento, build, teste e publicação (só documentação).

## Fase 1b — Redesenho como site de produto
- [x] T13 Estrutura de produto: menu, home, páginas O produto, Como funciona, Peças e portes, Segurança e privacidade, Testar, Estado e roteiro, Perguntas e Participar. Resultado: build passa e as rotas devolvem 200.
- [x] T14 Mover specs, ADRs e estudos para `/tecnico`, com índice por assunto, busca e rótulos.
- [x] T15 Ilustrações SVG, componentes de lastro e tema claro e escuro.
- [x] T16 Versão e novidades lidas de `VERSION` e `docs/RELEASE-<versão>.md`, com ausência tratada.
- [x] T17 Testes novos: menu sem "ADR" nem "spec", `/tecnico` existe, ids de lastro, âncoras, versão, ausência de download.

## Fase 2 — Publicação
- [ ] T5 [humano] Escolher o domínio e a conta de hospedagem (nome de marca e verificação de domínio, ver `produto/nome-do-ecossistema`).
- [ ] T6 [humano] Aprovar a primeira publicação externa e executar o deploy com credencial própria.
- [ ] T7 [humano] Revisão jurídica da página de privacidade.
- [x] T8 [humano] Decidir a licença do código do app (feito em 28/12/2026: MIT, ver `produto/licenca-mit-para-o-codigo`).
- [ ] T9 Acrescentar o app ao CI de forma que rode só quando `apps/alicerce/**` ou as fontes do conteúdo mudarem.
- [ ] T10 [humano] Gerar a chave minisign e publicar a primeira imagem assinada; só então atualizar a página Baixar.

## Fase 3 — Manutenção
- [ ] T11 Revisar as páginas à mão (frentes e início) quando o ROADMAP mudar de nível uma spec.
- [ ] T12 Quando a spec do site da Estação existir, ligar os dois sites por link.
- [x] T18 Mover a documentação de `/tecnico` para `/docs` (seis seções), com redirecionamentos, menu, sitemap e testes.
- [x] T19 Landing de produto e componente `Imagem` com fallback; meta Open Graph condicionada ao arquivo.
- [x] T20 Barra de produto no topo da documentação; capturas em 1440 e 390 px sem rolagem horizontal.
- [x] T22 Diagramas Mermaid: plugin remark, componente cliente, diagrama de arquitetura em /como-funciona, testes e capturas (claro, escuro, 390 px) sem erro de console nem requisição externa.
- [ ] T21 [humano] Integrar por merge os WebP e og-alicerce.png da outra worktree e rever as capturas com as imagens reais.
- [x] T23 `Imagem` para ilustrações com fundo transparente: sem caixa, sombra de caixa nem cantos arredondados; `object-contain`, `drop-shadow` e halo índigo em CSS. Teste `test/imagens-transparentes.test.mjs` exige alfa nos WebP.
- [ ] T24 Após o merge das imagens transparentes (T21), retirar `{ todo: 'aguardando imagens transparentes' }` de `apps/alicerce/test/imagens-transparentes.test.mjs` para o teste passar a valer.
