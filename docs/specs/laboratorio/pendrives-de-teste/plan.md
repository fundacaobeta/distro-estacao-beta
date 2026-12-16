# Plano — laboratorio/pendrives-de-teste

## 1. Arquitetura
- **Imagem de pendrive** é um disco bootável (`raw`) com a edição Lite da candidata, uma unidade `beta-bancada.service` e uma partição `BETA-RESULTADOS` (vfat ou exfat). Em bootc, a imagem vem do `bootc-image-builder --type raw`. No Debian, de `mkosi` ou `debos` (a ferramenta é escolhida no estudo do agente).
- **Pendrive de bancada universal:** Linux ativo na memória (live), que roda o `inventario`, o `preparar.sh` e os módulos que não dependem da distro candidata.
- **Serviço de teste:** `beta-bancada.service` roda `lab/bancada-x86/preparar.sh` e os módulos aplicáveis em **modo pendrive**: somente leitura nos discos da máquina, só rede de laboratório, resultado em `BETA-RESULTADOS`.
- **Manifesto `beta.pendrive/v1`:** lista cada imagem com base, edição, versão, data, tamanho, sha256 e a versão do `bancada-x86` embarcada, assinado com minisign.
- **Gravador `gravar-pendrive`:** script que escolhe o dispositivo com travas de segurança (R7).
- **Construção:** de preferência no CI em runner x86-64. No Mac arm64, a construção exige emulação amd64 e é só prova de viabilidade.

## 2. Componentes e licenças
| Peça | Candidato | Licença |
|---|---|---|
| Imagem raw bootc | `bootc-image-builder` | Apache-2.0 |
| Imagem raw Debian | `mkosi` ou `debos` | LGPL-2.1 / Apache-2.0 |
| Boot de teste sem hardware | QEMU com OVMF | GPL-2.0 / BSD |
| Assinatura | minisign | ISC |
| Gravação | `dd` com verificação (macOS e Linux) | — |

## 3. Contratos
- **`beta.bancada/v1`:** definido em `laboratorio/bancada-x86`. O pendrive só o consome.
- **`beta.pendrive/v1`:** definido aqui (manifesto das imagens).

## 4. Decisões
[laboratorio/pendrives-de-teste-bootaveis](../../../adr/laboratorio/pendrives-de-teste-bootaveis.md) e [gestao/assinatura-minisign-e-segredos-age](../../../adr/gestao/assinatura-minisign-e-segredos-age.md).

## 5. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| O gravador escreve no disco errado | Só USB removível, recusa o disco do sistema, exige digitar o identificador e mostra marca e tamanho |
| O boot altera o disco da máquina de teste | Montagem somente leitura e teste de hash antes e depois (CA2) |
| Imagem adulterada | Manifesto assinado e verificação no gravador |
| Hardware do Danilo sem UEFI ou sem boot por USB | Descobrir na pergunta 1 antes de gerar imagens |
| Imagens grandes demais para o CI ou o repositório | Pacote em registro de contêiner ou armazenamento externo, a decidir (pergunta 3) |
| Emulação amd64 no Mac inviável | Construir no CI x86 |

## 6. Estratégia de teste
- QEMU x86-64 com OVMF (emulação lenta, só prova de boot), no contêiner.
- Gravador testado com dispositivos de loop e arquivos, nunca com disco real.
- Hash do disco simulado antes e depois do teste (CA2).
