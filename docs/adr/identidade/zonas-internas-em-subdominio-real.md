# Zonas internas do tenant em subdomínio real do órgão, sem `.local` nem `.test`

- **Domínio:** identidade
- **Data:** 2026-12-18
- **Status:** Aceito (delegado)
- **Fontes:** `alicerce/servidor/imagem/ESTUDO.md` (composição P); `docs/specs/servidores/imagem-do-servidor/tasks.md` (T21); ADR `servidores/dns-filtro-blocky`; issue #15

## Contexto
A composição P usava nomes em `.test`, e o Blocky devolve NXDOMAIN para esse sufixo, que é reservado (RFC 6761). O `.local` é do mDNS (RFC 6762) e conflita com o Avahi das estações. Para o Samba AD, a recomendação é usar um subdomínio de um domínio registrado, que não muda depois sem migrar o domínio inteiro. O `.internal`, reservado pela ICANN em 2024 para uso privado, não tem certificado público e fica preso a cada rede.

## Decisão
O domínio do diretório e das zonas internas de cada tenant é um subdomínio de um domínio real do órgão, por exemplo `ad.betim.mg.gov.br`. Isso vale para o reino Kerberos, que é o mesmo nome em maiúsculas. O esquema do tenant define o campo uma vez em `gestao/configuracao-como-codigo`. Laboratório e testes usam `.lab` ou um subdomínio de `exemplo.invalid`, nunca `.test` nem `.local`.

## Status
Aceito (delegado). Decisão tomada em 18/12/2026 pelo coordenador, por delegação do dono. O dono pode revê-la a qualquer momento.

## Consequências
- O órgão precisa ter ou delegar um subdomínio no DNS público. A zona interna é servida só pelo Blocky e pelo Samba, sem publicar registros internos.
- Certificados públicos ficam possíveis para os serviços internos, se o órgão quiser. Hoje vale a CA própria.
- Tenants que já usam `.local` precisam migrar antes da integração. A migração não entra na 1.0.
