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

variable "servicos" {
  description = <<-EOT
    Serviços do BETA Workspace. Cada um liga e desliga sozinho (R1). Todos desligados por padrão.
    A imagem é obrigatória quando habilitar = true e é fixada pela release (nada de latest).
    Não entram LibreOffice, Collabora nem OnlyOffice (R5).
  EOT
  type = map(object({
    habilitar  = optional(bool, false)
    imagem     = optional(string)
    memoria_mb = optional(number, 512)
    env        = optional(map(string), {})
  }))
  default = {}

  validation {
    condition = alltrue([
      for k in keys(var.servicos) : contains(["email", "arquivos", "video", "chat"], k)
    ])
    error_message = "serviços aceitos: email, arquivos, video, chat."
  }

  validation {
    condition = alltrue([
      for k, s in var.servicos :
      !s.habilitar || (s.imagem != null && !can(regex("(?i)libreoffice|collabora|onlyoffice", s.imagem)))
    ])
    error_message = "serviço habilitado exige imagem, e o Workspace não usa LibreOffice, Collabora nem OnlyOffice."
  }
}
