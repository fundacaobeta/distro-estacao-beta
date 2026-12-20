# Tarefas — produto/site-do-alicerce

Marca `[humano]`: tarefa que um agente de IA não executa sozinho.

## Fase 1 — App e conteúdo
- [x] T1 Criar `apps/alicerce` com Next, Fumadocs, estilos e componentes. Resultado: `yarn build` passa.
- [x] T2 Escrever o sync e as páginas à mão. Resultado: `content/docs` gerado com páginas de spec, plano, tarefas, ADR e estudo.
- [x] T3 Escrever os testes e o `testar.sh`. Resultado: `sh apps/alicerce/testar.sh` passa sem rede.
- [x] T4 Escrever o README do app com desenvolvimento, build, teste e publicação (só documentação).

## Fase 2 — Publicação
- [ ] T5 [humano] Escolher o domínio e a conta de hospedagem (nome de marca e verificação de domínio, ver `produto/nome-do-ecossistema`).
- [ ] T6 [humano] Aprovar a primeira publicação externa e executar o deploy com credencial própria.
- [ ] T7 [humano] Revisão jurídica da página de privacidade.
- [ ] T8 [humano] Decidir a licença do código do app.
- [ ] T9 Acrescentar o app ao CI de forma que rode só quando `apps/alicerce/**` ou as fontes do conteúdo mudarem.
- [ ] T10 [humano] Gerar a chave minisign e publicar a primeira imagem assinada; só então atualizar a página Baixar.

## Fase 3 — Manutenção
- [ ] T11 Revisar as páginas à mão (frentes e início) quando o ROADMAP mudar de nível uma spec.
- [ ] T12 Quando a spec do site da Estação existir, ligar os dois sites por link.
