# Cloudflare só para Workers e Access (ADR servidores/cloudflare-somente-workers-e-access).
# Opcional: com as duas variáveis vazias não cria nada. DNS, Tunnel e WAF ficam de fora de propósito.

resource "cloudflare_workers_script" "worker" {
  for_each = var.workers

  account_id         = var.conta_id
  script_name        = each.key
  content_file       = each.value.arquivo
  content_sha256     = filesha256(each.value.arquivo)
  main_module        = "worker.js"
  compatibility_date = each.value.data_compatibilidade

  lifecycle {
    precondition {
      condition     = var.conta_id != null
      error_message = "workers exigem conta_id."
    }
  }
}

resource "cloudflare_zero_trust_access_policy" "painel" {
  for_each = var.access

  account_id = var.conta_id
  name       = "beta-${each.key}"
  decision   = "allow"
  include = [
    for d in each.value.dominios_email : { email_domain = { domain = d } }
  ]

  lifecycle {
    precondition {
      condition     = var.conta_id != null && var.acesso_alternativo_vpn
      error_message = "o Access exige conta_id e acesso_alternativo_vpn = true (ADR: cada painel tem outro acesso pela VPN)."
    }
  }
}

resource "cloudflare_zero_trust_access_application" "painel" {
  for_each = var.access

  account_id       = var.conta_id
  name             = "beta-${each.key}"
  type             = "self_hosted"
  domain           = each.value.dominio
  session_duration = each.value.duracao_sessao
  policies = [
    { id = cloudflare_zero_trust_access_policy.painel[each.key].id, precedence = 1 }
  ]
}
