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

variable "habilitar" {
  type    = bool
  default = true
}

variable "imagem" {
  type    = string
  default = "restic/restic:0.18.0"
}

variable "volumes_origem" {
  description = "Volumes Docker a copiar (somente leitura). A chave é o nome da pasta dentro do backup."
  type        = map(string)
  default     = {}
}

variable "destino" {
  description = "Repositório restic. 'local' usa um volume do tenant. 's3://bucket/prefixo' usa S3 compatível (MinIO, Garage, Ceph)."
  type        = string
  default     = "local"
  validation {
    condition     = var.destino == "local" || can(regex("^s3://[a-z0-9.-]+(/.*)?$", var.destino))
    error_message = "destino deve ser 'local' ou s3://bucket/prefixo."
  }
}

variable "endpoint_s3" {
  description = "Endpoint do S3 compatível quando destino é s3://. Ex.: https://s3.exemplo.gov.br."
  type        = string
  default     = null
  validation {
    condition     = !startswith(var.destino, "s3://") || var.endpoint_s3 != null
    error_message = "destino s3:// exige endpoint_s3."
  }
}

variable "retencao_dias" {
  type    = number
  default = 30
}

variable "intervalo_segundos" {
  description = "Intervalo entre execuções. Produção: 86400. Laboratório: curto."
  type        = number
  default     = 86400
}

variable "segredos" {
  description = "aws-access-key e aws-secret-key para S3. Nunca em tfvars."
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "memoria_mb" {
  type    = number
  default = 256
}
