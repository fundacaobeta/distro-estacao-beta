# Spec laboratorio/pendrives-de-teste — Pendrive universal de teste

## 1. Contexto
O Danilo executará na máquina dele os testes que o Mac não prova (ver `laboratorio/bancada-x86`). Ele fará isso dando boot por **um pendrive universal, sem sistema live** (decisão D8, 17/12/2026) (o dono tem pendrives de 32 GB e de 64 GB). O hardware da máquina dele **não é conhecido**. A Beta não consegue entregar o objeto físico. Ela entrega a imagem, o manifesto assinado e o gravador, e uma pessoa grava os pendrives ([laboratorio/pendrives-de-teste-bootaveis](../../../adr/laboratorio/pendrives-de-teste-bootaveis.md)). Origem: #53 e #64.

## 2. Objetivo
Qualquer pessoa com uma máquina x86-64 e um pendrive grava uma imagem da Beta, dá boot sem tocar nos discos internos e devolve resultados comparáveis entre as distros.

## 3. Requisitos
- **R1. Um pendrive universal, boot direto.** Um menu UEFI único dá boot direto em cada candidata (Debian 13, Fedora bootc e AlmaLinux 10 Atomic x86-64-v2), nas edições **Lite e Comum**. Não há sistema live separado. O pendrive de 64 GB leva todas, e o de 32 GB leva as que couberem (Lite primeiro).
- **R2. Boot UEFI x86-64.** Funciona com Secure Boot ligado na base Debian (shim e GRUB assinados do Debian). Fedora e Alma pedem Secure Boot desligado; o menu e o guia dizem isso. Encadear o shim de cada base é um passo posterior.
- **R3. Sem tocar nos discos internos.** O boot e os testes não montam, ativam nem gravam nos discos da máquina de teste: a raiz fica na RAM (overlay sobre um squashfs do pendrive), o kernel marca todo disco que não é o pendrive como somente leitura, nenhuma partição é montada por tipo GPT, o `fstab` é vazio e não há swap em disco. A instalação em disco é uma opção separada e exige confirmação explícita de quem opera.
- **R4. Testes automáticos dentro da candidata.** A bancada (`lab/bancada-x86`) roda **dentro** de cada candidata, no hardware real da máquina. O menu roda os módulos aplicáveis e o módulo `11-candidata-nativa`, que confere o isolamento e mede boot e RAM. O operador pode cancelar.
- **R5. Resultados no próprio pendrive.** Os resultados em JSONL (`beta.bancada/v1`) são gravados na partição `BETA-RES` (FAT32), legível em Windows, macOS e Linux.
- **R6. Integridade e origem.** Cada arquivo (ESP, kernel, initramfs e raiz de cada candidata) tem sha256 num manifesto `beta.pendrive/v2` assinado com minisign (`gestao/assinatura-minisign-e-segredos-age`). O esquema `v1` (live e imagens qcow2) foi substituído.
- **R7. Gravador seguro.** O gravador grava só em dispositivo USB removível, recusa o disco do sistema, exige digitar o identificador do dispositivo, mostra o tamanho, verifica o conteúdo depois de gravar e funciona em macOS e Linux.
- **R8. Rastreabilidade.** Uma etiqueta legível no pendrive informa versão, candidatas gravadas, data e hash curto.
- **R9. Sem dados pessoais e sem segredos.** Não há credencial no pendrive. O menu roda como root no console da candidata, que vive na RAM.
- **R10. Atualização testável.** `bootc upgrade` e `rollback` não rodam no pendrive (a raiz é live, sem disco). Ficam com o módulo `05-imagens-bootc` da bancada, numa máquina com disco.
- **R11. Firmware não livre só no laboratório.** As imagens do pendrive levam firmware e microcódigo não livres; o manifesto marca `firmware_nao_livre`. A imagem de produto não os leva.
- **R12. Imagem de disco de laboratório para pendrive de 8 GB.** Para o testador que usa Windows, o CI gera uma imagem pronta (`beta-pendrive-8gb-debian-LAB-sem-assinatura.img.xz`, com `.sha256`), gravada com o Rufus em modo DD ou com o balenaEtcher. Ela sai do próprio gravador (`--alvo-arquivo`, modo laboratório, `--sem-assinatura`), com cerca de 7,0 GiB (os pendrives de "8 GB" rendem de 7,2 a 7,5 GiB), só com `debian-lite` e `debian-comum`, entrada padrão `debian-lite`, e `BETA-RES` com o espaço que sobra. O manifesto não tem assinatura: o nome do arquivo, as notas do release e o guia dizem isso, a imagem só vai para release **rascunho** e nunca é produto. O gravador oficial continua recusando manifesto sem assinatura.

## 4. Critérios de aceite
- **CA1 (R1, R2).** Cada candidata dá boot UEFI em QEMU x86-64 (OVMF; Secure Boot na Debian) a partir de um pendrive virtual gravado pelo gravador, e chega à marca `BETA-PENDRIVE-PRONTO` com a raiz em `overlay`. `[CI x86]`
- **CA2 (R3).** Com um disco interno simulado, nada é gravado nele durante o boot e os testes (hash do disco antes e depois). Provado em contêiner com `blockdev --setro`; em x86 pelo CI e em máquina real `[humano]`.
- **CA3 (R5).** Os resultados aparecem em `BETA-RES` e passam no validador do esquema.
- **CA4 (R6).** O gravador recusa um arquivo com hash ou assinatura inválidos e um manifesto fora do esquema `v2`.
- **CA5 (R7).** O gravador recusa o disco do sistema e qualquer disco não removível (teste com dispositivos simulados), exige o identificador e verifica após gravar.
- **CA6 (R1, R2).** Em máquina real `[humano]`: boot por pendrive em pelo menos 2 modelos de hardware, um com Secure Boot ligado, com a candidata Debian.
- **CA7 (R3).** O menu GRUB passa em `grub-script-check`, a regra udev em `udevadm verify`, e os argumentos de kernel de isolamento são exigidos pelo validador do manifesto.
- **CA8 (R12).** `imagem-8gb.sh` gera a imagem em arquivo (GPT com `BETA-BOOT` e `BETA-RES`, 7,0 GiB, só as duas candidatas Debian, menu com `debian-lite` como padrão), o `.xz` volta byte a byte à imagem gravada, o `.sha256` confere, e a imagem final descomprimida dá boot em QEMU com Secure Boot até a marca `BETA-PENDRIVE-PRONTO` na entrada padrão. `[CI x86]` (o job `imagem-8gb`). Rufus e balenaEtcher em Windows real: `[humano]`.

## 4.1 O que o 8º build do CI provou (17/12/2026)
Execução 50119154256 (commit `1bf47eef`), release rascunho `pendrive-2026.12.17-8`, todos os jobs verdes:
- **CA1 em x86:** as 6 candidatas deram boot UEFI no QEMU, a partir de um pendrive virtual gravado pelo gravador, e chegaram a `BETA-PENDRIVE-PRONTO` com `raiz=overlay` (debian-lite em 20 s, debian-comum em 25 s, fedora-bootc e alma-atomic em 40 a 50 s, com KVM).
- **Secure Boot:** `debian-lite` e `debian-comum` deram boot com `secureboot=1` (OVMF com as chaves da Microsoft, shim e GRUB assinados do Debian). As quatro candidatas RPM deram boot com `secureboot=0`, como previsto em R2.
- **Capacidade medida** (kernel + initramfs + raiz, comprimidos): debian-lite 0,6 GB; debian-comum 0,9 GB; alma-atomic-lite 1,2 GB; alma-atomic-comum 1,5 GB; fedora-bootc-lite 1,4 GB; fedora-bootc-comum 1,7 GB. ESP de 8 MB e reserva mínima de `BETA-RES` de 1,1 GB. Os pendrives de 32 GB e de 64 GB levam as 6 (`BETA-BOOT` de 7,7 GB; `BETA-RES` de 22,3 GB e de 52,3 GB). Todos os arquivos ficaram abaixo de 2 GiB, então não houve partes `.parte-NNN`.
- **Manifesto sem assinatura**, porque a cerimônia da chave (T10) ainda não aconteceu. O gravador oficial o recusa, como deve.
- **Ainda não provado:** CA2 em x86 (hash de um disco interno simulado antes e depois do boot), CA6 (máquina real), e o boot das entradas RPM com Secure Boot ligado (não é esperado que funcione).

## 5. Fora de escopo
- Gravar os pendrives físicos e entregá-los `[humano]`.
- Subir as candidatas em VM (desenho anterior, movido para `lab/pendrive/obsoleto/`).
- Instalar em disco como parte do teste padrão.
- Secure Boot com chave própria.
- Distribuir a imagem de 8 GB como produto, assiná-la ou publicá-la em release público (R12).

## 6. Dependências
- `laboratorio/bancada-x86`: os módulos que o pendrive executa.
- `estacao/base-e-build`: as imagens candidatas (código em `estacao/imagens/`).
- `gestao/configuracao-como-codigo`: assinatura do manifesto.

## 7. Perguntas em aberto
Respondidas pelo dono em 16/12/2026: pendrive **universal** de 32 e de 64 GB, **edições Lite e Comum**, universal **no primeiro lote**, e o armazenamento será resolvido testando o plano do GitHub.
1. **Hardware do Danilo:** desconhecido. Um comando de captura em PowerShell vai descobrir (#68).
2. **Repositório público:** o plano **free** não comporta as imagens em repositório privado. Tornar o repositório público expõe issues e documentos e exige confirmação do dono (#67).
3. **Quem grava o pendrive** e quando (#69).
