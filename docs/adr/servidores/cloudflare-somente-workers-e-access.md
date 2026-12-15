# Cloudflare somente para Workers e Access

- **Domínio:** servidores
- **Data:** 2026-12-15
- **Status:** Aceito
- **Fontes:** issues #19 (fundacaobeta/distro-estacao-beta)

## Contexto
A Cloudflare foi considerada para DNS, Tunnel, Zero Trust e WAF (#19), com riscos de soberania e LGPD, porque ela termina o TLS. O dono limitou o uso.

## Decisão
A Cloudflare é usada só para **Workers** (código da Fundação) e **Cloudflare Access** (alguns painéis da Beta). DNS, Tunnel e WAF das prefeituras e o filtro de DNS das estações ficam fora.

## Status
Aceito.

## Consequências
- Nenhum serviço essencial de prefeitura depende da Cloudflare.
- Cada painel protegido pelo Access tem outro acesso pela VPN própria.
- Workers precisam rodar também fora da Cloudflare (workerd ou contêiner).
