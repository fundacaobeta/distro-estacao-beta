# Aceitar o Wazuh 5.x com o motor em AGPL-3.0

- **Domínio:** seguranca
- **Data:** 2026-12-17
- **Status:** Aceito
- **Fontes:** issues #41, #48 e #81; `pesquisa/componentes/licencas.yaml`

## Contexto
O Wazuh v5.0.0, de 15/12/2026, passou o motor para AGPL-3.0, com bibliotecas em GPL-2.0 ou AGPL-3.0. Antes ele era GPL-2.0. A AGPL obriga a publicar o fonte de uma versão modificada oferecida por rede.

## Decisão
A Beta adota o **Wazuh 5.x**. Toda modificação própria é publicada como contribuição upstream ou num fork público.

## Status
Aceito (decisão do dono, 17/12/2026).

## Consequências
- A operação gerenciada pode oferecer o Wazuh por rede sem risco, desde que não haja patch fechado.
- O Wazuh entra na lista de componentes com mudança recente de licença, que o risco #48 acompanha.
