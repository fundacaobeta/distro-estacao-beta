# Tarefas — laboratorio/pendrives-de-teste

## Fase 0: viabilidade (refeita para o boot direto, D8)
- [x] T1 Provar em contêiner arm64 as peças do desenho: ESP com os pacotes reais, layout GPT + FAT32, `grub-script-check`, `udevadm verify`, isolamento com `blockdev --setro`, overlay sobre squashfs e a receita do initramfs das três bases (`lab/pendrive/RESULTADOS-DO-MAC.md`).
- [ ] T2 Construir as 6 candidatas em x86-64 e medir tamanho e tempo (CI público ou `construir-local.sh`). Resultado: tabela de capacidade real.
- [ ] T3 `[humano]` Responder às perguntas 1 a 3 (hardware do Danilo, repositório público, quem grava).

## Fase 1: pipeline
- [x] T4 Pipeline de construção: `boot/gerar-esp.sh`, `imagens/gerar-candidata.sh`, camada `imagens/pendrive/` e `.github/workflows/pendrive.yml` (só `workflow_dispatch`). Escrito e testado nas peças; **não executado em x86**.
- [x] T5 Isolamento dos discos, menu e módulo `11-candidata-nativa` com resultado em `BETA-RES`. Resultado: CA3 (JSONL válido, provado em contêiner).
- [x] T6 Manifesto `beta.pendrive/v2` com validador, gerador do menu GRUB e verificação de assinatura no gravador. Resultado: CA4, CA7.
- [x] T7 Gravador seguro para macOS e Linux, testado com dispositivos simulados e discos virtuais. Resultado: CA5.
- [ ] T8 Teste de que o boot não grava no disco interno em x86 (QEMU com disco simulado, hash antes e depois) no `boot/teste-boot.sh`. Hoje só há a prova em contêiner (CA2 parcial).
- [ ] T9 Primeira execução do CI: `esp`, as 6 candidatas e o teste de boot em QEMU (CA1). Depende de o repositório ficar público (#67).
- [ ] T10 `[humano]` Cerimônia da chave minisign e ativar `PENDRIVE_ASSINAR`.
- [ ] T11 Encadear o shim e o GRUB de cada base RPM para ter Secure Boot nas três (opcional; só se virar critério da decisão da base).

## Fase 2: máquina real
- [ ] T12 `[humano]` Gravar o pendrive universal (64 GB, e o de 32 GB com o subconjunto) e entregá-lo ao Danilo, com etiqueta de versão e hash (#69).
- [ ] T13 `[humano]` Danilo dá boot no hardware dele, uma candidata por vez, e devolve `BETA-RES/bancada`. Resultado: CA6 (pelo menos 2 modelos de hardware, um com Secure Boot ligado na candidata Debian).
- [ ] T14 Comparar os resultados das três candidatas (tempo de boot, RAM ociosa, firmware faltando, Secure Boot, módulos 01 a 03) e alimentar a regra de decisão da base (#53).
- [ ] T15 `[humano]` Conferir a licença de redistribuição do firmware não livre antes de publicar o release.
