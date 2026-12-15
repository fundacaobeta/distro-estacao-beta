# BETA Control: UEM multiplataforma sobre componentes livres

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #54, #55, #60 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono quer gestão de ponta a ponta no estilo JumpCloud para Windows, macOS, Linux, Android e iOS, com navegador e telemetria, e com o mínimo de desenvolvimento (#54). Nenhum projeto livre cobre os cinco sistemas com multi-tenant real. O Fleet Premium está fora pela regra de custo zero.

## Decisão
O BETA Control é montado sobre componentes livres, com prova de conceito **Fleet Free × OpenUEM** em 50 máquinas, começando pelo Windows atual de Betim. Usa **uma instância por prefeitura** e um painel só de leitura da Fundação. Android via Android Management API ou Headwind Community. Apple via MDM com conta Apple Developer (custo obrigatório aceito). No máximo dois agentes residentes na estação.

## Status
Aceito.

## Consequências
- As funções que no Fleet são Premium vêm de outros componentes livres ou do GitOps.
- A Fundação vira operadora de EMM para Android e de MDM para Apple, o que traz obrigações contratuais.
- osquery (20 MB) e Wazuh (26 MB) foram medidos em #60.
