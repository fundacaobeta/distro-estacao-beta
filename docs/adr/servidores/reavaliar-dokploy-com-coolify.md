# Reavaliar o Dokploy com uma prova de conceito do Coolify

- **Domínio:** servidores
- **Data:** 2026-12-21
- **Status:** Proposto
- **Fontes:** `pesquisa/estado-da-arte/servidores.md` (API do GitHub, acesso 2026-12-21); `servidores/dokploy-nucleo-compilado-pela-beta`; `produto/desenvolver-o-minimo`

## Contexto
A Beta compila o Dokploy sem as pastas `/proprietary` e mantém um patch para isso (`servidores/dokploy-nucleo-compilado-pela-beta`). O repositório do Dokploy mistura Apache-2.0 e licença própria. O Coolify (v4.7.13, 2026-12-19) é Apache-2.0 na API do GitHub e não tem esse arranjo. Entre 2026-09-01 e 2026-12-21 o Dokploy publicou 67 avisos de segurança (média a crítica, sobretudo isolamento entre organizações) e o Coolify publicou 9, com 2 críticos de isolamento entre equipes corrigidos nas versões 4.1.1 e 4.2.0. Não se mediu se o Coolify cobre rollback com registry local, backup para o Garage, SSO por OIDC e gestão por API ou OpenTofu.

## Decisão
Proposta: fazer uma prova de conceito de uma semana com o Coolify, sem mudar nada no Dokploy enquanto ela corre. Critérios:
1. Licença: nenhuma pasta ou módulo exigido pela função usada fora de Apache-2.0 (`produto/custo-zero-de-licenca`).
2. Funções: rollback com registry local, backup para o Garage, SSO por OIDC com o Keycloak, uma instância por prefeitura e API estável para os módulos de `alicerce/infra`.
3. Segurança: tempo entre aviso e versão corrigida nos últimos 90 dias e superfície exposta com o proxy de autenticação na frente.
4. Custo de manutenção: horas por versão do Coolify contra as do patch `/proprietary` do Dokploy.

O resultado é uma recomendação ao dono. Só uma nova ADR, que substitua a do Dokploy, pode mudar a escolha.

## Status
Proposto. Depende de confirmação do dono para gastar a semana de prova de conceito.

## Consequências
- Se o Coolify cobrir os critérios, a Beta deixa de manter o patch `/proprietary` (menos código próprio, `produto/desenvolver-o-minimo`).
- Se não cobrir, a ADR é encerrada e o Dokploy fica como está, com as versões atualizadas em `pesquisa/estado-da-arte/atualizacoes-propostas-alicerce.md`.
- Custo: uma semana de trabalho de uma pessoa ou de uma IA. Sem custo de licença.
