# Plano — laboratorio/bancada-x86

## 1. Arquitetura
`lab/bancada-x86/` contém `preparar.sh`, módulos `modulos/NN-nome.sh`, o esquema `beta.bancada/v1` com validador, o coletor de relatório e o README para quem não participou do projeto. O pendrive carrega esse pacote e o executa no boot (`laboratorio/pendrives-de-teste`).

| Módulo | O que prova | Reaproveita |
|---|---|---|
| 01-inventario | Hardware real e nível x86-64 | `ferramentas/inventario/` |
| 02-politicas-sistema | fapolicyd, auditd, USBGuard, polkit, sudo, `noexec` e a bateria de contornos | `estacao/politicas/` |
| 03-rede | nftables no kernel real | `estacao/politicas/rede/` |
| 04-wazuh | Agente lendo o journal e o manager de teste | `estacao/politicas/eventos/` |
| 05-imagens-bootc | Boot, `bootc upgrade`, rollback e RAM ociosa com 2 GB e 4 GB | `estacao/imagens/` |
| 06-wine | Matriz de compatibilidade em x86 | `lab/wine/` |
| 07-agente | RAM, CPU, fila e mTLS do agente em x86 | `alicerce/agente/` |
| 08-navegador | Chromium real com políticas e extensão forçada | `estacao/politicas/chromium/` |
| 09-artcraft | Nightly x86 contra o corpus por manifesto | `lab/office/`, `lab/corpus/` |
| 10-windows | Checklist assistido para as VMs Windows do kit | `estacao/windows/` |

## 2. Contratos
`beta.bancada/v1`: um registro por linha, com módulo, teste, resultado (`ok`, `falha`, `pulado`, `manual`), detalhe, duração e ambiente. Definido e validado em `lab/bancada-x86/`.

## 3. Decisões
[laboratorio/pendrives-de-teste-bootaveis](../../../adr/laboratorio/pendrives-de-teste-bootaveis.md) e [laboratorio/pendrive-manifesto-v2](../../../adr/laboratorio/pendrive-manifesto-v2.md).

## 4. Riscos e mitigação
| Risco | Mitigação |
|---|---|
| Teste destrutivo na máquina errada | Confirmação interativa e modo pendrive com discos só leitura |
| Resultados incomparáveis | Esquema único e validador |
| Operador sem contexto do projeto | README próprio, tempo estimado por módulo e critério de sucesso por passo |
| Dado pessoal no relatório | Coletor sem hostname, usuário, MAC e serial por padrão (CA5) |

## 5. Estratégia de teste
Lógica dos módulos em contêiner Debian 13 no Mac (`preparar.sh`, 01 e 03). O restante só roda em máquina real e fica registrado em `lab/bancada-x86/RESULTADOS-DO-MAC.md`.
