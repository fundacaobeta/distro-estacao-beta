# Base da distro

- **Domínio:** estacao
- **Data:** 2026-12-15
- **Status:** Proposto
- **Fontes:** issues #2, #49, #50, #53 (fundacaobeta/distro-estacao-beta)

## Contexto
As pesquisas (#2, #49, #50) recomendaram Debian stable como derivada fina, pelo suporte a hardware antigo (CPU x86-64-v1) e pelo ciclo longo. A revisão com as restrições novas (#2, rodada 3) colocou três finalistas: Debian 13, Fedora bootc e AlmaLinux 10 Atomic na build x86-64-v2. O Ubuntu ficou fora (26.04 pede 6 GB e o ADSys completo exige Ubuntu Pro), assim como o CentOS Stream 10 (CPU v3).

## Decisão
A base é escolhida no laboratório de Betim (#53) pela regra: (1) proporção do parque com CPU abaixo de x86-64-v2 e com menos de 4 GB; (2) imagem imutável preferida (`estacao/imutavel-preferido`); (3) menor custo de manutenção para a equipe mínima. **Hipótese atual:** se quase todo o parque for v2 ou mais novo, AlmaLinux 10 Atomic ou Fedora bootc. Se houver parcela relevante abaixo de v2, Debian 13 com imagem própria.

## Status
Proposto.

## Consequências
- Uma base só para desktop e servidor, se possível.
- Ubuntu e CentOS Stream ficam fora.
- A decisão final vira um ADR aceito com os números do laboratório.
