# Dependências dos sites e da ferramenta de documentação: avisos e licenças (2026-12-23)

## Método e limites
- **Escopo:** `apps/estacao` e `apps/alicerce` (no `HEAD`, instalados de novo com `yarn install --immutable` em `/tmp/beta-site-src`, para não medir o trabalho em andamento de Mermaid) e `ferramentas/docs` (cópia do `package.json` e do `yarn.lock` que estão sem versionar na árvore de outro agente, instalada em `/tmp/beta-dep/fd`). Nada no repositório foi alterado.
- **Avisos:** `yarn npm audit --all --recursive --json` (Yarn 4.15.0 nos sites, 4.9.2 na ferramenta). Consulta o banco de avisos do registro npm; só essa consulta usa rede.
- **Licenças:** `license-checker-rseidelsohn` sobre o `node_modules` instalado (839 pacotes em cada site, 197 em `ferramentas/docs`; direto e transitivo, o próprio projeto incluído). Só os binários nativos da plataforma do medidor (darwin-arm64) são instalados; os binários de outras plataformas que o `yarn.lock` lista (Linux, Windows) não foram inspecionados, mas pertencem aos mesmos pacotes e costumam ter a mesma licença.
- **Fora desta medição:** Rust (`alicerce/agente`, coberto por `deny.toml` no gate da cadeia), Python (`config/ferramentas/requirements.txt`) e a extensão do navegador. `cargo-audit` e `cargo-deny` não estão instalados nesta máquina.

## Avisos de segurança

| Projeto | Crítica | Alta | Moderada | Baixa | Obsolescência (moderada) |
|---|---|---|---|---|---|
| `apps/estacao` | 0 | 0 | 1 | 0 | 2 |
| `apps/alicerce` | 0 | 0 | 1 | 0 | 2 |
| `ferramentas/docs` (sem versionar) | 0 | 2 | 10 | 2 | 1 |

**Sites (iguais nos dois):**
- `terser` 5.46.0, GHSA-6jpm-p5cq-9q44 (moderada): sourcemap vaza o código-fonte de entrada. Entra por `@node-minify/terser` 10.5.0. Correção: `terser` ≥ 5.51.3, por `resolutions` no `package.json` de cada app ou atualização de `@node-minify`. O mesmo aviso derruba a nota de Vulnerabilities do Scorecard ([relatório](2026-12-23-scorecard.md)). Impacto prático: o código dos sites já é público, então o vazamento não expõe segredo.
- `eslint` 9.39.1 e `node-domexception` 1.0.0: pacotes marcados como obsoletos, sem vulnerabilidade.

**`ferramentas/docs` (validador de Mermaid, ainda sem commit, de outro agente):** `mermaid` 11.4.1 tem 8 avisos moderados e 1 baixo (XSS em rótulos de diagrama, injeção de CSS, laço infinito em Gantt e XY; corrigidos em ≥ 11.16.1). `lodash-es` 4.17.21 (alta: injeção de código em `_.template`; moderada: poluição de protótipo; corrige em ≥ 4.17.24), `parse5` 7.3.0 (alta: negação de serviço; ≥ 8.1.1 corrige), `uuid` 9.0.1 (moderada), `katex` 0.16.47 (baixa), `whatwg-encoding` (obsoleto). O validador roda em documentos do próprio repositório e sem rede, o que reduz a exposição, mas a atualização do `mermaid` para ≥ 11.16.1 resolve quase todos. **Aviso ao dono da frente:** os sites, no trabalho em andamento, também vão herdar o `mermaid` no `package.json`; conferir a versão antes do commit.

## Licenças

Resultado nos sites (os dois projetos têm a mesma distribuição):

| Licença | Pacotes | Classe |
|---|---|---|
| MIT | 645 | OSI e FSF livre |
| Apache-2.0 | 114 | OSI e FSF livre |
| ISC | 33 | OSI e FSF livre |
| BSD-2-Clause / BSD-3-Clause | 11 / 11 | OSI e FSF livre |
| MIT OR Apache-2.0 | 5 | OSI e FSF livre |
| MPL-2.0 | 3 | OSI e FSF livre (copyleft de arquivo) |
| LGPL-3.0-or-later | 2 | OSI e FSF livre (copyleft fraco) |
| CC0-1.0 | 2 | FSF livre; fora da lista da OSI |
| 0BSD | 1 | OSI e FSF livre |
| Python-2.0 | 1 | OSI e FSF livre |
| BlueOak-1.0.0 | 9 | permissiva; fora das listas da OSI e da FSF |
| CC-BY-4.0 | 1 | licença de dados, não de software; fora da lista da OSI |
| UNLICENSED | 1 | o próprio projeto (ver achado 1) |

`ferramentas/docs`: MIT 141, ISC 35, Apache-2.0 7, BSD-3-Clause 7, BSD-2-Clause 2, MIT-0 1, Unlicense 1, `(MPL-2.0 OR Apache-2.0)` 1 (`dompurify`), `MIT*` 1 (`khroma`, MIT declarado fora do campo de licença) e UNLICENSED 1 (o próprio projeto).

**Elastic, SSPL, BUSL, GPL/AGPL forte e licenças proprietárias: nenhuma encontrada** em nenhum dos três projetos.

### Achados
1. **Os três projetos declaram `UNLICENSED`** (`apps/estacao/package.json`, `apps/alicerce/package.json`, `ferramentas/docs/package.json`). Isso quer dizer "sem licença concedida". Depende da decisão do dono sobre a licença do código dos sites (T9 `[humano]`, também pendente na spec dos sites). Hoje não é uma dependência não livre, é a falta de licença do nosso próprio código.
2. **LGPL-3.0-or-later (`@img/sharp-libvips-*`, 2 versões):** biblioteca nativa de otimização de imagem do `sharp`, livre mas com copyleft; ela é carregada como biblioteca separada, o que atende à LGPL. Registrar na página de licenças do site quando houver publicação. Não bloqueia.
3. **BlueOak-1.0.0 (9 pacotes de infraestrutura de build, como `glob`, `minimatch`, `tar`, `lru-cache`) e CC-BY-4.0 (`caniuse-lite`, dados):** não constam das listas da OSI nem da FSF. A BlueOak é permissiva e compatível com uso livre; a política [produto/politica-de-licencas-osi-fsf](../../../docs/adr/produto/politica-de-licencas-osi-fsf.md) está *Proposta* e valeria para componentes críticos, não para ferramenta de build. Decisão do dono: aceitar como exceção.
4. **MPL-2.0 (`lightningcss`, `axe-core` transitivo, `dompurify` em dupla licença):** livre, com copyleft só sobre os arquivos da própria biblioteca. Sem obrigação para o código dos sites.

## Fechamento das tarefas de licenças dos sites
- **Estação (T15 de `produto/site-da-estacao`) e Alicerce (tarefa correspondente de `produto/site-do-alicerce`):** a conferência de licenças das dependências diretas e transitivas foi feita em 23/12/2026 e está registrada neste texto: nenhuma dependência não livre nem proprietária; os pontos acima são pendências de decisão do dono, não de código. Os `tasks.md` dos sites não foram editados, conforme o combinado.
- **Não coberto:** a licença do próprio código dos sites (achado 1) e a atribuição na página pública de licenças.
