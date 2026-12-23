# OpenSSF Scorecard: 2026-12-23

- **Ferramenta:** Scorecard v5.7.0 (`darwin_arm64`), sha256 `5b9d68508787a16edadabc9559743d0ef8388b730dbccaaf3052788947050202`, conferido contra `scorecard_checksums.txt` do release oficial.
- **Alvo:** `github.com/fundacaobeta/distro-estacao-beta`, commit remoto avaliado `6643f75` (a `main` no GitHub). O HEAD local tem 2 commits a mais que ainda não foram publicados e não entram na medição.
- **Nota: 5,7 de 10.** Linha de base em `ci/cadeia/scorecard-linha-de-base.json` (16/12/2026): 4,0. A nota de 5,8 citada no pedido não consta no repositório e não foi reproduzida; a medição de hoje deu 5,7 (queda de 0,1 frente a esse número, sem frente à linha de base). Saída completa em [2026-12-23-scorecard.json](2026-12-23-scorecard.json).

| Verificação | Nota | Motivo |
|---|---|---|
| Binary-Artifacts | 10 | nenhum binário no repositório |
| Branch-Protection | 0 | proteção de branch desligada na `main` |
| CI-Tests | n/d | nenhum pull request encontrado |
| CII-Best-Practices | 0 | sem selo OpenSSF Best Practices |
| Code-Review | 0 | 0 de 30 changesets aprovados |
| Contributors | 10 | 10 organizações contribuintes |
| Dangerous-Workflow | 10 | nenhum padrão perigoso |
| Dependency-Update-Tool | 10 | Dependabot detectado |
| Fuzzing | 0 | sem fuzzing |
| License | 0 | arquivo de licença ausente |
| Maintained | 0 | projeto criado há menos de 90 dias (sobe sozinho com o tempo) |
| Packaging | n/d | sem workflow de empacotamento |
| Pinned-Dependencies | 8 | imagens e comando npm sem hash: `lab/office/Dockerfile.layout:5`, `alicerce/senhas/lab/Dockerfile.bw:4` e duas fixtures de teste em `ci/cadeia/fixtures/` |
| SAST | 10 | CodeQL |
| Security-Policy | 10 | `SECURITY.md` |
| Signed-Releases | 0 | sem release assinada ou com proveniência |
| Token-Permissions | 10 | permissões mínimas nos workflows |
| Vulnerabilities | 9 | 1 aviso: GHSA-6jpm-p5cq-9q44 (terser, severidade média, vazamento de `sourcesContent` em sourcemap) |

## O que sobe, e quem faz
Só o dono do repositório pode fazer (cada item depende de configuração do GitHub ou de decisão):
- **Branch-Protection (0):** ativar regra de proteção na `main` (PR obrigatório, checks `ci`, `codeql` e `sast` obrigatórios, sem force-push).
- **Code-Review (0):** exigir ao menos 1 aprovação e passar a integrar por PR. Com equipe de uma pessoa e uma IA, a nota só sobe com um segundo revisor.
- **License (0):** decidir e adicionar `LICENSE` na raiz (tarefa T9 `[humano]`).
- **Signed-Releases (0):** publicar a release com assinatura (minisign, T13) ou proveniência SLSA.
- **CII-Best-Practices (0):** inscrever o projeto no selo OpenSSF Best Practices.

Sem decisão do dono, um agente pode fazer:
- **Pinned-Dependencies (8):** fixar por digest as duas imagens de `lab/office/Dockerfile.layout` e `alicerce/senhas/lab/Dockerfile.bw` (as fixtures de `ci/cadeia/fixtures/` são plantadas de propósito e ficam como estão). Não feito aqui, fora do escopo.
- **Vulnerabilities (9):** atualizar `terser` para 5.51.3 ou superior nos sites (ver [dependências](2026-12-23-dependencias-sites.md)). Não feito aqui, pois `apps/**` está com outros agentes.

## Limites
- A pontuação mede o estado remoto; o que existe só localmente não conta.
- CI-Tests e Packaging não pontuam (n/d) e ficam fora da média.
- Fuzzing (0) não tem ação planejada na 0.1.0.

## Depois das correções

Medição não repetida: o Scorecard só reflete o remoto depois do push.

- **Pinned-Dependencies, `alicerce/senhas/lab/Dockerfile.bw`:** a imagem base já tinha digest. O `npm install -g` foi trocado por `npm ci --ignore-scripts` sobre `bw/package.json` e `bw/package-lock.json` (versão exata 2026.11.2, integridade sha512 em todos os pacotes). O lock tem `overrides` (jsdom, multer, node-forge, papaparse, parse5, tmp) que eliminam as 11 vulnerabilidades altas do `npm audit`; restam koa (baixa) e semver (moderada). A imagem foi construída e `provar-servidor.sh` passou ponta a ponta.
- **Pinned-Dependencies, `lab/office/Dockerfile.layout:5`:** não corrigido. `FROM ${ARTCRAFT}` aponta para a imagem local `beta-lab:artcraft`, que não tem digest de registro e depende dos `.deb` não versionados; não foi possível construir nem fixar aqui.
- **Vulnerabilities (`ferramentas/docs`):** mermaid 11.4.1 para 13.0.0 (mesma versão dos sites) e jsdom 26.0.0 para 29.1.1, com `yarn.lock`. `yarn npm audit --all --recursive` sem achados; 15 diagramas válidos, 0 erros.
- **Gate da cadeia:** 0 novos achados, 0 permanentes.
- **Nota esperada:** Pinned-Dependencies sobe de 8 para cerca de 9 (restam `Dockerfile.layout` e as fixtures plantadas); Vulnerabilities sobe com o fim das 2 altas do validador. A nota só é confirmada por nova medição após o push.
