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

variable "servicos_base" {
  description = "Bloco servicos_base do tenant (tenant-base)."
  type = object({
    arquivos = optional(object({
      pastas = optional(list(object({
        nome    = string
        grupo   = string
        cota_gb = optional(number)
      })), [])
    }), {})
    impressao = optional(object({
      filas = optional(list(object({
        nome   = string
        modelo = optional(string, "IPP Everywhere")
        local  = optional(string)
        grupo  = optional(string)
      })), [])
    }), {})
    dhcp        = optional(object({ modo = optional(string, "proxy") }), {})
    implantacao = optional(object({ manifesto_url = optional(string) }), {})
    espelho = optional(object({
      fontes = optional(list(string), [])
      agenda = optional(string, "*-*-* 02:00:00")
    }), {})
    backup = optional(object({
      destinos      = optional(list(string), [])
      retencao_dias = optional(number, 30)
      rpo_horas     = optional(number)
      rto_horas     = optional(number)
    }), {})
  })
  default = {}
}

variable "habilitar" {
  description = "Liga cada serviço. Só o espelho OCI é ligado por padrão."
  type = object({
    espelho   = optional(bool, true)
    arquivos  = optional(bool, false)
    impressao = optional(bool, false)
  })
  default = {}
}

variable "imagens" {
  description = "Imagens por serviço. Versão fixa em produção; o padrão é a última testada."
  type = object({
    espelho   = optional(string, "ghcr.io/project-zot/zot-minimal:v2.1.5")
    arquivos  = optional(string, "ghcr.io/servercontainers/samba:latest")
    impressao = optional(string, "olbat/cupsd:latest")
  })
  default = {}
}

variable "porta_espelho_host" {
  description = "Porta no 127.0.0.1 do host para o registro OCI. null não publica."
  type        = number
  default     = null
}

variable "memoria_mb" {
  type    = number
  default = 256
}
