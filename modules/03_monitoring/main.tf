variable "alert_channel" {
  type = string
}

variable "failed_login_threshold" {
  description = "Alert when one service logs more failed logins than this within 5 minutes."
  type        = number
}

variable "labels" {
  type = map(string)
}

locals {
  labels = merge(var.labels, { env = "shared", component = "monitoring" })
}

resource "google_logging_metric" "failed_logins" {
  name   = "ws-shared-failed-logins"
  filter = "resource.type=\"cloud_run_revision\" AND jsonPayload.event=\"login_failed\""

  metric_descriptor {
    metric_kind = "DELTA"
    value_type  = "INT64"
    unit        = "1"

    labels {
      key        = "service_name"
      value_type = "STRING"
    }
  }

  label_extractors = {
    service_name = "EXTRACT(resource.labels.service_name)"
  }
}

resource "google_monitoring_alert_policy" "failed_logins" {
  display_name          = "ws-shared-failed-logins"
  combiner              = "OR"
  notification_channels = [var.alert_channel]
  user_labels           = local.labels

  conditions {
    display_name = "More than ${var.failed_login_threshold} failed logins in 5 minutes"

    condition_threshold {
      filter          = "metric.type=\"logging.googleapis.com/user/${google_logging_metric.failed_logins.name}\" AND resource.type=\"cloud_run_revision\""
      comparison      = "COMPARISON_GT"
      threshold_value = var.failed_login_threshold
      duration        = "0s"

      aggregations {
        alignment_period     = "300s"
        per_series_aligner   = "ALIGN_SUM"
        cross_series_reducer = "REDUCE_SUM"
        group_by_fields      = ["metric.label.service_name"]
      }

      trigger {
        count = 1
      }
    }
  }

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    mime_type = "text/markdown"
    content   = "Many failed logins. Logs Explorer: jsonPayload.event=\"login_failed\"."
  }
}
