# Imagens Fedora bootc usam uma release suportada

- **Domínio:** estacao
- **Data:** 2026-12-21 (aceita em 2026-12-22)
- **Status:** Aceito (delegado)
- **Fontes:** `pesquisa/estado-da-arte/base-imutavel.md`, https://endoflife.date/api/fedora.json (acesso em 21/12/2026)

## Contexto
As imagens `estacao/imagens/fedora-bootc/Containerfile*` fixam `quay.io/fedora/fedora-bootc:43` por digest. O Fedora 43 chegou ao fim de vida em 02/12/2026, e deixou de receber correções de segurança. As releases 44 (fim em 02/06/2027) e 45 (fim em 08/12/2027) existem, e o registro tem as etiquetas 44, 45 e 46 (consulta ao quay.io em 21/12/2026). O Dependabot não resolve `ARG BASE=imagem@sha256:...`, então ninguém recebe aviso automático dessa troca (`.github/DIGESTS-PROPOSTOS.md`). A base final continua em aberto (`estacao/base-da-distro`, Proposto) e esta ADR só trata da candidata Fedora.

## Decisão
As imagens Fedora bootc usam a release estável mais nova no momento da troca. Em 22/12/2026 é a 45 (lançada em 03/11/2026, fim de vida em 08/12/2027, conforme endoflife.date). A etiqueta `46` existe no quay.io, mas o Fedora 46 ainda não consta como release no endoflife.date, então é pré-lançamento e não foi usada. Os três `Containerfile*` fixam `quay.io/fedora/fedora-bootc:45@sha256:84d3b4c6a7420f123f4c233fd468dc66fc9a9f0def243b7ea37c711b8e48dc82` (digest do índice multi-arquitetura, lido com `docker buildx imagetools inspect`). Uma regra no `testar.sh` das imagens que avise quando a release fixada estiver a menos de 60 dias do fim de vida continua como melhoria futura, fora desta troca. A troca não escolhe o Fedora como base.

## Status
Aceito (delegado): decisão técnica tomada pelo coordenador por delegação do dono (17/12/2026), revisável por ele a qualquer momento. Reconstrução e verificação: ver `estacao/imagens/workstation/ESTUDO.md`.

## Consequências
- Troca anual: a 45 acaba em 08/12/2027 e a ADR precisa ser repetida antes disso.
- A candidata Fedora deixa de usar uma base sem correções de segurança.
- Os testes e medições feitos sobre o Fedora 43 (`estacao/instalador/ESTUDO.md`, `estacao/imagens/RESULTADOS.md`) precisam ser repetidos ou marcados como feitos na 43.
- O Fedora exige essa troca todo ano. Isso pesa na escolha da base, por causa da equipe mínima, e favorece o AlmaLinux 10 (suporte até 2035).
