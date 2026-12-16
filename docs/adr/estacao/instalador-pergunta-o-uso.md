# O instalador pergunta o uso da máquina e aplica um perfil

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #22, #10 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono decidiu: "o instalador vai perguntar qual o uso da máquina e instalar o que for necessário" (#22).

## Decisão
O instalador sugere a edição pelo hardware e pergunta o **uso**, escolhendo num **catálogo de perfis do núcleo** (`config/nucleo/perfis.yaml`), que cobre prefeitura, estado e União: 39 perfis em 10 famílias (por exemplo administrativo, atendimento ao cidadão, engenharia e CAD, geoprocessamento, hospital assistencial, imagem/PACS, escola, audiovisual, maker, videomonitoramento, legislativo, TI e quiosque) e 27 módulos que se somam ao perfil (token ICP, impressora de etiqueta, mesa digitalizadora, plotter, DICOM, sessão efêmera e outros). A prefeitura pode criar perfis próprios, sem afrouxar as travas. Cada uso corresponde a um **perfil**, que é um conjunto de pacotes, políticas e configurações do repositório do tenant. O perfil **não é uma imagem**. Quem responde é a TI ou o pré-cadastro pelo número de série, nunca o servidor público. Trocar o perfil depois é ação do BETA Control, sem reinstalar.

## Status
Aceito.

## Consequências
- O contrato do perfil (nome, pacotes, políticas, herança) é definido em `estacao/instalador-e-provisionamento`.
- Instalar pela pergunta ou pelo pré-cadastro tem que produzir a mesma configuração (mesmo hash).
- O catálogo começou com 6 usos e foi ampliado a pedido do dono para cobrir as três esferas (CAD, hospital e outros).
