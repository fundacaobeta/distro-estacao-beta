# Três edições client: Lite, Comum e Escolar

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #1, #21, #60 (fundacaobeta/distro-estacao-beta)

## Contexto
As propostas anteriores eram três edições por peso (leve, KDE, estado da arte) e três por uso (ultraleve, portaria, uso diário). O dono decidiu por duas edições e informou que o parque tem no mínimo 2 GB, com 4 GB virando o mínimo, e que não há 32 bits (#21, #1). Depois, o dono acrescentou uma edição **Escolar** ("vamos ter versão Lite, Comum e Escolar", pergunta 11).

## Decisão
Há três edições client: **Lite**, para 2 a 4 GB de RAM e CPU antiga; **Comum**, para 4 GB ou mais; e **Escolar**, para escolas e laboratórios, com filtro de DNS mais restrito para alunos e perfil de laboratório. A Escolar não tem imagem própria: é rótulo de política mais perfil sobre o ambiente gráfico da Comum ou da Lite (D33). Todas são 64 bits. Os demais usos (portaria, administrativo, arte, saúde, quiosque) são **perfis**, não edições (`estacao/instalador-pergunta-o-uso`). A edição servidor é separada. O ambiente gráfico de cada edição é decidido pelo laboratório.

## Status
Aceito.

## Consequências
- Na medição de #60, Plasma usou 462 MiB e Xfce 160 MiB. Isso tende a pôr Xfce ou LXQt na Lite e Plasma na Comum, a confirmar em máquina real.
- **Decisão D33 (delegada, 17/12/2026):** a Escolar é **edição como rótulo de política mais perfil**, sobre o ambiente gráfico da Comum ou da Lite, **sem imagem própria**. São no máximo dois ambientes gráficos para manter, por causa da equipe mínima. Isso vale no lugar de qualquer leitura de "imagem própria" para a Escolar.
- A mesma base, as mesmas políticas e os mesmos agentes valem para as três edições.
- **Nota (17/12/2026):** o dono acrescentou a Workstation como quarta edição client (`estacao/quarta-edicao-workstation`). Esta ADR continua valendo para Lite, Comum e Escolar.
