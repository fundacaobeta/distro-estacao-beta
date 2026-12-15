# Componentes críticos só com licença OSI ou FSF

- **Domínio:** produto
- **Data:** 2026-12-15
- **Status:** Proposto
- **Fontes:** issues #48, #52 (fundacaobeta/distro-estacao-beta)

## Contexto
Vários componentes mudaram de licença nos últimos anos (Terraform, Vault, Redis, Elastic). Outros são open core, como Dokploy, Fleet e Stalwart. O histórico de hard forks (OpenTofu, OpenBao, Valkey, Forgejo, Incus, OPNsense) mostra o custo dessas mudanças (#48).

## Decisão
Componente crítico (identidade, gestão, atualização, segurança, escritório) só entra com licença aprovada pela OSI ou pela FSF. A Beta mantém espelho da última versão aberta de cada componente crítico e acompanha mudanças de licença. Licenças "source available", "fair source" ou não comerciais ficam fora do núcleo.

## Status
Proposto.

## Consequências
- O backend `artcraft-services` (fair source) e o ArtCraft Studio ficam fora. Só a suíte Crafting Apps (MIT ou Apache) é usada.
- Exige inventário de licenças no pipeline (SBOM, `seguranca/cadeia-de-software-segura`).
