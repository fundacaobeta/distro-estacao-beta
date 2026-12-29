# Spec produto/release-0-1-0: Versão 0.1.0

## 1. Contexto
O repositório reúne a Estação Beta e o BETA Alicerce e não tem versão marcada. A primeira versão, 0.1.0, é um protótipo: testado em contêiner e no CI, com pendrive x86 que deu boot em QEMU no CI, e sem prova em máquina real. A versão precisa dizer isso com clareza. O esquema de versão está em [produto/versao-0-1-0-e-versionamento](../../../adr/produto/versao-0-1-0-e-versionamento.md).

## 2. Objetivo
Deixar o repositório pronto para o dono etiquetar a 0.1.0: notas honestas, versões consistentes, gates verdes e um roteiro que só falta executar pelas pessoas. Esta spec não publica nada.

## 3. Requisitos
- **R1. Gates de CI verdes.** Os workflows `ci`, `codeql` e `sast` concluem com sucesso no commit que será etiquetado.
- **R2. Testes locais.** `make test` e `make avaliar PULAR=mutacao` passam. `python3 ferramentas/docs/validar.py` passa sem erro.
- **R3. Cadeia e Scorecard.** O gate da cadeia (`ci/cadeia/varrer.sh --gate`) não tem achado novo em relação à linha de base. O OpenSSF Scorecard é medido de novo e a nota é registrada nas notas da versão, sem queda frente a `ci/cadeia/scorecard-linha-de-base.json`.
- **R4. Notas da versão.** `docs/RELEASE-0.1.0.md` separa implementado, testado, publicado e validado em campo, lista o que não está incluído, os limites e as decisões pendentes, e abre com um resumo para leigo. Não afirma nada em máquina real.
- **R5. Changelog e versão.** `CHANGELOG.md` (Keep a Changelog, seção 0.1.0) e `VERSION` (`0.1.0`) existem e concordam com as notas.
- **R6. Versões consistentes.** O agente, a extensão e os sites estão em 0.1.0. A versão do núcleo (`config/nucleo/VERSAO`) e as dos contratos (`beta.*/v1`, `beta.pendrive/v2`) não mudam.
- **R7. ADRs dos pendentes.** Cada ADR *Proposto* citada nas notas está listada nas decisões pendentes. Uma ADR *Proposto* que o dono decidir antes da tag passa a *Aceito* e sai da lista.
- **R8. Preparação sem publicar.** `ci/release/preparar.sh` confere R4 a R6 e a árvore limpa, roda os testes rápidos e imprime o comando da tag assinada. O script não tem rede, não cria tag e não publica.
- **R9. Sem workflow de publicação.** Nenhum workflow novo publica release, imagem ou site. Publicação externa precisa de aprovação humana específica.

## 4. Critérios de aceite
- **CA1 (R1).** `gh run list` mostra `ci`, `codeql` e `sast` com sucesso no commit da tag.
- **CA2 (R2).** `make test`, `make avaliar PULAR=mutacao` e `python3 ferramentas/docs/validar.py` terminam com código 0.
- **CA3 (R3).** O gate da cadeia termina sem linha `NOVO`. A nota do Scorecard consta em `docs/RELEASE-0.1.0.md`.
- **CA4 (R4, R5).** `sh ci/release/preparar.sh` confere que `VERSION`, a seção do `CHANGELOG.md` e o título do `docs/RELEASE-0.1.0.md` dizem 0.1.0.
- **CA5 (R6).** `sh ci/release/testar.sh` falha se `alicerce/agente/Cargo.toml`, `alicerce/extensao-navegador/manifest.json` ou `package.json` divergirem de `VERSION`, e confere que `config/nucleo/VERSAO` não foi alterada por engano (continua 1.0.0).
- **CA6 (R7).** Cada ADR *Proposto* do índice aparece em "Decisões do dono ainda pendentes".
- **CA7 (R8).** `preparar.sh` imprime `git tag -s v0.1.0 -m ...` e não executa. Numa árvore suja, ele falha.
- **CA8 (R9).** `.github/workflows/` não contém workflow novo que crie release, publique imagem ou site (a revisão do PR confere).

## 5. Fora de escopo
- Tag assinada publicada, GitHub Release, chave minisign, publicação das imagens e dos sites (tarefas `[humano]` em `tasks.md`).
- Provas em máquina real, que são da bancada x86.
- Mudança de contrato, de esquema ou do núcleo.
- Edição de ROADMAP e AGENTS.md; o coordenador faz.

## 6. Perguntas abertas
1. O dono quer alinhar o núcleo do tenant a 0.1.0? A recomendação é não (ADR de versionamento).
2. Qual é a licença do repositório? Resolvida em 28/12/2026 por decisão do dono: MIT para o código e CC BY 4.0 para o conteúdo (`LICENSE`, `LICENSE-CONTEUDO`).
