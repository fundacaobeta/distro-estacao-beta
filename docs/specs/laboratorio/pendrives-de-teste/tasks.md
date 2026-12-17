# Tarefas — laboratorio/pendrives-de-teste

## Fase 0: viabilidade (refeita para o boot direto, D8)
- [x] T1 Provar em contêiner arm64 as peças do desenho: ESP com os pacotes reais, layout GPT + FAT32, `grub-script-check`, `udevadm verify`, isolamento com `blockdev --setro`, overlay sobre squashfs e a receita do initramfs das três bases (`lab/pendrive/RESULTADOS-DO-MAC.md`).
- [x] T2 Construir as 6 candidatas em x86-64 e medir tamanho e tempo. Resultado: tabela de capacidade real no 8º build do CI (execução 50119154256): debian-lite 0,6 GB, debian-comum 0,9 GB, alma-atomic 1,2 e 1,5 GB, fedora-bootc 1,4 e 1,7 GB; todas cabem nos pendrives de 32 e de 64 GB (spec, seção 4.1).
- [ ] T3 `[humano]` Responder às perguntas 1 a 3 (hardware do Danilo, repositório público, quem grava).

## Fase 1: pipeline
- [x] T4 Pipeline de construção: `boot/gerar-esp.sh`, `imagens/gerar-candidata.sh`, camada `imagens/pendrive/` e `.github/workflows/pendrive.yml` (só `workflow_dispatch`). Escrito e testado nas peças; **não executado em x86**.
- [x] T5 Isolamento dos discos, menu e módulo `11-candidata-nativa` com resultado em `BETA-RES`. Resultado: CA3 (JSONL válido, provado em contêiner).
- [x] T6 Manifesto `beta.pendrive/v2` com validador, gerador do menu GRUB e verificação de assinatura no gravador. Resultado: CA4, CA7.
- [x] T7 Gravador seguro para macOS e Linux, testado com dispositivos simulados e discos virtuais. Resultado: CA5.
- [ ] T8 Teste de que o boot não grava no disco interno em x86 (QEMU com disco simulado, hash antes e depois) no `boot/teste-boot.sh`. Hoje só há a prova em contêiner (CA2 parcial). **Continua aberto** depois do 8º build: o QEMU de lá só tem o pendrive.
- [x] T9 Execução do CI: `esp`, as 6 candidatas e o teste de boot em QEMU (CA1). Provado no 8º build (17/12/2026, repositório público): as 6 chegam a `BETA-PENDRIVE-PRONTO` com `raiz=overlay` (20 a 50 s com KVM), e as 2 Debian com `secureboot=1`.
- [ ] T10 `[humano]` Cerimônia da chave minisign e ativar `PENDRIVE_ASSINAR`.
- [ ] T11 Encadear o shim e o GRUB de cada base RPM para ter Secure Boot nas três (opcional; só se virar critério da decisão da base).

- [x] T16 Imagem de disco de laboratório para pendrive de 8 GB (R12): `lab/pendrive/imagem-8gb.sh`, `boot/teste-boot-imagem.sh`, `testes/imagem-8gb.sh` e o job `imagem-8gb` do `pendrive.yml`. Provado no Mac com o lote real do 8º build (imagem de 7,0 GiB, `BETA-BOOT` 1761 MiB e `BETA-RES` 5405 MiB, `.xz` de 1,56 GB, `.xz` volta byte a byte à imagem) e com o lote de mentira em `testar.sh`. **Não executado em x86**: o job `imagem-8gb` e o boot da imagem final em QEMU esperam a próxima execução do workflow (CA8).
- [ ] T17 Executar o `pendrive.yml` com o job `imagem-8gb` e conferir que o boot da imagem final chega a `BETA-PENDRIVE-PRONTO` com `secureboot=1` (CA8). Quem dispara é o coordenador.
- [ ] T18 `[humano]` Danilo grava a imagem com o Rufus em modo DD (e, se possível, com o balenaEtcher), confere o SHA-256 com `Get-FileHash` e dá boot no Acer A515-54 (#68). Resultado: confirma que o Rufus aceita o `.xz` de 7,0 GiB num pendrive de "8 GB" real e que o Windows mostra o `BETA-RES`.

## Fase 2: máquina real
- [ ] T12 `[humano]` Gravar o pendrive universal (64 GB, e o de 32 GB com o subconjunto) e entregá-lo ao Danilo, com etiqueta de versão e hash (#69).
- [ ] T13 `[humano]` Danilo dá boot no hardware dele, uma candidata por vez, e devolve `BETA-RES/bancada`. Resultado: CA6 (pelo menos 2 modelos de hardware, um com Secure Boot ligado na candidata Debian).
- [ ] T14 Comparar os resultados das três candidatas (tempo de boot, RAM ociosa, firmware faltando, Secure Boot, módulos 01 a 03) e alimentar a regra de decisão da base (#53).
- [ ] T15 `[humano]` Conferir a licença de redistribuição do firmware não livre antes de publicar o release.
