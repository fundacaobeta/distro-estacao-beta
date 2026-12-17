# Guia rápido: testar a Estação Beta no Acer A515-54 com um pendrive de 8 GB

Este guia é para a máquina descrita na #68:
- Acer Aspire A515-54, Core i5-10210U, 8 GB de RAM;
- UEFI com Secure Boot desligado e virtualização ligada;
- SSD NVMe de 256 GB e HD de 1 TB, os dois em modo **RAID** (Intel RST).

O pendrive universal da Beta (`lab/pendrive/`) precisa de 32 GB. Para o pendrive de 8 GB há duas opções, na seção 1:
- **A (recomendada):** uma **imagem de laboratório da Beta** com o Debian Lite e o Debian Comum. Ela já traz o menu e a pasta de resultados.
- **B:** o **Debian 13 oficial** (live), como antes.

Em nenhuma das duas o teste instala nada nem altera os discos da máquina. A instalação no disco é uma etapa separada, no fim, e só acontece com decisão explícita.

## 0. Antes de tudo, no Windows (5 minutos)
1. Abra o PowerShell **como administrador** e rode `manage-bde -status C:`.
   - Se aparecer "Proteção: ativada", o BitLocker está ligado. Anote a **chave de recuperação** (conta Microsoft ou TI) **antes** de mexer na BIOS. Não cole a chave em nenhum lugar público.
2. Rode `Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version` e cole o resultado na #68. Essa linha saiu cortada da primeira vez.
3. Faça backup do que for importante. Este guia não apaga nada, mas a etapa de instalação apaga.

## 1. Gravar o pendrive de 8 GB (no Windows)
Escolha **uma** das opções. O Rufus apaga tudo o que estiver no pendrive escolhido, então confira o tamanho dele antes de gravar.

### Opção A: imagem de laboratório da Beta (Debian Lite e Debian Comum)
Esta imagem é **só para teste de laboratório e não tem assinatura** (a chave da Fundação ainda não foi criada). Ela não é o produto. Use-a só com o arquivo e o código de conferência que a Beta enviou a você.

O que ela contém:
- um menu de boot com **Debian Lite** e **Debian Comum** (a primeira entrada, o Debian Lite, é a escolhida sozinha depois de 30 segundos);
- o volume **BETA-BOOT** (o menu e os sistemas; não mexa nele);
- o volume **BETA-RES** (o espaço que sobra, cerca de 5 GB, onde ficam os resultados dos testes).

Passos:
1. Baixe os dois arquivos que a Beta indicou (o release ainda é rascunho, e só quem tem acesso ao repositório o enxerga, então o link vem de quem coordena a Beta):
   - `beta-pendrive-8gb-debian-LAB-sem-assinatura.img.xz` (cerca de 1,5 GB);
   - `beta-pendrive-8gb-debian-LAB-sem-assinatura.img.xz.sha256`.
2. Confira o SHA-256 no PowerShell, na pasta onde baixou:
   ```powershell
   $h = (Get-FileHash .\beta-pendrive-8gb-debian-LAB-sem-assinatura.img.xz -Algorithm SHA256).Hash
   $e = (Get-Content .\beta-pendrive-8gb-debian-LAB-sem-assinatura.img.xz.sha256).Split(' ')[0]
   if ($h -eq $e) { 'IGUAL: pode gravar' } else { 'DIFERENTE: nao use este arquivo' }
   ```
   Confira também se o valor de `$e` é o mesmo que a Beta enviou por outro canal (por exemplo, na #68). Se aparecer `DIFERENTE`, **não use**: baixe de novo.
3. Abra o **Rufus** (https://rufus.ie, GPL-3.0, versão atual) e grave:
   - **Dispositivo:** o pendrive de 8 GB.
   - **Seleção de boot:** clique em **SELECIONAR** e escolha o arquivo `.img.xz`. Não precisa descompactar: o Rufus lê o `.xz`.
   - Os campos de esquema e sistema de arquivos ficam em branco ou travados. Isso é normal numa imagem de disco.
   - Clique em **INICIAR**. Se o Rufus perguntar o modo, escolha **modo DD** (gravar como imagem de disco).
   - Se o Rufus disser que a imagem é maior que o pendrive, o seu pendrive tem menos de 7,0 GiB úteis. Use outro pendrive ou a opção B.
   - Espere o fim. A gravação leva alguns minutos.
4. Alternativa ao Rufus: o **balenaEtcher** (https://etcher.balena.io) também grava `.img.xz` (*Flash from file*). A Beta testou a imagem em QEMU, e não testou nem o Rufus nem o Etcher.
5. Depois de gravar, o Windows pode oferecer **formatar** uma unidade do pendrive. Clique em **Cancelar** sempre. Formatar apaga a imagem.

### Opção B: Debian 13 live oficial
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
4. O que aparece depende da opção da seção 1:
   - **Opção A:** o menu da Beta lista `Debian 13, Lite [Secure Boot ok]` e `Debian 13, Comum [Secure Boot ok]`. Escolha com as setas e Enter (sem tecla em 30 segundos, o Lite entra sozinho) e **espere de 1 a 3 minutos**: o sistema sobe para a memória. Depois aparece o menu de texto da Estação Beta. Comece pela **opção 2** (inventário e medidas, 3 minutos); ela confere que nenhum disco da máquina ficou gravável nem montado. Se aparecer `FALHA` nessa conferência, pare e avise. Para testar o outro sistema, use a opção 0 (reiniciar) e escolha a outra entrada. As seções 3 e 4 abaixo valem para a opção B; na opção A, o menu de texto já roda a bancada.
   - **Opção B:** no menu do Debian, escolha **Live system**.
   Nas duas, o sistema sobe na memória, **nenhum disco interno é tocado** (o kernel os marca como somente leitura) e, ao desligar, nada fica guardado nele.

### Onde ficam os resultados (opção A)
Os resultados dos testes ficam no volume **BETA-RES** do próprio pendrive, na pasta `bancada`, com uma subpasta por candidata testada. Para devolvê-los, desligue pelo menu (opção 0), espere a mensagem de desligamento e espete o pendrive no Windows. Abra o volume **BETA-RES** no Explorador de Arquivos, copie a pasta `bancada` inteira, compacte e anexe na #68. Não há nome de máquina, usuário nem MAC nos arquivos. Não mexa no BETA-BOOT. Detalhes e a lista de erros comuns: `lab/pendrive/GUIA-DANILO.md`.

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

O repositório é público desde 17/12/2026, então o `git clone` não pede login. O `preparar.sh` mostra o que a máquina aceita e quais módulos rodar. Os módulos seguros num live são o `01-inventario`, o `03-rede`, o `07-agente` e o `08-navegador`. Depois:

```sh
sudo sh lab/bancada-x86/coletar-relatorio.sh
```

O comando gera um `.tar.gz` sem dado pessoal. Anexe esse arquivo na #68. O live **não guarda nada** ao desligar, então anexe antes de reiniciar.

## 5. Instalar no disco: só depois de decidir
Instalar altera o disco escolhido. Antes, o dono da máquina e a Beta precisam decidir:
- **onde instalar:** no HD de 1 TB inteiro, no SSD inteiro ou ao lado do Windows (dual boot);
- **se o Windows fica:** se a máquina é de trabalho, a TI do órgão precisa autorizar;
- **o que instalar:** hoje é o Debian 13 oficial, com a camada comum e as políticas da Beta aplicadas por `lab/bancada-x86/instalar-debian/aplicar-beta.sh`. A imagem própria da Estação Beta ainda não existe para x86.

Responda essas três perguntas na #68 antes de rodar o instalador. Os passos abaixo valem depois da resposta.

### 5.1 Preparar (no Windows, antes de qualquer coisa)
1. Confirme que a chave de recuperação do BitLocker está guardada (seção 0). Mexer em partição ou na BIOS pode fazer o Windows pedir essa chave.
2. Faça backup do que importa em outro lugar.
3. Desligue a inicialização rápida: PowerShell como administrador, `powercfg /h off`. Com ela ligada, o Windows deixa o disco "meio desligado" e o Linux pode corromper a partição.
4. **Só se for dividir o disco do Windows:** em *Gerenciamento de Disco*, clique com o botão direito na partição do Windows e escolha *Reduzir Volume*. Deixe pelo menos 60 GB livres, sem criar partição nova nesse espaço. Não use o instalador do Debian para reduzir uma partição com BitLocker ligado.

### 5.2 O pendrive de 8 GB e o instalador oficial
Para instalar, use o pendrive da **opção B** da seção 1 (Debian 13 live Xfce). A imagem da opção A não traz instalador. O live traz o instalador **Calamares**: na área de trabalho do live há o atalho *Install Debian*. Se ele não aparecer, grave o **netinst** (`debian-13.*-amd64-netinst.iso`, cerca de 700 MB, mesma conferência de SHA512 da seção 1). O netinst precisa de rede (cabo ou Wi-Fi sem firmware proprietário) durante a instalação.

Dê o boot como na seção 2 e **não instale ainda**: faça primeiro a seção 3 (os discos aparecem?).

### 5.3 O cuidado com RAID (Intel RST)
- **Os discos aparecem na seção 3** (`nvme0n1` e `sda` no `lsblk`): siga para 5.4. Não mexa na BIOS.
- **Os discos não aparecem:** o modo RAID da Intel está escondendo o NVMe e o HD. **Não instale e não troque a BIOS por conta própria.** A troca para AHCI é uma opção, e tem risco:
  - sem preparo, o Windows deixa de iniciar (tela azul `INACCESSIBLE_BOOT_DEVICE`), porque ele só carregou o driver do modo RAID;
  - o preparo manda o Windows iniciar uma vez em modo de segurança (`bcdedit /set {current} safeboot minimal`), troca para AHCI na BIOS, deixa o Windows subir em modo de segurança e então remove a marca (`bcdedit /deletevalue {current} safeboot`). Quem faz é a TI da Beta ou do órgão, com a chave do BitLocker à mão, porque mudar o modo pode fazer o Windows pedir essa chave;
  - se existir um volume RAID de verdade (dois discos juntos, ou cache Intel Optane), a troca **desfaz o acesso** ao volume. A seção 3 mostra se há (um único dispositivo `md` ou o volume aparece como um disco só);
  - algumas BIOS Insyde da Acer escondem a opção AHCI. Nesse caso a instalação ao lado do Windows fica inviável, e a alternativa é só rodar do pendrive (seção 2).
  Cole na #68 a saída da seção 3 e espere a orientação da TI.

### 5.4 Particionamento seguro
Identifique cada disco pelo **tamanho** (256 GB é o NVMe, 1 TB é o HD) antes de escolher qualquer coisa. No live, `lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL` mostra isso; partições `ntfs` e `BitLocker` são do Windows.

No Calamares, escolha o particionamento **manual** (*Manual partitioning*). Nunca use *Apagar disco* em um disco que tenha Windows.

| Cenário | O que fazer |
|---|---|
| Debian no HD de 1 TB, Windows fica no NVMe | Selecione o HD (`sda`). Crie tabela GPT **só se o HD estiver vazio e a decisão for apagá-lo**. Partições: `/` ext4 com 60 GB ou mais, `/home` ext4 com o resto, swap de 4 GB. |
| Ao lado do Windows (dual boot) | Use o espaço livre criado em 5.1. Crie `/` ext4 (60 GB ou mais) e swap (4 GB) nele. Não toque nas partições `ntfs`, na *Recovery* nem na `EFI`. |
| EFI | **Reaproveite** a partição EFI existente (FAT32, em geral de 100 a 500 MB): ponto de montagem `/boot/efi`, **sem marcar "Formatar"**. Formatá-la apaga o menu de boot do Windows. |

Antes de clicar em *Instalar*, a tela final do Calamares lista o que será formatado. **Fotografe essa tela.** Formatação só deve aparecer nas partições novas do Debian. Se aparecer qualquer partição `ntfs` ou a EFI, volte e corrija.

Durante a instalação:
- crie o primeiro usuário (por exemplo, o do próprio Danilo). Esse será o usuário comum da Estação; **não** use o mesmo nome para a TI;
- se o Calamares oferecer criptografar o disco, deixe desligado nesta etapa (a política de criptografia da Beta ainda não foi decidida);
- o carregador de boot (GRUB) vai para a EFI existente. Depois da instalação, o menu de boot deve mostrar o Debian e o *Windows Boot Manager*. Se o Windows sumir do menu, aperte F12 no boot e escolha *Windows Boot Manager* (ele continua lá), e avise na #68.

### 5.5 Aplicar as políticas da Beta
Reinicie, tire o pendrive, entre no Debian instalado e conecte à rede. No Terminal:

```sh
sudo apt-get update && sudo apt-get install -y git python3
git clone https://github.com/fundacaobeta/distro-estacao-beta.git
cd distro-estacao-beta
sudo bash lab/bancada-x86/instalar-debian/aplicar-beta.sh --edicao lite
```

O repositório é público: o `git clone` não pede login nem token.

O script pede a palavra `sim` antes de cada passo que pode prender a pessoa fora da máquina:
1. instalar pacotes e gravar as políticas (Chromium, USBGuard, fapolicyd e as demais);
2. criar o usuário da TI `ti-beta` (você define a senha na hora; guarde no cofre da TI e **não** a anexe em lugar nenhum);
3. ligar o **USBGuard**. Teclado e mouse USB passam; câmera, Bluetooth e Wi-Fi USB internos podem ser bloqueados. O teclado e o touchpad do notebook não passam pelo USB. Se um teclado ou mouse USB parar de funcionar, não responda `sim` à pergunta seguinte: o USBGuard se desliga sozinho em 10 minutos e libera os dispositivos.

O fapolicyd fica em **modo permissivo** (só registra, não nega). O sudo fica só com o grupo `beta-ti`. O script **não** tira o sudo do primeiro usuário na primeira rodada.

Depois:
1. reinicie e rode `sudo bash lab/bancada-x86/instalar-debian/aplicar-beta.sh --so-verificar`;
2. entre como `ti-beta`, abra o Terminal e rode `sudo -v`. Só depois disso, se a TI quiser, rode de novo com `--remover-sudo <usuario-comum>` para o usuário comum perder o sudo;
3. use o Chromium. Em `/home` e `/tmp`, nenhum programa executa (isso é proposital);
4. depois de alguns dias, `sudo journalctl -u fapolicyd | grep dec=deny` mostra o que seria negado. Só com essa lista limpa, rode `--endurecer-fapolicyd`.

**Desfazer:** `sudo bash lab/bancada-x86/instalar-debian/aplicar-beta.sh --desfazer`. Ele restaura os arquivos trocados, remove os arquivos novos, a conta da TI e os pacotes que ele instalou, e devolve o sudo de quem o perdeu. O registro de tudo que mudou fica em `/var/lib/beta-instalacao/registro.log`. Reinicie depois. Dependências que o apt trouxe ficam; `sudo apt autoremove --purge` as remove, depois de você ler a lista (ela pode incluir pacotes que já estavam sobrando antes). O `--desfazer` **não** desfaz a instalação do Debian nem o particionamento.

### 5.6 O que fotografar ou anexar na #68
- a tela de revisão do Calamares antes de *Instalar* (5.4);
- a saída de `lsblk -o NAME,SIZE,TYPE,FSTYPE,MODEL` no live (seção 3) e, depois de instalar, no Debian;
- a tela do menu de boot (Debian e Windows aparecem?) e se o Windows iniciou;
- a saída completa do `aplicar-beta.sh` (a lista de `ok` e `FALHA` do verificador) e a do `--so-verificar` depois de reiniciar;
- `free -m` com o Xfce parado por 5 minutos, logo após o login;
- `sudo cat /var/lib/beta-instalacao/registro.log`;
- o que funcionou ou não: Wi-Fi, som, webcam, touchpad, brilho, mouse e teclado USB com o USBGuard ligado.

**Não anexe:** a chave do BitLocker, a senha da TI, nenhuma outra senha, nem o número de série da máquina.
