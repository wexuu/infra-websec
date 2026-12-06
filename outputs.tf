output "load_balancer_ip" {
  value = module.edge.ip
}

output "dns_records" {
  description = "Records to create by hand in Cloudflare."
  value = concat(
    [for env, cfg in local.environments : { type = "A", name = cfg.host, value = module.edge.ip, proxied = true }],
    [for env, r in module.edge.dns_authorizations : { type = r.type, name = r.name, value = r.value, proxied = false }],
  )
}

output "certificate" {
  value = module.edge.certificate
}

output "services" {
  value = { for env, m in module.environment : env => m.service }
}

output "jobs" {
  value = { for env, m in module.environment : env => m.job }
}

output "database_instances" {
  value = { for env, m in module.environment : env => m.database_instance }
}

output "urls" {
  value = { for env, cfg in local.environments : env => "https://${cfg.host}" }
}
