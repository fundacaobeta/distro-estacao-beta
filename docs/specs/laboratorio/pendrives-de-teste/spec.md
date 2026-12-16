# Spec laboratorio/pendrives-de-teste — Pendrives de teste bootáveis

## 1. Contexto
O Danilo executará na máquina dele os testes que o Mac não prova (ver `laboratorio/bancada-x86`). Ele fará isso dando boot por pendrive: **um pendrive por distro candidata**. A Beta não consegue entregar o objeto físico. Ela entrega a imagem, o manifesto assinado e o gravador, e uma pessoa grava os pendrives ([laboratorio/pendrives-de-teste-bootaveis](../../../adr/laboratorio/pendrives-de-teste-bootaveis.md)). Origem: #53 e #64.

## 2. Objetivo
Qualquer pessoa com uma máquina x86-64 e um pendrive grava uma imagem da Beta, dá boot sem tocar nos discos internos e devolve resultados comparáveis entre as distros.

## 3. Requisitos
- **R1. Um pendrive por candidata.** Debian 13, Fedora bootc e AlmaLinux 10 Atomic (x86-64-v2), na edição Lite (a Comum entra depois), e um pendrive de bancada universal (sistema ativo na memória).
- **R2. Boot UEFI x86-64.** Funciona com Secure Boot ligado quando a base o permite, e documenta o que fazer quando não permite.
- **R3. Sem tocar nos discos internos.** O boot e os testes não gravam nos discos da máquina de teste. A instalação em disco é uma opção separada e exige confirmação explícita de quem opera.
- **R4. Testes automáticos.** Ao dar boot, o pendrive roda os módulos aplicáveis de `lab/bancada-x86` e mostra um resumo na tela. O operador pode cancelar.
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
1. Qual é o hardware do Danilo (x86-64, UEFI, RAM, aceita boot por USB, Secure Boot)?
2. Quem grava os pendrives, e de qual capacidade (as imagens bootc raw pedem 16 a 32 GB)?
3. Onde ficam as imagens: o plano do GitHub da Fundação comporta artefatos e pacotes desse tamanho?
4. Começamos só pela edição Lite, ou a Comum entra no primeiro lote?
5. O pendrive de bancada universal entra já no primeiro lote?
