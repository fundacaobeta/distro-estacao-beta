# Imagem imutável gerada por CI é preferida

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Aceito (delegado)
- **Fontes:** issues #2, #3, #53 (fundacaobeta/distro-estacao-beta)

## Contexto
A comparação de bases (#2) tratava imutabilidade como desejável, não eliminatória, porque as travas contra shadow TI funcionam em qualquer base. Com a equipe mínima (`produto/equipe-ia-e-comunidade`), o custo de operar 7 mil máquinas pesa mais: atualização atômica e rollback reduzem chamados e estados divergentes.

## Decisão
**Confirmada como preferência em 17/12/2026 (decisão D20, delegada pelo dono).** O sistema base é entregue como **imagem imutável gerada por CI**, com atualização atômica, rollback e camadas pequenas (bootc/ostree). Ela só deixa de ser usada se o laboratório mostrar que a imagem imutável não atende o parque real (CPU, RAM, impressoras ou drivers). As travas de execução continuam obrigatórias.

## Status
Aceito (delegado) em 17/12/2026, por delegação do dono. O dono pode revê-la a qualquer momento. A base final sai do laboratório (`estacao/base-da-distro`, ainda Proposto): a imagem imutável é a preferência, e o resultado das medições decide a base.

## Consequências
- Dá peso a Fedora bootc e AlmaLinux 10 Atomic na escolha da base (`estacao/base-da-distro`).
- Drivers de impressora e de token entram na imagem ou num servidor central, não instalados à mão na máquina.
- Atualização em link ruim precisa de camadas pequenas (build-chunked-oci) e espelho local.
