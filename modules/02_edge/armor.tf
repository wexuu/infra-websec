resource "google_compute_security_policy" "this" {
  name   = "ws-shared-armor"
  labels = { env = "shared", component = "armor" }

  dynamic "rule" {
    for_each = chunklist(var.allowed_ranges, 10)
    content {
      priority    = 1000 + rule.key
      action      = "allow"
      description = "Cloudflare ranges ${rule.key + 1}"
      match {
        versioned_expr = "SRC_IPS_V1"
        config {
          src_ip_ranges = rule.value
        }
      }
    }
  }

  rule {
    priority    = 2147483647
    action      = "deny(403)"
    description = "Default deny"
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
  }
}
