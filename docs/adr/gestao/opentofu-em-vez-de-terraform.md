# OpenTofu em vez de Terraform

- **Domínio:** gestao
- **Data:** 2026-12-15
- **Status:** Proposto
- **Fontes:** issues #18, #48 (fundacaobeta/distro-estacao-beta)

## Contexto
O dono escolheu Terraform para infraestrutura como código. O Terraform está sob licença BSL desde 2023. O OpenTofu é o fork aberto (MPL) com HCL compatível (#18, #48).

## Decisão
Usar **OpenTofu** como ferramenta de infraestrutura como código, mantendo o HCL compatível com Terraform. Os módulos não podem depender de recurso exclusivo do Terraform. Os módulos de `alicerce/infra` exigem **OpenTofu 1.9 ou mais**, e a cifra de estado (`pbkdf2` com `aes_gcm`) é recurso do OpenTofu, sem equivalente no Terraform.

## Status
Proposto.

## Consequências
- Atende a política de licenças proposta e a regra de custo zero.
- A criptografia de state do OpenTofu ajuda a proteger segredos.
