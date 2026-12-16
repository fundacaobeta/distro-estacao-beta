variable "tenant" {
  description = "Contrato beta.tfvars/v1 (CONTRATO-TFVARS.md). Vem de tenant.auto.tfvars.json."
  type        = any
}

variable "senha_admin" {
  description = "Senha do administrador do Keycloak de laboratório. lab.sh gera e passa por TF_VAR_senha_admin."
  type        = string
  sensitive   = true
}

variable "docker_host" {
  type    = string
  default = "unix:///var/run/docker.sock"
}

variable "keycloak_url_admin" {
  description = "URL do Keycloak vista de quem roda o tofu. No contêiner do tofu, o host é host.docker.internal."
  type        = string
  default     = "http://host.docker.internal:18080"
}

variable "portas" {
  description = "Portas publicadas em 127.0.0.1 do host."
  type = object({
    keycloak = optional(number, 18080)
    dns      = optional(number, 15353)
    registro = optional(number, 15000)
  })
  default = {}
}
