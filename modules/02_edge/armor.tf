# Disabled: Cloud Armor quota is 0 on the trial account. Uncomment here and in lb.tf to enable.
# # First match wins: deny rules (100-299) must stay before the allow rules (1000+).
# resource "google_compute_security_policy" "this" {
#   name   = "ws-shared-armor"
#   labels = { env = "shared", component = "armor" }
#
#   rule {
#     priority    = 100
#     action      = "deny(403)"
#     description = "Block /.git and /.env"
#     match {
#       expr {
#         # Decode before lowercasing: /.%47it decodes to /.Git.
#         expression = "request.path.urlDecode().lower().contains('/.git') || request.path.urlDecode().lower().contains('/.env')"
#       }
#     }
#   }
#
#   rule {
#     priority    = 200
#     action      = "deny(403)"
#     description = "SQL injection"
#     match {
#       expr {
#         expression = "evaluatePreconfiguredWaf('sqli-v422-stable', {'sensitivity': 1})"
#       }
#     }
#   }
#
#   rule {
#     priority    = 210
#     action      = "deny(403)"
#     description = "Cross-site scripting"
#     match {
#       expr {
#         expression = "evaluatePreconfiguredWaf('xss-v422-stable', {'sensitivity': 1})"
#       }
#     }
#   }
#
#   dynamic "rule" {
#     for_each = chunklist(var.allowed_ranges, 10)
#     content {
#       priority    = 1000 + rule.key
#       action      = "allow"
#       description = "Cloudflare ranges ${rule.key + 1}"
#       match {
#         versioned_expr = "SRC_IPS_V1"
#         config {
#           src_ip_ranges = rule.value
#         }
#       }
#     }
#   }
#
#   rule {
#     priority    = 2147483647
#     action      = "deny(403)"
#     description = "Default deny"
#     match {
#       versioned_expr = "SRC_IPS_V1"
#       config {
#         src_ip_ranges = ["*"]
#       }
#     }
#   }
# }
