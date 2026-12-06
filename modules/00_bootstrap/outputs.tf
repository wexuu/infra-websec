output "project_id" {
  value = var.project_id
}

output "region" {
  value = local.region
}

output "state_bucket" {
  value = google_storage_bucket.state.name
}

output "docker_repository" {
  value = "${local.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.docker.repository_id}"
}

output "workload_identity_providers" {
  value = { for k, p in google_iam_workload_identity_pool_provider.github : k => p.name }
}

output "service_accounts" {
  value = { for k, sa in google_service_account.pipeline : k => sa.email }
}

output "alert_channel" {
  value = google_monitoring_notification_channel.email.name
}
