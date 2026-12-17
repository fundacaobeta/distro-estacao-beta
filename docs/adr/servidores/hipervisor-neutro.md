# Hipervisor: a Beta é neutra, e o Proxmox é opção documentada

- **Domínio:** servidores
- **Data:** 2026-12-17
- **Status:** Aceito (delegado)
- **Fontes:** issues #78, #15 (fundacaobeta/distro-estacao-beta); decisão D15 delegada

## Contexto
A #78 compara Proxmox VE, PBS, restic, Bareos, ZFS e Ceph. Fixar um hipervisor criaria dependência de um fornecedor e de uma pilha a mais para a equipe mínima manter. Muitos órgãos já têm VMware, Hyper-V ou Proxmox.

## Decisão
A Beta é **neutra quanto ao hipervisor**. A edição servidor roda em VM ou em máquina física, sobre qualquer hipervisor. O **Proxmox fica documentado como opção**, e não como base.

## Status
Aceito (delegado). Decisão tomada em 17/12/2026 pelo coordenador, por delegação do dono ("você pode trabalhar mais sem mim, pense nas melhores decisões, teste e valide e me pergunte somente o necessário"). O dono pode revê-la a qualquer momento.

## Consequências
- Os módulos OpenTofu da edição servidor não podem depender de recurso exclusivo de um hipervisor. Providers específicos (Proxmox, libvirt) ficam em módulos separados e opcionais.
- O teste de referência continua em libvirt (`gestao/configuracao-como-codigo`).
- A pergunta 5 de `servidores/servidor-de-aplicacao` (hipervisor do porte P) segue pela medição de R13.
