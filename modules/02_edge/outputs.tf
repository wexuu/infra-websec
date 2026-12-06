output "ip" {
  value = google_compute_global_address.lb.address
}

output "certificate" {
  value = google_certificate_manager_certificate.this.name
}

output "dns_authorizations" {
  value = {
    for env, a in google_certificate_manager_dns_authorization.this : env => {
      type  = a.dns_resource_record[0].type
      name  = a.dns_resource_record[0].name
      value = a.dns_resource_record[0].data
    }
  }
}
