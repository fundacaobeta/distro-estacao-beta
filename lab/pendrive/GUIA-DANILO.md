# Guia de quem vai testar: pendrive da bancada Estação Beta

Você vai dar boot numa máquina com este pendrive, rodar os testes e devolver uma pasta de resultados. **Os discos da máquina não são alterados**: o sistema do pendrive roda na memória e o kernel recusa gravar nos discos internos.

## Antes de começar
- Máquina x86-64 de 64 bits com UEFI (qualquer uma dos últimos 10 anos). **Mínimo 4 GB de RAM** (8 GB ou mais para testar as candidatas com 4 GB de memória).
- Ligue **Intel VT-x ou AMD-V (SVM)** na BIOS/UEFI. Sem isso, o inventário e as políticas rodam, mas as candidatas são **puladas**.
- Se possível, use um cabo de rede de **laboratório**, separado da rede de produção. A rede só liga se você pedir.
- Ajuste a data e a hora da máquina se estiverem erradas (os resultados levam a data).

## Dar boot pelo pendrive
1. Com a máquina desligada, espete o pendrive numa porta USB.
2. Ligue e aperte repetidamente a tecla do menu de boot: **F12** (Dell, Lenovo), **F9** ou **Esc** (HP), **F8** ou **F12** (Acer, Asus), **F11** ou **F12** (MSI, Gigabyte) ou **Esc/F2** (outros). Escolha a entrada **UEFI** do pendrive (não a que diz "legacy" ou "CSM").
3. Aparece o menu do GRUB e depois o menu da Estação Beta em texto. Escolha uma opção digitando o número.
   - Teclado em ABNT2 (`br`). Se as teclas estiverem trocadas, digite só números e `SIM`/`LABORATORIO` em maiúsculas.

## Secure Boot
- O pendrive usa o carregador assinado do Debian. **Na maioria das máquinas o Secure Boot pode ficar ligado.** Teste primeiro assim: é o que o laboratório quer saber.
- Se aparecer "Verification failed", "Security Violation" ou a máquina volta ao menu sem iniciar, o firmware não aceita as chaves da Microsoft usadas pelo Debian. **Anote o modelo e a mensagem** (foto). Depois, se precisar continuar: entre na BIOS/UEFI, **desligue o Secure Boot**, refaça o teste e **volte a ligá-lo no fim**. Registre no relatório que precisou desligar.
- Em máquinas com Secure Boot em "Setup Mode" ou com chave própria da empresa, o resultado pode ser diferente; anote.

## BitLocker (Windows já instalado na máquina) `não verificado nesta sessão`
- Dar boot por pendrive **sem mudar nada na BIOS** normalmente não pede a chave do BitLocker. **Mudar o Secure Boot ou a ordem de boot pode pedir a chave de recuperação na próxima vez que o Windows iniciar.**
- Antes de mexer no Secure Boot, tenha a **chave de recuperação de 48 dígitos** à mão (conta Microsoft ou setor de TI) ou, num prompt de administrador do Windows, suspenda o BitLocker: `manage-bde -protectors -disable C:`. Reative depois com `manage-bde -protectors -enable C:`.
- O pendrive **nunca** abre, monta para escrita nem tenta decifrar os discos da máquina.

## O que cada opção faz
| Opção | O que faz | Tempo |
|---|---|---|
| 1 | Roda tudo: inventário, políticas, rede e as candidatas | cerca de 1 hora ou mais |
| 2 | Só o inventário de hardware | 2 min |
| 3 | Só uma candidata (Debian, Fedora bootc, Alma; Lite ou Comum) com 2 GB e 4 GB | 10 a 30 min |
| 4 | Shell (linha de comando) | — |
| 5 | Liga a rede por cabo (digite `LABORATORIO`) | 10 s |
| 6 | Mostra o resumo dos resultados | — |
| 0 | Desliga ou reinicia | — |

Os testes de políticas e de rede (opção 1) pedem que você digite `SIM`: eles alteram o sistema **do pendrive na memória**, não os discos da máquina. Comece pela **opção 2** para conferir que tudo funciona.

## Cancelar
- **Ctrl-C** interrompe o teste em andamento e volta ao menu.
- A opção **0** desliga. Se a tela travar, segure o botão de ligar por 5 segundos. Isso não danifica os discos da máquina. Pode deixar resultados incompletos no pendrive; rode de novo.
- **Espere a mensagem de desligamento antes de tirar o pendrive** (o resultado é gravado ao final de cada módulo, mas não retire durante um teste).

## Devolver os resultados
1. Desligue e espete o pendrive num Windows, macOS ou Linux.
2. Abra o volume **BETA-RES** (a partição de resultados) e copie a pasta **`bancada`** inteira.
3. Compacte (zip) a pasta `bancada` e envie para quem gravou o pendrive, ou anexe à issue #67 do repositório `fundacaobeta/distro-estacao-beta` (se for público) ou envie pelo canal combinado.
4. Junte uma foto da etiqueta do pendrive e, se houve, as fotos de mensagens de erro de boot ou Secure Boot.

**Privacidade:** os arquivos de resultado não levam nome de máquina, usuário, e-mail, MAC nem número de série. Levam o modelo da CPU, a RAM e o nível x86-64, o que é necessário para comparar. Confira rapidamente a pasta antes de enviar; se achar algum dado pessoal, avise e não envie.

## Se algo der errado
| Sintoma | O que fazer |
|---|---|
| O pendrive não aparece no menu de boot | Tente outra porta USB (de preferência USB 2 ou a traseira) e confira se a máquina é UEFI. Anote o modelo. |
| "Candidatas puladas: KVM indisponível" | Ligue VT-x/AMD-V na BIOS e reinicie. |
| "A partição BETA-RESULTADOS não foi achada" | Os resultados ficam só na memória. Copie o que precisar antes de desligar (opção 4, shell) e avise. |
| A candidata não chega ao SSH em 7 minutos | Normal em máquinas com 4 GB de RAM e disco lento. Registre; o resultado é uma falha com a saída serial. |
