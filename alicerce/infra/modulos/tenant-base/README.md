# tenant-base

Valida e normaliza o bloco `tenant` (contrato `beta.tfvars/v1`, ver `CONTRATO-TFVARS.md`). Não cria recursos. Entrega prefixo, grupos `beta-*`/`sec-*`/`org-*`, provedores de identidade, hosts dos aplicativos e rótulos. As validações recusam realm fora de `beta-*`, porte inválido, MFA para grupo fora do contrato e segredo que não seja `sops://`.

**Provedores:** nenhum

**Teste:** `alicerce/infra/tofu.sh modulos/tenant-base test`
