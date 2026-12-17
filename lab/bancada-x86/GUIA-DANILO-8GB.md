# Guia rápido: testar a Estação Beta no Acer A515-54 com um pendrive de 8 GB

Este guia é para a máquina descrita na #68:
- Acer Aspire A515-54, Core i5-10210U, 8 GB de RAM;
- UEFI com Secure Boot desligado e virtualização ligada;
- SSD NVMe de 256 GB e HD de 1 TB, os dois em modo **RAID** (Intel RST).

O pendrive universal da Beta (`lab/pendrive/`) precisa de 32 GB e ainda não foi construído para x86. Até lá, o teste usa o **Debian 13 oficial**, que é uma das bases candidatas, rodando **direto do pendrive, sem instalar nada**. A instalação no disco é uma etapa separada, no fim, e só acontece com decisão explícita.

## 0. Antes de tudo, no Windows (5 minutos)
1. Abra o PowerShell **como administrador** e rode `manage-bde -status C:`.
   - Se aparecer "Proteção: ativada", o BitLocker está ligado. Anote a **chave de recuperação** (conta Microsoft ou TI) **antes** de mexer na BIOS. Não cole a chave em nenhum lugar público.
2. Rode `Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version` e cole o resultado na #68. Essa linha saiu cortada da primeira vez.
3. Faça backup do que for importante. Este guia não apaga nada, mas a etapa de instalação apaga.

## 1. Gravar o pendrive de 8 GB (no Windows)
1. Baixe o **Debian 13 live com Xfce** e os arquivos de verificação em https://cdimage.debian.org/debian-cd/current-live/amd64/iso-hybrid/:
   - `debian-live-13.*-amd64-xfce.iso`
   - `SHA512SUMS`
   - `SHA512SUMS.sign`
2. Confira o arquivo: rode `Get-FileHash .\debian-live-13*-xfce.iso -Algorithm SHA512` e compare com a linha correspondente do `SHA512SUMS`. Se for diferente, **não use**.
3. Grave com o **Rufus** (https://rufus.ie, GPL-3.0):
   - **Dispositivo:** o pendrive de 8 GB. Confira o tamanho, porque o Rufus apaga o pendrive escolhido.
   - **Esquema:** GPT. **Destino:** UEFI.
   - Se o Rufus perguntar, escolha **modo DD**.

## 2. Dar boot pelo pendrive
1. Desligue o notebook e espete o pendrive.
2. Ligue e aperte **F2** para entrar na BIOS (Insyde).
   - Em **Main**, ligue **F12 Boot Menu**, se estiver desligado.
   - **Não mude** a opção de armazenamento (RAID/Optane ou AHCI). Mudar isso agora pode fazer o Windows não iniciar mais.
   - Salve com **F10**.
3. Ligue de novo apertando **F12** e escolha a entrada **UEFI** do pendrive.
4. No menu do Debian, escolha **Live system**. O Debian sobe na memória, e os discos não são alterados.

## 3. O primeiro teste que importa: os discos aparecem?
No Debian live, abra o Terminal e rode:

```sh
lsblk -o NAME,SIZE,TYPE,MODEL,TRAN
sudo dmesg | grep -iE 'vmd|nvme|ahci|raid' | head -20
```

Fotografe ou copie a saída para a #68.
- Se aparecerem o `nvme0n1` (256 GB) e o `sda` (1 TB), dá para instalar sem mexer na BIOS.
- Se não aparecerem, o modo RAID da Intel está escondendo os discos do Linux. A solução é trocar para AHCI, mas **antes** é preciso preparar o Windows para não quebrar. A TI da Beta manda o passo a passo. Não troque por conta própria.

Também vale anotar:
- se o Wi-Fi conecta (a placa costuma ser Intel e funcionar);
- se o som, a webcam, o touchpad e o brilho da tela funcionam;
- quanto de memória o sistema usa parado: rode `free -m`.

## 4. Rodar a bancada da Beta (opcional, 20 a 40 minutos)
Com rede, no Terminal do live:

```sh
sudo apt-get update && sudo apt-get install -y git python3 python3-yaml
git clone https://github.com/fundacaobeta/distro-estacao-beta.git
cd distro-estacao-beta
sudo sh lab/bancada-x86/preparar.sh
```

O repositório é privado. O `git clone` pede login no GitHub: use seu usuário e um **token** de acesso, não a senha. O `preparar.sh` mostra o que a máquina aceita e quais módulos rodar. Os módulos seguros num live são o `01-inventario`, o `03-rede`, o `07-agente` e o `08-navegador`. Depois:

```sh
sudo sh lab/bancada-x86/coletar-relatorio.sh
```

O comando gera um `.tar.gz` sem dado pessoal. Anexe esse arquivo na #68. O live **não guarda nada** ao desligar, então anexe antes de reiniciar.

## 5. Instalar no disco: só depois de decidir
Instalar apaga o disco escolhido. Antes, o dono da máquina e a Beta precisam decidir:
- **onde instalar:** no HD de 1 TB inteiro, no SSD inteiro ou ao lado do Windows (dual boot);
- **se o Windows fica:** se a máquina é de trabalho, a TI do órgão precisa autorizar;
- **o que instalar:** hoje é o Debian 13 com as políticas da Beta aplicadas por `estacao/politicas/instalar.sh`. A imagem própria da Estação Beta ainda não existe para x86.

Responda essas três perguntas na #68 antes de rodar o instalador.
