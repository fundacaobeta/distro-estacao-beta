# cloudflare-opcional

Workers da Fundação e painéis atrás do Cloudflare Access. Opcional: vazio não cria nada. Recusa o Access sem `acesso_alternativo_vpn = true`. Sem DNS, Tunnel nem WAF (ADR `servidores/cloudflare-somente-workers-e-access`). Não aplicado (exige conta).

**Provedores:** cloudflare/cloudflare

**Teste:** `alicerce/infra/tofu.sh modulos/cloudflare-opcional test`
