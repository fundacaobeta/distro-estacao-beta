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

variable "imagem_filtro" {
  type    = string
  default = "ghcr.io/0xerr0r/blocky:v0.38.0@sha256:04a5467be7b950b04e0070a50bf6d5e8b701f60ca58dc5753f514390dc884092"
}

variable "imagem_resolvedor" {
  type    = string
  default = "klutchell/unbound:1.22.0"
}

# A variável só trava o backend na validação (reserva para AdGuard Home e Pi-hole); o tflint a vê como sem uso.
# tflint-ignore: terraform_unused_declarations
variable "filtro" {
  description = "Backend do filtro. Só blocky é implementado; a política é neutra (dns-e-filtragem, plano 1)."
  type        = string
  default     = "blocky"
  validation {
    condition     = var.filtro == "blocky"
    error_message = "só o backend blocky está implementado. AdGuard Home e Pi-hole dependem da pergunta 1 da spec."
  }
}

variable "listas_bloqueio" {
  description = "Listas remotas (HaGeZi etc.). São baixadas da origem pelo Blocky, nunca embutidas."
  type        = list(object({ nome = string, url = string }))
  default     = []
}

variable "dominios_bloqueados" {
  type    = list(string)
  default = []
}

variable "dominios_permitidos" {
  type    = list(string)
  default = []
}

variable "zonas_internas" {
  description = "Zonas do diretório (AD, _msdcs, SRV) e o IP do DNS que as serve. Vão direto ao diretório, sem passar pelo Unbound."
  type        = map(string)
  default     = {}
}

variable "dados_locais" {
  description = "Registros A fixos no Unbound (nome para IPv4). Uso de laboratório e de zonas privadas."
  type        = map(string)
  default     = {}
}

variable "upstream_dot" {
  description = "Upstreams DoT do Unbound. Vazio faz recursão própria."
  type        = list(string)
  default     = []
}

variable "porta_host" {
  description = "Porta no 127.0.0.1 do host para o filtro (UDP e TCP). null não publica."
  type        = number
  default     = null
}

variable "memoria_mb" {
  type    = number
  default = 256
}
