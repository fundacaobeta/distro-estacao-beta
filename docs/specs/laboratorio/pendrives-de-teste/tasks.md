# Tarefas — laboratorio/pendrives-de-teste

## Fase 0: viabilidade
- [ ] T1 Construir a imagem raw amd64 de uma candidata no Mac (emulação) e medir o tempo e o tamanho. Resultado: viável ou não, e o tempo.
- [ ] T2 Dar boot UEFI nessa imagem em QEMU x86-64 e chegar ao serviço de teste. Resultado: CA1 (lento, só prova).
- [ ] T3 `[humano]` Responder às perguntas 1 a 5 (hardware do Danilo, capacidade, quem grava, armazenamento, edições).

## Fase 1: pipeline
- [ ] T4 Escrever o pipeline de construção para as três candidatas e a bancada universal, em CI x86 (scripts portáveis em `ci/`).
- [ ] T5 Serviço `beta-bancada.service` em modo pendrive e partição `BETA-RESULTADOS`. Resultado: CA3.
- [ ] T6 Manifesto `beta.pendrive/v1` com assinatura minisign e verificação. Resultado: CA4.
- [ ] T7 Gravador seguro para macOS e Linux, testado com dispositivos simulados. Resultado: CA5.
- [ ] T8 Teste de que o boot não grava no disco interno (disco simulado). Resultado: CA2.

## Fase 2: máquina real
- [ ] T9 `[humano]` Gravar o pendrive universal (64 GB, e o de 32 GB com o subconjunto) e entregá-lo ao Danilo, com etiqueta de versão e hash (#69).
- [ ] T10 `[humano]` Danilo dá boot no hardware dele e devolve os resultados. Resultado: CA6 (pelo menos 2 modelos de hardware quando houver, um com Secure Boot).
- [ ] T11 Comparar os resultados das três candidatas e alimentar a regra de decisão da base (#53).
