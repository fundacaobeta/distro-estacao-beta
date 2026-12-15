# Git: GitHub por padrão ou Git próprio da prefeitura

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #43 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono decidiu: GitHub, e dentro do Git próprio da prefeitura se ela quiser (#43).

## Decisão
O núcleo e os tenants ficam por padrão no GitHub da Fundação. A prefeitura pode manter o tenant no próprio Git (Forgejo, GitLab, Gitea). O pipeline não pode depender de recurso exclusivo do GitHub: a lógica fica em scripts portáveis, chamados pelo CI de qualquer forja.

## Status
Aceito.

## Consequências
- O tenant herda o núcleo por tag assinada, não por espelho vivo.
- Migrar entre forjas precisa ser simples e tem teste próprio.
- O painel para órgão sem TI fala com pelo menos GitHub e Forgejo.
