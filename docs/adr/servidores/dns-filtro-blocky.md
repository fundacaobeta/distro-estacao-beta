# Blocky como servidor DNS com filtragem padrão

- **Domínio:** servidores
- **Data:** 2026-12-17
- **Status:** Aceito
- **Fontes:** issue #51; medições em `lab/dns/`

## Contexto
A pergunta 10 comparou Pi-hole, AdGuard Home, Technitium, Blocky e Unbound com RPZ. No laboratório:
- o Blocky sustentou cerca de 48 mil QPS com cerca de 100 MiB;
- o AdGuard Home ficou entre 3,2 mil e 8,3 mil QPS, com instabilidade;
- o pico estimado de Betim é cerca de 21 mil QPS.

## Decisão
O servidor DNS com filtragem padrão da edição servidor é o **Blocky** (Apache-2.0). As listas e as regras por grupo vêm do repositório do tenant. A edição Escolar recebe o filtro mais restrito, já aprovado.

## Status
Aceito (decisão do dono, 17/12/2026).

## Consequências
- O Blocky não tem painel web próprio. A gestão é pelo repositório do tenant e pelo painel da Beta (#46), e as métricas vão para Prometheus e Grafana.
- O alcance do filtro Escolar (só alunos ou também professores) continua em aberto.
