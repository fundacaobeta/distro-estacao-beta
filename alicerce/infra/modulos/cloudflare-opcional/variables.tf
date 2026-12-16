variable "conta_id" {
  description = "ID da conta Cloudflare da Fundação. Não é segredo, mas fica fora do tenant."
  type        = string
  default     = null
}

variable "workers" {
  description = "Workers da Fundação. A chave é o nome do script; o código vem de um arquivo do repositório."
  type = map(object({
    arquivo              = string
    data_compatibilidade = optional(string, "2025-01-01")
  }))
  default = {}
}

variable "access" {
  description = <<-EOT
    Painéis da Beta atrás do Cloudflare Access. Cada painel precisa de outro acesso pela VPN
    própria (ADR servidores/cloudflare-somente-workers-e-access). Nunca para serviço essencial de prefeitura.
  EOT
  type = map(object({
    dominio        = string
    dominios_email = list(string)
    duracao_sessao = optional(string, "8h")
  }))
  default = {}
}

variable "acesso_alternativo_vpn" {
  description = "Confirma que cada painel do Access tem acesso alternativo pela VPN. Sem isso, o módulo recusa criar o painel."
  type        = bool
  default     = false
}
