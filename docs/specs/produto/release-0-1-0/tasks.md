# Tarefas: produto/release-0-1-0

Marca `[humano]`: tarefa que um agente de IA não executa sozinho.

## Fase 1: preparação (feita nesta frente)
- [x] T1 Escrever `docs/RELEASE-0.1.0.md`. Resultado: R4.
- [x] T2 Criar `CHANGELOG.md` e `VERSION`. Resultado: R5.
- [x] T3 Conferir as versões e decidir o núcleo; escrever a ADR `produto/versao-0-1-0-e-versionamento`. Resultado: R6.
- [x] T4 Escrever `ci/release/preparar.sh` e `ci/release/testar.sh`. Resultado: R8, CA4, CA5, CA7.

## Fase 2: gates (antes da tag)
- [ ] T5 Corrigir os achados novos de ShellCheck (SC2337) em `alicerce/servidor/imagem/` e deixar o workflow `ci` verde na `main`. Resultado: R1, CA1.
- [ ] T6 Rodar `make test`, `make avaliar PULAR=mutacao` e `python3 ferramentas/docs/validar.py` no commit final. Resultado: R2, CA2.
- [ ] T7 Medir o Scorecard de novo e registrar a nota em `docs/RELEASE-0.1.0.md`. Resultado: R3, CA3.
- [ ] T8 `[humano]` Decidir ou manter pendentes as ADRs *Proposto* listadas nas notas. Resultado: R7, CA6.
- [ ] T9 `[humano]` Decidir a licença do repositório e dos sites. Resultado: arquivo de licença na raiz.

## Fase 3: publicação (depende de pessoa)
- [ ] T10 `[humano]` Rodar `sh ci/release/preparar.sh` e executar o comando de tag assinada que ele imprime. Resultado: tag `v0.1.0` assinada, local.
- [ ] T11 `[humano]` Publicar a tag (`git push origin v0.1.0`), depois de revisar. Resultado: tag no GitHub.
- [ ] T12 `[humano]` Criar o GitHub Release com as notas de `docs/RELEASE-0.1.0.md`. Resultado: release publicado.
- [ ] T13 `[humano]` Gerar a chave minisign (cerimônia) e assinar os artefatos que forem publicados. Resultado: chave pública no repositório.
- [ ] T14 `[humano]` Decidir e publicar as imagens e o pendrive, com assinatura. Resultado: artefatos com assinatura verificável.
- [ ] T15 `[humano]` Publicar os sites (domínio, conta Cloudflare, privacidade revisada). Resultado: sites no ar.
