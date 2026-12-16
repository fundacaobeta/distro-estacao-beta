# Contrato de entrada: ver CONTRATO-TFVARS.md e tfvars.schema.json.
# Os campos seguem o tenant.yaml (config/esquema/tenant.v1.schema.yaml).
# Aqui só entram valores não secretos. Segredos são sempre referências (sops://...).

variable "tenant" {
  description = "Subconjunto do tenant.yaml, conforme o contrato beta.tfvars/v1."
  type = object({
    esquema_tfvars = optional(string, "beta.tfvars/v1")
    orgao          = string
    ibge           = optional(string)
    esfera         = optional(string, "municipal")
    uf             = optional(string)
    porte          = string
    topologia      = optional(string, "hibrida")
    dominio        = string
    nucleo         = optional(object({ versao = string, canal = optional(string, "piloto") }))

    identidade = object({
      contrato = optional(string, "beta.identidade/v1")
      realm    = string
      maquina = object({
        provedor       = string
        dominio        = string
        kerberos_realm = string
        login_nuvem    = optional(string, "nenhum")
        replicas       = optional(number, 1)
      })
      aplicacao = optional(object({
        keycloak = optional(bool, true)
        provedores = optional(list(object({
          tipo        = string
          ref         = optional(string)
          tenant_id   = optional(string)
          segredo_ref = optional(string)
        })), [])
        govbr = optional(object({
          habilitar   = optional(bool, false)
          cliente_por = optional(string, "tenant")
        }), {})
      }), {})
      mfa = optional(object({
        aplicacao   = optional(list(string), ["totp"])
        exigir_para = optional(list(string), [])
      }), {})
      mapeamento_grupos  = optional(map(list(string)), {})
      cache_offline_dias = optional(number, 14)
    })

    secretarias = optional(map(object({
      grupo  = string
      perfil = optional(string)
    })), {})

    apps = optional(list(string), [])

    servicos_base = optional(object({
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
    }), {})

    dns = optional(object({
      filtro              = optional(string, "blocky")
      upstream_dot        = optional(list(string), ["9.9.9.9@853#dns.quad9.net"])
      listas_bloqueio     = optional(list(object({ nome = string, url = string })), [])
      dominios_bloqueados = optional(list(string), [])
      dominios_permitidos = optional(list(string), [])
    }), {})

    backup = optional(object({
      habilitado    = optional(bool, true)
      destino       = optional(string)
      retencao_dias = optional(number, 30)
      segredo_ref   = optional(string)
    }), {})

    cloudflare = optional(object({
      workers = optional(list(string), [])
      access  = optional(bool, false)
    }), {})
  })

  validation {
    condition     = contains(["P", "M", "G"], var.tenant.porte)
    error_message = "porte deve ser P, M ou G."
  }

  validation {
    condition     = can(regex("^beta-[a-z0-9][a-z0-9-]*$", var.tenant.identidade.realm))
    error_message = "identidade.realm deve seguir beta-<ibge> ou beta-<slug-do-orgao> (contrato beta.identidade/v1, 3.1)."
  }

  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$", var.tenant.dominio))
    error_message = "dominio deve estar em minúsculas e sem barra, esquema ou porta."
  }

  validation {
    condition = contains(
      ["ucs", "samba-ad", "freeipa", "openldap", "ad-existente"],
      var.tenant.identidade.maquina.provedor
    )
    error_message = "identidade.maquina.provedor deve ser ucs, samba-ad, freeipa, openldap ou ad-existente."
  }

  validation {
    condition = alltrue([
      for g in var.tenant.identidade.mfa.exigir_para : can(regex("^(beta|org)-[a-z0-9-]+$", g))
    ])
    error_message = "mfa.exigir_para só aceita grupos beta-* ou org-* (contrato 3.6)."
  }

  validation {
    condition = alltrue([
      for s in values(var.tenant.secretarias) : can(regex("^sec-[a-z0-9-]+$", s.grupo))
    ])
    error_message = "o grupo de cada secretaria deve ser sec-<slug>."
  }

  validation {
    condition = alltrue([
      for p in var.tenant.identidade.aplicacao.provedores :
      p.segredo_ref == null || can(regex("^sops://", p.segredo_ref))
    ])
    error_message = "segredo_ref deve ser uma referência sops://, nunca o valor do segredo."
  }

  validation {
    condition = alltrue([
      for p in var.tenant.identidade.aplicacao.provedores :
      contains(["ldap", "entra", "google"], p.tipo)
    ])
    error_message = "tipo de provedor deve ser ldap, entra ou google (gov.br usa aplicacao.govbr)."
  }
}
