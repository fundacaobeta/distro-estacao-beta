variable "tenant" {
  description = "Contrato beta.tfvars/v1 (CONTRATO-TFVARS.md), de tenant.auto.tfvars.json."
  type        = any
}

variable "docker_host" {
  type    = string
  default = "ssh://beta-infra@servicos.betim-exemplo.mg.gov.br"
}

variable "keycloak_url" {
  type    = string
  default = "https://sso.betim-exemplo.mg.gov.br"
}

variable "keycloak_admin_usuario" {
  type    = string
  default = "beta-tofu"
}

variable "keycloak_admin_senha" {
  description = "Conta de serviço do OpenTofu no realm master. Por TF_VAR_keycloak_admin_senha (SOPS na CI)."
  type        = string
  sensitive   = true
}

variable "segredos" {
  description = "Segredos por nome (idp-entra, idp-google, idp-govbr, ldap-bind, aws-access-key, aws-secret-key), por TF_VAR_segredos. Nunca em arquivo."
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "imagem_dokploy" {
  description = "Build Beta do Dokploy sem /proprietary."
  type        = string
  default     = "ghcr.io/fundacaobeta/dokploy-nucleo:1.0.0"
}

variable "ldap_externo" {
  description = "Ligação ao servidor de domínio já instalado (UCS ou Samba AD)."
  type = object({
    url       = string
    bind_dn   = string
    users_dn  = string
    groups_dn = string
  })
  default = {
    url       = "ldaps://dc1.ad.betim-exemplo.mg.gov.br:636"
    bind_dn   = "uid=beta-leitura,cn=users,dc=ad,dc=betim-exemplo,dc=mg,dc=gov,dc=br"
    users_dn  = "cn=users,dc=ad,dc=betim-exemplo,dc=mg,dc=gov,dc=br"
    groups_dn = "cn=groups,dc=ad,dc=betim-exemplo,dc=mg,dc=gov,dc=br"
  }
}
