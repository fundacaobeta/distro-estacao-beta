# Confiança na ICP-Brasil por finalidade e drivers de token só por guia

- **Domínio:** aplicativos
- **Data:** 2026-12-17
- **Status:** Aceito
- **Fontes:** issue #26; protótipo em `estacao/politicas/certificados/`

## Contexto
Para usar certificados A3, portais e assinatura, a estação precisa confiar na cadeia ICP-Brasil. Pôr todas as raízes no repositório global do sistema faria a ICP-Brasil valer também para TLS de qualquer site. O protótipo de 16/12 provou duas coisas:
- a confiança pode ser separada por finalidade: NSS com `T,,`, CApath dedicado e âncora restrita no p11-kit;
- `CACertificatesWithConstraints` do Chromium restringe a raiz SSL a domínios listados.

Os drivers PKCS#11 dos fabricantes de token são proprietários, e alguns só se baixam com login.

## Decisão
- **Raízes de identidade:** a ICP-Brasil entra só para autenticação de cliente e assinatura. No NSS do usuário as raízes recebem `T,,`. No Debian vão para um CApath dedicado, e no Fedora e no Alma viram âncora de finalidade restrita.
- **Raiz SSL:** entra só no Chromium, por `CACertificatesWithConstraints`, com a lista de domínios do tenant.
- **Exceção global:** o modo `sistema-global` é exceção por tenant, com justificativa.
- **Cadeia:** é baixada do ITI e conferida contra o sha256 das raízes fixadas no manifesto.
- **Drivers de token:** a Beta **não redistribui** drivers proprietários. Ela publica um guia de download do fabricante, e a TI do órgão instala e registra o módulo com `registrar-modulo.sh`.

## Status
Aceito (decisão do dono, 17/12/2026).

## Consequências
- O NSS 3.110 recusa as raízes v4, v6, v7 e v13. Hoje só v5 e v12 funcionam, e a v5 vence em 02/03/2029. É preciso acompanhar essas raízes.
- A lista de domínios da raiz SSL precisa cobrir todos os SAN do servidor, senão o Chromium recusa a conexão.
- A revogação (CRL/OCSP) das ACs continua sem tratamento.
- O suporte a um token novo depende do guia do fabricante, e o token entra como "não suportado" até ser testado.
