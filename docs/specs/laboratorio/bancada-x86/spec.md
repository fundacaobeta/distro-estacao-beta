# Spec laboratorio/bancada-x86 — Bancada de testes em máquina x86 real

## 1. Contexto
O Mac de desenvolvimento é arm64 e roda tudo em contêiner. Ele não prova o que depende de x86 real ou de kernel completo: `fapolicyd` negando de verdade, `auditd`, USBGuard com dispositivo, polkit com sessão, `sudo`, nftables no kernel real, Secure Boot, boot e atualização de imagens bootc, RAM ociosa das edições em 2 e 4 GB, a matriz de Wine, o agente em x86, a extensão no Chromium real e o ArtCraft em x86 com GPU. O Danilo executará esses testes numa máquina dele, por pendrive de boot (`laboratorio/pendrives-de-teste`). Origem: #64, #53, #37, #7.

## 2. Objetivo
Um pacote de testes que roda em qualquer máquina x86-64, descobre sozinho o que é possível naquele hardware e devolve resultados num formato único que a Beta consegue comparar entre máquinas e entre distros.

## 3. Requisitos
- **R1. Detecção do ambiente.** `preparar.sh` identifica CPU e nível x86-64 (v1 a v4), RAM, virtualização (KVM), UEFI e Secure Boot, TPM e GPU, e informa quais módulos são possíveis e o que falta, sem instalar nada.
- **R2. Módulos independentes.** Cada área é um módulo à parte: inventário, políticas do sistema, rede, Wazuh, imagens bootc, Wine, agente, navegador, ArtCraft e Windows.
- **R3. Resultado único.** Todos os módulos gravam JSONL no esquema `beta.bancada/v1`, validado por script.
- **R4. Segurança do operador.** Módulos que alteram `/etc`, rede ou serviços só rodam em máquina ou VM descartável, com aviso e confirmação interativa. Em modo pendrive, os discos da máquina são só leitura.
- **R5. Relatório sem dado pessoal.** Um `.tar.gz` com manifesto e hashes reúne os resultados, e o envio é manual.
- **R6. Passos manuais explícitos.** O que não dá para automatizar vira passo numerado `[humano]` com critério de sucesso.
- **R7. Comparável entre distros.** O mesmo módulo roda igual nas três candidatas e a diferença aparece no resultado.

## 4. Critérios de aceite
- **CA1 (R1).** `preparar.sh` roda em Debian 13 em contêiner e lista os módulos possíveis e os que faltam.
- **CA2 (R3).** O validador aceita os exemplos e rejeita um registro malformado.
- **CA3 (R4).** Um módulo destrutivo recusa rodar sem confirmação e sem marcar o ambiente como descartável.
- **CA4 (R2, R7).** Em máquina real `[humano]`, os módulos 01 a 05 rodam nas três candidatas e geram resultados comparáveis.
- **CA5 (R5).** O relatório não contém hostname, usuário, MAC ou serial, a menos que o operador os habilite.

## 5. Fora de escopo
- Administrar a máquina do Danilo ou instalar software nela fora do pendrive.
- Substituir o laboratório de 36 máquinas de Betim (#53): esta bancada o prepara.

## 6. Dependências
`laboratorio/laboratorio-e-benchmarks`, `laboratorio/pendrives-de-teste`, `estacao/travas-shadow-ti`, `estacao/politicas-da-estacao`, `aplicativos/compatibilidade-windows`, `gestao/agente-beta`.

## 7. Perguntas em aberto
1. Hardware, sistema operacional, acesso de administrador e rede do Danilo.
2. Quais módulos entram primeiro. Proposta: 01 inventário, 02 políticas do sistema, 03 rede e 05 imagens bootc.
