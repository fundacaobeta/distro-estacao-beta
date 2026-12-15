# Imagem imutável gerada por CI é preferida

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Proposto
- **Fontes:** issues #2, #3, #53 (fundacaobeta/distro-estacao-beta)

## Contexto
A comparação de bases (#2) tratava imutabilidade como desejável, não eliminatória, porque as travas contra shadow TI funcionam em qualquer base. Com a equipe mínima (`produto/equipe-ia-e-comunidade`), o custo de operar 7 mil máquinas pesa mais: atualização atômica e rollback reduzem chamados e estados divergentes.

## Decisão
**Proposta derivada da restrição de equipe, a confirmar pelo dono.** O sistema base é entregue como **imagem imutável gerada por CI**, com atualização atômica, rollback e camadas pequenas (bootc/ostree). Ela só deixa de ser usada se o laboratório mostrar que a imagem imutável não atende o parque real (CPU, RAM, impressoras ou drivers). As travas de execução continuam obrigatórias.

## Status
Proposto.

## Consequências
- Dá peso a Fedora bootc e AlmaLinux 10 Atomic na escolha da base (`estacao/base-da-distro`).
- Drivers de impressora e de token entram na imagem ou num servidor central, não instalados à mão na máquina.
- Atualização em link ruim precisa de camadas pequenas (build-chunked-oci) e espelho local.
