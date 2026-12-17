# NAC e 802.1X ficam numa onda posterior à 1.0

- **Domínio:** seguranca
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #77, #79 (fundacaobeta/distro-estacao-beta); decisão D14 delegada

## Contexto
A #77 trata de NAC e 802.1X, segmentação, firewall de borda, VPN e switches. NAC e 802.1X dependem de switches gerenciáveis e de um inventário da rede municipal, que ainda não existe.

## Decisão
NAC e 802.1X ficam em uma **onda posterior à 1.0**, depois do inventário de rede (switches gerenciáveis). A versão 1.0 não os exige nem os promete.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- A spec de identidade na estação mantém "VPN/Wi-Fi corporativo 802.1X" fora de escopo.
- O isolamento de rede das máquinas Windows 10, 7 e XP (`estacao/prazo-de-saida-do-windows-10`, `estacao/windows-7-e-xp-sem-agente`) usa VLAN e firewall, sem depender de 802.1X.
- O primeiro passo da onda futura é o inventário de rede, que precisa de spec própria.
