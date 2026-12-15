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
- **Contratos entre módulos:** cada um é definido uma vez, na spec do domínio dono. Hoje são três:
  - perfil de uso: `estacao/instalador-e-provisionamento`;
  - identidade: `identidade/servidor-de-identidade`;
  - repositório do tenant: `gestao/configuracao-como-codigo`.
- **Status:** ADR *Aceito* é decisão do dono do produto. *Proposto* depende de confirmação ou de medição.
- **Tarefas:** nos `tasks.md`, as que exigem pessoa levam a marca `[humano]`.

## Regras do produto que valem para qualquer mudança
- Custo zero de licença. Só se aceitam taxas obrigatórias de plataforma ([produto/custo-zero-de-licenca](docs/adr/produto/custo-zero-de-licenca.md)).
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
As issues de discussão ficam em `fundacaobeta/distro-estacao-beta`, de #1 a #60, com o épico em #13. Uma decisão nova primeiro vira comentário "Decisão do dono" na issue e depois ADR.
