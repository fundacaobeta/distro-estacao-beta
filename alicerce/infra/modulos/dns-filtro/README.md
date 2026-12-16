# dns-filtro

Blocky (política) na frente do Unbound (recursivo, DNSSEC, cache, serve-expired). Zonas internas vão ao DNS do diretório pelo mapeamento condicional. Listas remotas são baixadas da origem pelo Blocky. Aplicado em laboratório: domínio bloqueado responde 0.0.0.0 e o permitido resolve pelo Unbound.

**Provedores:** kreuzwerker/docker

**Teste:** `alicerce/infra/tofu.sh modulos/dns-filtro test`
