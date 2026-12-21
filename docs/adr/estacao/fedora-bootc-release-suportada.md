# Imagens Fedora bootc usam uma release suportada

- **Domínio:** estacao
- **Data:** 2026-12-21
- **Status:** Proposto
- **Fontes:** `pesquisa/estado-da-arte/base-imutavel.md`, https://endoflife.date/api/fedora.json (acesso em 21/12/2026)

## Contexto
As imagens `estacao/imagens/fedora-bootc/Containerfile*` fixam `quay.io/fedora/fedora-bootc:43` por digest. O Fedora 43 chegou ao fim de vida em 02/12/2026, e deixou de receber correções de segurança. As releases 44 (fim em 02/06/2027) e 45 (fim em 08/12/2027) existem, e o registro tem as etiquetas 44, 45 e 46 (consulta ao quay.io em 21/12/2026). O Dependabot não resolve `ARG BASE=imagem@sha256:...`, então ninguém recebe aviso automático dessa troca (`.github/DIGESTS-PROPOSTOS.md`). A base final continua em aberto (`estacao/base-da-distro`, Proposto) e esta ADR só trata da candidata Fedora.

## Decisão
Propor que as imagens Fedora bootc passem a usar a release estável mais nova no momento da troca (hoje a 45), com novo digest, e que uma regra no `testar.sh` das imagens avise quando a release fixada estiver a menos de 60 dias do fim de vida. A troca não escolhe o Fedora como base. Se o dono preferir ficar uma release atrás (44), a decisão é dele.

## Status
Proposto. Depende de confirmação do dono do produto e de uma reconstrução das imagens com o novo digest.

## Consequências
- A candidata Fedora deixa de usar uma base sem correções de segurança.
- Os testes e medições feitos sobre o Fedora 43 (`estacao/instalador/ESTUDO.md`, `estacao/imagens/RESULTADOS.md`) precisam ser repetidos ou marcados como feitos na 43.
- O Fedora exige essa troca todo ano. Isso pesa na escolha da base, por causa da equipe mínima, e favorece o AlmaLinux 10 (suporte até 2035).
