# Kerberos no Chromium sem canonicalização por CNAME

- **Domínio:** estacao
- **Data:** 2026-12-17
- **Status:** Aceito
- **Fontes:** issues #6 e #26; teste em `estacao/politicas/certificados/testes/test_kerberos.sh`

## Contexto
O Chromium resolve o CNAME do servidor antes de montar o SPN do Kerberos (`HTTP/<nome>`). Com a canonicalização ligada, o SPN depende do DNS, e um DNS adulterado ou mal configurado muda o serviço pedido. Com `DisableAuthNegotiateCnameLookup=true`, o SPN usa o nome digitado. O teste de 16/12 mostrou que um alias como `www` falha se `HTTP/www` não existir no KDC.

## Decisão
A camada comum do Chromium liga `DisableAuthNegotiateCnameLookup=true`. Cada alias publicado de um serviço com login integrado ganha o próprio SPN no diretório. O renderizador do tenant gera a lista.

## Status
Aceito (decisão do dono, 17/12/2026).

## Consequências
- Um serviço novo com alias exige cadastrar o SPN do alias, senão o login integrado falha com 401.
- O SPN fica previsível e não depende do DNS.
