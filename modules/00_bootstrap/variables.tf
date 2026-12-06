variable "project_id" {
  description = "ID of the dedicated GCP project."
  type        = string
}

variable "github_app_repository_id" {
  description = "Numeric id of wexuu/app-websec (gh api repos/wexuu/app-websec --jq .id)."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.github_app_repository_id))
    error_message = "Must be the numeric repository id."
  }
}

variable "github_infra_repository_id" {
  description = "Numeric id of wexuu/infra-websec (gh api repos/wexuu/infra-websec --jq .id)."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.github_infra_repository_id))
    error_message = "Must be the numeric repository id."
  }
}

variable "alert_email" {
  description = "Receives the failed-login alert. Kept out of the pipeline and its state."
  type        = string
  sensitive   = true
}
