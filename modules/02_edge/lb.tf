resource "google_compute_global_address" "lb" {
  name   = "ws-shared-lb-ip"
  labels = { env = "shared", component = "lb" }
}

resource "google_compute_region_network_endpoint_group" "app" {
  for_each = var.backends

  name                  = "ws-${each.key}-neg"
  region                = var.region
  network_endpoint_type = "SERVERLESS"

  cloud_run {
    service = each.value.service
  }
}

resource "google_compute_backend_service" "app" {
  for_each = var.backends

  name                  = "ws-${each.key}-backend"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  # security_policy       = google_compute_security_policy.this.id

  backend {
    group = google_compute_region_network_endpoint_group.app[each.key].id
  }

  log_config {
    enable      = true
    sample_rate = 1.0
  }
}

resource "google_compute_url_map" "https" {
  name = "ws-shared-lb"

  default_url_redirect {
    host_redirect          = var.backends[var.default_env].host
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = true
  }

  dynamic "host_rule" {
    for_each = var.backends
    content {
      hosts        = [host_rule.value.host]
      path_matcher = host_rule.key
    }
  }

  dynamic "path_matcher" {
    for_each = var.backends
    content {
      name            = path_matcher.key
      default_service = google_compute_backend_service.app[path_matcher.key].id
    }
  }
}

resource "google_compute_ssl_policy" "tls" {
  name            = "ws-shared-tls"
  profile         = "MODERN"
  min_tls_version = "TLS_1_2"
}

resource "google_compute_target_https_proxy" "https" {
  name            = "ws-shared-lb-https"
  url_map         = google_compute_url_map.https.id
  certificate_map = "//certificatemanager.googleapis.com/${google_certificate_manager_certificate_map.this.id}"
  ssl_policy      = google_compute_ssl_policy.tls.id
}

resource "google_compute_global_forwarding_rule" "https" {
  name                  = "ws-shared-lb-https"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_address            = google_compute_global_address.lb.id
  port_range            = "443"
  target                = google_compute_target_https_proxy.https.id
  labels                = { env = "shared", component = "lb" }
}

resource "google_compute_url_map" "http" {
  name = "ws-shared-lb-redirect"

  default_url_redirect {
    https_redirect         = true
    redirect_response_code = "MOVED_PERMANENTLY_DEFAULT"
    strip_query            = false
  }
}

resource "google_compute_target_http_proxy" "http" {
  name    = "ws-shared-lb-http"
  url_map = google_compute_url_map.http.id
}

resource "google_compute_global_forwarding_rule" "http" {
  name                  = "ws-shared-lb-http"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  ip_address            = google_compute_global_address.lb.id
  port_range            = "80"
  target                = google_compute_target_http_proxy.http.id
  labels                = { env = "shared", component = "lb" }
}
