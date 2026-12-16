# Spec laboratorio/pendrives-de-teste — Pendrive universal de teste

## 1. Contexto
O Danilo executará na máquina dele os testes que o Mac não prova (ver `laboratorio/bancada-x86`). Ele fará isso dando boot por **um pendrive universal** (o dono tem pendrives de 32 GB e de 64 GB). O hardware da máquina dele **não é conhecido**. A Beta não consegue entregar o objeto físico. Ela entrega a imagem, o manifesto assinado e o gravador, e uma pessoa grava os pendrives ([laboratorio/pendrives-de-teste-bootaveis](../../../adr/laboratorio/pendrives-de-teste-bootaveis.md)). Origem: #53 e #64.

## 2. Objetivo
Qualquer pessoa com uma máquina x86-64 e um pendrive grava uma imagem da Beta, dá boot sem tocar nos discos internos e devolve resultados comparáveis entre as distros.

## 3. Requisitos
- **R1. Um pendrive universal.** Um sistema ativo na memória (live) com a bancada e as imagens de Debian 13, Fedora bootc e AlmaLinux 10 Atomic (x86-64-v2), nas edições **Lite e Comum**. O pendrive de 64 GB leva todas, e o de 32 GB leva o live e as imagens que couberem.
- **R2. Boot UEFI x86-64.** Funciona com Secure Boot ligado quando a base o permite, e documenta o que fazer quando não permite.
- **R3. Sem tocar nos discos internos.** O boot e os testes não gravam nos discos da máquina de teste. A instalação em disco é uma opção separada e exige confirmação explícita de quem opera.
- **R4. Testes automáticos.** Ao dar boot, o pendrive roda os módulos aplicáveis de `lab/bancada-x86` e mostra um resumo na tela. O operador pode cancelar. As candidatas são testadas como VM com KVM (RAM limitada a 2 GB e a 4 GB). O boot nativo de uma candidata é um passo separado.
- **R5. Resultados no próprio pendrive.** Os resultados em JSONL (`beta.bancada/v1`) são gravados numa partição `BETA-RESULTADOS` legível em Windows, macOS e Linux.
- **R6. Integridade e origem.** Cada imagem tem sha256 num manifesto `beta.pendrive/v1` assinado com minisign (`gestao/assinatura-minisign-e-segredos-age`).
- **R7. Gravador seguro.** O gravador grava só em dispositivo USB removível, recusa o disco do sistema, exige digitar o identificador do dispositivo, mostra o tamanho, verifica o conteúdo depois de gravar e funciona em macOS e Linux.
- **R8. Rastreabilidade.** Uma etiqueta legível no pendrive informa base, edição, versão, data e hash curto.
- **R9. Sem dados pessoais e sem segredos.** Credenciais de teste são descartáveis e geradas no primeiro boot.
- **R10. Atualização testável.** Nos candidatos bootc, `bootc upgrade` e `rollback` são exercitados no pendrive.

## 4. Critérios de aceite
- **CA1 (R2).** A imagem de cada candidata dá boot UEFI em QEMU x86-64 e chega ao serviço de teste.
- **CA2 (R3).** Com um disco interno simulado, nada é gravado nele durante o boot e os testes (hash do disco antes e depois).
- **CA3 (R5).** Os resultados aparecem em `BETA-RESULTADOS` e passam no validador do esquema.
- **CA4 (R6).** O gravador recusa uma imagem com hash ou assinatura inválidos.
- **CA5 (R7).** O gravador recusa o disco do sistema e qualquer disco não removível (teste com dispositivos simulados), exige o identificador e verifica após gravar.
- **CA6 (R2, R10).** Em máquina real `[humano]`: boot por pendrive em pelo menos 2 modelos de hardware, uma com Secure Boot ligado.

## 5. Fora de escopo
- Gravar os pendrives físicos e entregá-los `[humano]`.
- Instalar em disco como parte do teste padrão.
- Secure Boot com chave própria.

## 6. Dependências
- `laboratorio/bancada-x86`: os módulos que o pendrive executa.
- `estacao/base-e-build`: as imagens candidatas (código em `estacao/imagens/`).
- `gestao/configuracao-como-codigo`: assinatura do manifesto.

## 7. Perguntas em aberto
Respondidas pelo dono em 16/12/2026: pendrive **universal** de 32 e de 64 GB, **edições Lite e Comum**, universal **no primeiro lote**, e o armazenamento será resolvido testando o plano do GitHub.
1. **Hardware do Danilo:** desconhecido. Um comando de captura em PowerShell vai descobrir (#68).
2. **Repositório público:** o plano **free** não comporta as imagens em repositório privado. Tornar o repositório público expõe issues e documentos e exige confirmação do dono (#67).
3. **Quem grava o pendrive** e quando (#69).
