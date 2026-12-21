variable "prefixo" {
  type = string
}

variable "rede" {
  type = string
}

variable "rotulos" {
  type    = map(string)
  default = {}
}

variable "imagem" {
  type    = string
  default = "quay.io/keycloak/keycloak:26.8.4@sha256:787cf57bff6f1b363a17e15bb87e08b9807159c67c22dc643cf794b740157504"
}

variable "modo" {
  description = <<-EOT
    dev: banco H2 em arquivo e HTTP sem TLS. Só laboratório.
    producao: exige banco externo (db_url) e hostname; o TLS fica no proxy do tenant.
  EOT
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "producao"], var.modo)
    error_message = "modo deve ser dev ou producao."
  }
}

variable "admin_usuario" {
  type    = string
  default = "admin"
}

variable "admin_senha" {
  description = "Senha do administrador inicial do realm master. Vem do cofre; nunca do tfvars."
  type        = string
  sensitive   = true
  validation {
    condition     = length(var.admin_senha) >= 12
    error_message = "a senha do administrador deve ter 12 caracteres ou mais."
  }
}

variable "hostname" {
  type    = string
  default = null
}

variable "db_url" {
  description = "URL JDBC do Postgres (modo producao)."
  type        = string
  default     = null
}

variable "porta_host" {
  description = "Porta no 127.0.0.1 do host. null não publica."
  type        = number
  default     = null
}

variable "memoria_mb" {
  type    = number
  default = 1024
}

variable "heap_mb" {
  type    = number
  default = 512
}
