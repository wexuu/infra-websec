output "service" {
  value = google_cloud_run_v2_service.app.name
}

output "job" {
  value = google_cloud_run_v2_job.migrate.name
}

output "database_instance" {
  value = google_sql_database_instance.this.name
}
