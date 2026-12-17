# Guia de quem vai testar: pendrive da bancada Estação Beta

Você vai dar boot numa máquina com este pendrive, escolher uma das seis candidatas no menu, rodar os testes e devolver uma pasta de resultados. **Os discos da máquina não são alterados**: a candidata roda na memória (RAM) e o kernel recusa gravar nos discos internos. Cada candidata roda **direto no hardware** da máquina (não é máquina virtual).

## Antes de começar
- Máquina x86-64 de 64 bits com UEFI (qualquer uma dos últimos 10 anos). **Mínimo 4 GB de RAM**: a raiz da candidata fica na memória. Teste com 4 GB e, se der, com 8 GB, e anote a RAM da máquina.
- A Alma 10 exige CPU x86-64-v2 (praticamente qualquer CPU de 2010 em diante). Se a CPU for mais antiga, a entrada da Alma avisa e o módulo registra `falha`.
- Não precisa ligar virtualização na BIOS: não há máquina virtual.
- Se possível, use um cabo de rede de **laboratório**, separado da rede de produção. A rede só liga se você pedir.
- Ajuste a data e a hora da máquina se estiverem erradas (os resultados levam a data).

## Dar boot pelo pendrive
1. Com a máquina desligada, espete o pendrive numa porta USB.
2. Ligue e aperte repetidamente a tecla do menu de boot: **F12** (Dell, Lenovo), **F9** ou **Esc** (HP), **F8** ou **F12** (Acer, Asus), **F11** ou **F12** (MSI, Gigabyte) ou **Esc/F2** (outros). Escolha a entrada **UEFI** do pendrive (não a que diz "legacy" ou "CSM").
3. Aparece o menu do GRUB com as candidatas gravadas neste pendrive, por exemplo:
   - `Debian 13, Lite [Secure Boot ok]`
   - `Fedora bootc 43, Lite [desligue o Secure Boot]`
   - `AlmaLinux 10 Atomic (x86-64-v2), Lite [desligue o Secure Boot]`
   Escolha uma com as setas e Enter. Sem tecla em 30 segundos, ela escolhe a primeira. **Espere**: a candidata carrega o sistema para a memória (1 a 3 minutos em pendrive USB 2).
4. Aparece o menu da Estação Beta em texto. Escolha uma opção digitando o número.
   - Teclado em ABNT2 (`br`) nas candidatas Debian. Se as teclas estiverem trocadas, digite só números e `SIM`/`LABORATORIO` em maiúsculas.
5. Para testar outra candidata: opção 0 (reiniciar), e escolha outra entrada no menu do GRUB. Os resultados de cada uma ficam em pastas separadas.

## Secure Boot
- **Debian:** usa o carregador assinado do Debian. **Na maioria das máquinas o Secure Boot pode ficar ligado.** Teste primeiro assim: é o que o laboratório quer saber.
- **Fedora e Alma:** o kernel é assinado pela chave da própria distribuição, que o carregador do Debian **não aceita**. Com Secure Boot ligado, a entrada falha com "bad shim signature" ou volta ao menu. Para testá-las, entre na BIOS/UEFI, **desligue o Secure Boot**, teste e **volte a ligá-lo no fim**. Registre no relatório que precisou desligar.
- Se o próprio menu do pendrive não aparecer ("Verification failed", "Security Violation" ou a máquina volta ao menu de boot), o firmware não aceita as chaves da Microsoft usadas pelo Debian. **Anote o modelo e a mensagem** (foto) e desligue o Secure Boot para continuar.
- Em máquinas com Secure Boot em "Setup Mode" ou com chave própria da empresa, o resultado pode ser diferente; anote.

## BitLocker (Windows já instalado na máquina) `não verificado nesta sessão`
- Dar boot por pendrive **sem mudar nada na BIOS** normalmente não pede a chave do BitLocker. **Mudar o Secure Boot ou a ordem de boot pode pedir a chave de recuperação na próxima vez que o Windows iniciar.**
- Antes de mexer no Secure Boot, tenha a **chave de recuperação de 48 dígitos** à mão (conta Microsoft ou setor de TI) ou, num prompt de administrador do Windows, suspenda o BitLocker: `manage-bde -protectors -disable C:`. Reative depois com `manage-bde -protectors -enable C:`.
- O pendrive **nunca** abre, monta para escrita nem tenta decifrar os discos da máquina: o kernel os marca como somente leitura logo no início do boot.

## O que cada opção faz
| Opção | O que faz | Tempo |
|---|---|---|
| 1 | Roda tudo: inventário, medidas da candidata, políticas e rede | cerca de 30 min |
| 2 | Só o inventário de hardware e as medidas da candidata (isolamento dos discos, RAM, boot) | 3 min |
| 3 | Só as políticas do sistema e a rede (pede `SIM`) | 20 min |
| 4 | Shell (linha de comando) | — |
| 5 | Liga a rede por cabo (digite `LABORATORIO`) | 10 s |
| 6 | Mostra o resumo dos resultados | — |
| 0 | Desliga ou reinicia | — |

Os testes de políticas e de rede pedem que você digite `SIM`: eles alteram a candidata **na memória**, não os discos da máquina. Comece pela **opção 2** para conferir que tudo funciona. Ela inclui o teste de que **nenhum disco da máquina ficou gravável nem montado**; se algum aparecer como `FALHA`, **pare e avise antes de continuar**.

Passos que só uma pessoa faz (o módulo os lista como `HUMANO`): conferir tela, teclado e mouse; ver se o cabo de rede recebe IP; anotar o modelo do Wi-Fi e se ele aparece.

## Cancelar
- **Ctrl-C** interrompe o teste em andamento e volta ao menu.
- A opção **0** desliga. Se a tela travar, segure o botão de ligar por 5 segundos. Isso não danifica os discos da máquina. Pode deixar resultados incompletos no pendrive; rode de novo.
- **Espere a mensagem de desligamento antes de tirar o pendrive** (o resultado é gravado ao final de cada módulo, mas não retire durante um teste).

## Devolver os resultados
1. Desligue e espete o pendrive num Windows, macOS ou Linux.
2. Abra o volume **BETA-RES** (a partição de resultados; o outro volume, **BETA-BOOT**, é o do menu de boot e não deve ser mexido) e copie a pasta **`bancada`** inteira (há uma subpasta por candidata testada).
3. Compacte (zip) a pasta `bancada` e envie para quem gravou o pendrive, ou anexe à issue #67 do repositório `fundacaobeta/distro-estacao-beta` (se for público) ou envie pelo canal combinado.
4. Junte uma foto da etiqueta do pendrive e, se houve, as fotos de mensagens de erro de boot ou Secure Boot.

**Privacidade:** os arquivos de resultado não levam nome de máquina, usuário, e-mail, MAC nem número de série. Levam o modelo da CPU, a RAM e o nível x86-64, o que é necessário para comparar. Confira rapidamente a pasta antes de enviar; se achar algum dado pessoal, avise e não envie.

## Se algo der errado
| Sintoma | O que fazer |
|---|---|
| O pendrive não aparece no menu de boot | Tente outra porta USB (de preferência USB 2 ou a traseira) e confira se a máquina é UEFI. Anote o modelo. |
| O menu do GRUB aparece, mas a candidata volta ao menu ou mostra "bad shim signature" | É Fedora ou Alma com Secure Boot ligado. Desligue o Secure Boot (ver acima). |
| A candidata para num texto com "Kernel panic" ou "dracut" | Foto da tela e anote a candidata e o modelo. Tente a mesma em outra porta USB e, se o erro for de memória, numa máquina com 8 GB. |
| "A partição BETA-RES não foi achada" | Os resultados ficam só na memória. Copie o que precisar antes de desligar (opção 4, shell) e avise. |
| Tela preta depois de escolher a candidata | Aguarde 3 minutos (pendrive lento). Se persistir, anote o modelo da placa de vídeo. As candidatas sobem em modo texto, então tela preta de verdade é um achado. |
