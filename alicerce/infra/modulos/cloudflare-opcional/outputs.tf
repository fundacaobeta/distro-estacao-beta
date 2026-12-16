output "workers" {
  value = sort(keys(cloudflare_workers_script.worker))
}

output "paineis_access" {
  value = sort(keys(cloudflare_zero_trust_access_application.painel))
}
