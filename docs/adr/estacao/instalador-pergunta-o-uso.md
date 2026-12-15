# O instalador pergunta o uso da máquina e aplica um perfil

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #22, #10 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono decidiu: "o instalador vai perguntar qual o uso da máquina e instalar o que for necessário" (#22).

## Decisão
O instalador sugere a edição pelo hardware e pergunta o **uso**: Administrativo, Portaria e atendimento, Arte e craft, Escola, Saúde ou Quiosque. Cada uso corresponde a um **perfil**, que é um conjunto de pacotes, políticas e configurações do repositório do tenant. O perfil **não é uma imagem**. Quem responde é a TI ou o pré-cadastro pelo número de série, nunca o servidor público. Trocar o perfil depois é ação do BETA Control, sem reinstalar.

## Status
Aceito.

## Consequências
- O contrato do perfil (nome, pacotes, políticas, herança) é definido em `estacao/instalador-e-provisionamento`.
- Instalar pela pergunta ou pelo pré-cadastro tem que produzir a mesma configuração (mesmo hash).
