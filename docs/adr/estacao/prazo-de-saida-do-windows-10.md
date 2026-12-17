# Windows 10: prazo de saída por máquina, sem ESU pago

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #24, #62, #37 (fundacaobeta/distro-estacao-beta); decisão D21 delegada

## Contexto
O Windows 10 está sem suporte desde outubro de 2025. O ESU (suporte estendido) é pago e conflita com `produto/custo-zero-de-licenca`. A ADR `estacao/kit-windows-convivencia` deixava a decisão pendente.

## Decisão
Cada máquina com Windows 10 tem um **prazo de saída** para a Estação Beta, ou para o Windows 11 se o hardware permitir e o órgão já tiver licença. O prazo e a justificativa ficam registrados no inventário. **Sem ESU pago.** Até a saída, a máquina fica com o kit Windows e **isolamento de rede**.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- O kit Windows passa a exigir `JUSTIFICATIVA_ID` e `DATA_SAIDA` também para o Windows 10, como já exige para o 7.
- O inventário (`gestao/inventario-auditoria-lgpd`) ganha os campos de prazo de saída e justificativa.
- As máquinas sem TPM 2.0 ou com menos de 4 GB são candidatas diretas à Estação Beta (`hardware/hardware-e-obsolescencia`).
- O isolamento de rede é feito por VLAN e firewall do órgão `[humano]`.
