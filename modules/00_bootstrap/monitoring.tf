resource "google_monitoring_notification_channel" "email" {
  display_name = "ws-shared-alerts"
  type         = "email"
  user_labels  = merge(local.labels, { component = "monitoring" })

  labels = {
    email_address = var.alert_email
  }

  depends_on = [google_project_service.api]
}
