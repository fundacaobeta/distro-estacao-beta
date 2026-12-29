# AGENTS.md: Estação Beta

Contrato do repositório para pessoas e agentes de IA. Ele complementa as diretrizes globais do dono e prevalece onde as duas divergirem.

## O que é
Estação Beta é a distro Linux da Fundação Beta para o setor público, e faz parte do ecossistema BETA Alicerce ([produto/nome-do-ecossistema](docs/adr/produto/nome-do-ecossistema.md)). Betim é o ambiente de homologação ([produto/produto-nacional-betim-homologacao](docs/adr/produto/produto-nacional-betim-homologacao.md)). A equipe é uma IA, uma ou duas pessoas e a comunidade ([produto/equipe-ia-e-comunidade](docs/adr/produto/equipe-ia-e-comunidade.md)).

## Layout de documentação (específico deste repositório)
- **Specs:** `docs/specs/<dominio>/<feature>/spec.md`, `plan.md` e `tasks.md`. Uma spec por domínio ou feature, e um plano por spec.
- **ADRs:** `docs/adr/<dominio>/<decisao>.md`, no formato Nygard (Contexto, Decisão, Status, Consequências).
- **Sem numeração sequencial:** specs e ADRs não levam número. A ordem vem do campo `Data` da ADR e das ondas do [ROADMAP](docs/specs/ROADMAP.md).
- **Domínios:** `produto`, `estacao`, `identidade`, `gestao`, `aplicativos`, `servidores`, `seguranca`, `hardware`, `setores` e `laboratorio`. Um domínio novo exige atualizar este arquivo, o ROADMAP e o índice de ADRs.
- **Referências:** pelo caminho `dominio/nome`, nunca por número.
- **Contratos entre módulos:** cada um é definido uma vez, na spec do domínio dono. Hoje são sete:
  - perfil de uso: `estacao/instalador-e-provisionamento`;
  - identidade: `identidade/servidor-de-identidade`;
  - repositório do tenant: `gestao/configuracao-como-codigo`;
  - telemetria (`beta.telemetria/v1`): `gestao/agente-beta`;
  - base de compatibilidade (`compat-db`): `aplicativos/compatibilidade-windows`;
  - resultado de bancada (`beta.bancada/v1`): `laboratorio/bancada-x86`;
  - manifesto de pendrive (`beta.pendrive/v2`): `laboratorio/pendrives-de-teste`.
- **Status:** ADR *Aceito* é decisão do dono do produto. *Aceito (delegado)* é decisão tomada pelo coordenador por delegação expressa do dono (17/12/2026), revisável por ele a qualquer momento. *Proposto* depende de confirmação ou de medição.
- **Tarefas:** nos `tasks.md`, as que exigem pessoa levam a marca `[humano]`.

## Monorepo
Todo o núcleo vive neste repositório ([produto/monorepo](docs/adr/produto/monorepo.md)). Os repositórios de tenant das prefeituras são separados e herdam o núcleo por tag assinada.

| Diretório | O que é | Dono (spec) |
|---|---|---|
| `docs/` | Specs e ADRs por domínio | — |
| `estacao/imagens/` | Imagens da distro por base e edição | `estacao/base-e-build` |
| `estacao/politicas/` | Chromium, desktop e travas | `estacao/navegador-gerenciado`, `estacao/politicas-da-estacao`, `estacao/travas-shadow-ti` |
| `estacao/pacotes/` | Pacotes próprios (fontes, tema) | `estacao/edicoes-e-ambiente-grafico` |
| `estacao/instalador/` | Instalador por uso | `estacao/instalador-e-provisionamento` |
| `estacao/windows/` | Kit de instalação e GPO para as máquinas Windows em convivência | `estacao/kit-windows` |
| `alicerce/` | Componentes de servidor do BETA Alicerce (agente, control, dns, extensao-navegador, identidade, infra, senhas, servidor, workspace) | specs de `identidade/`, `gestao/` e `servidores/` |
| `config/` | Contrato do tenant: esquema, núcleo, tenant de exemplo e ferramentas de composição e pacote | `gestao/configuracao-como-codigo` |
| `ferramentas/` | Inventário de hardware, validador de docs, avaliações de qualidade (`ferramentas/avaliacao`) e outras ferramentas | `laboratorio/laboratorio-e-benchmarks`, `hardware/hardware-e-obsolescencia` |
| `lab/` | Laboratório reprodutível (office, desktop, agentes, wine, corpus por manifesto, resultados) | `laboratorio/laboratorio-e-benchmarks` |
| `pesquisa/` | Pesquisas com dados públicos (compras) | `hardware/hardware-e-obsolescencia` |
| `modelos/` | Modelos de documentos (termo de referência de compras) | `hardware/hardware-e-obsolescencia` |
| `apps/` | Sites públicos da Estação (`apps/estacao`) e do BETA Alicerce (`apps/alicerce`), com conteúdo gerado do próprio repositório | `produto/site-da-estacao`, `produto/site-do-alicerce` |
| `ci/` | Scripts portáveis chamados pelo CI de qualquer forja | `gestao/configuracao-como-codigo` |

**Regras do monorepo:**
- Uma mudança de contrato entra no mesmo PR que os consumidores.
- Cada área tem um `testar.sh` curto, sem rede e sem benchmark pesado, que roda com `make test-<area>`. `make test` roda todas, e o CI roda só as alteradas (`ci/areas-alteradas.sh`).
- Caminhos sempre relativos à raiz do repositório. Nunca caminho absoluto de uma máquina.
- Nada de arquivo grande ou de terceiros: corpus, imagens e dados brutos entram por manifesto (URL + sha256).

## Regras do produto que valem para qualquer mudança
- Custo zero de licença. Só se aceitam taxas obrigatórias de plataforma ([produto/custo-zero-de-licenca](docs/adr/produto/custo-zero-de-licenca.md)).
- Código sob MIT e conteúdo (imagens geradas, textos, docs) sob CC BY 4.0; terceiros mantêm a própria licença ([produto/licenca-mit-para-o-codigo](docs/adr/produto/licenca-mit-para-o-codigo.md)).
- Desenvolver o mínimo e integrar o existente ([produto/desenvolver-o-minimo](docs/adr/produto/desenvolver-o-minimo.md)).
- O escritório é só ArtCraft. O LibreOffice serve apenas como régua de laboratório ([aplicativos/escritorio-somente-artcraft](docs/adr/aplicativos/escritorio-somente-artcraft.md)).
- Nenhuma instalação pelo usuário sem a TI ([estacao/nenhuma-instalacao-sem-ti](docs/adr/estacao/nenhuma-instalacao-sem-ti.md)).
- Toda configuração é código ([gestao/tudo-como-codigo](docs/adr/gestao/tudo-como-codigo.md)).
- Contribuição upstream segue as regras de cada projeto. No ArtCraft vale a sala limpa: sem medições de outras suítes, sem capturas e com arquivos citados por URL e sha256.

## Git e GitHub
- Commits assinados por quem fez o trabalho. Uma IA entra só como trailer `Co-Authored-By`.
- GitHub sempre pelo `gh`.
- Nada de push, merge ou publicação externa sem aprovação específica do dono.

## Discussões
As issues de discussão ficam em `fundacaobeta/distro-estacao-beta`, de #1 a #81, com o épico em #13. Uma decisão nova primeiro vira comentário "Decisão do dono" na issue e depois ADR.
