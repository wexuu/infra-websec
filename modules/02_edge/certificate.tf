resource "google_certificate_manager_dns_authorization" "this" {
  for_each = var.backends

  name   = "ws-${each.key}-dns-auth"
  domain = each.value.host
  labels = { env = each.key, component = "certificate" }
}

resource "google_certificate_manager_certificate" "this" {
  name   = "ws-shared-cert"
  labels = { env = "shared", component = "certificate" }

  managed {
    domains            = [for b in var.backends : b.host]
    dns_authorizations = [for a in google_certificate_manager_dns_authorization.this : a.id]
  }
}

resource "google_certificate_manager_certificate_map" "this" {
  name   = "ws-shared-cert-map"
  labels = { env = "shared", component = "certificate" }
}

resource "google_certificate_manager_certificate_map_entry" "this" {
  name         = "ws-shared-cert-entry"
  map          = google_certificate_manager_certificate_map.this.name
  certificates = [google_certificate_manager_certificate.this.id]
  matcher      = "PRIMARY"
  labels       = { env = "shared", component = "certificate" }
}
