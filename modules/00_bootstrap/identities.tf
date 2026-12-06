resource "google_service_account" "runtime" {
  for_each = toset(local.runtime_accounts)

  account_id   = "ws-${each.key}"
  display_name = "ws-${each.key}"

  depends_on = [google_project_service.api]
}

resource "google_service_account" "pipeline" {
  for_each = local.pipeline_accounts

  account_id   = "ws-${each.key}"
  display_name = "ws-${each.key}"

  depends_on = [google_project_service.api]
}

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "ws-shared-github"
  display_name              = "ws-shared-github"

  depends_on = [google_project_service.api]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  for_each = local.provider_conditions

  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = each.key
  display_name                       = each.key
  attribute_condition                = each.value

  attribute_mapping = {
    "google.subject"          = "assertion.sub"
    "attribute.repository_id" = "assertion.repository_id"
    "attribute.environment"   = "assertion.environment"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

# The two providers admit disjoint environment names, so the environment alone identifies the repository.
resource "google_service_account_iam_member" "wif" {
  for_each = merge([
    for account, cfg in local.pipeline_accounts : {
      for env in cfg.environments : "${account}/${env}" => { account = account, env = env }
    }
  ]...)

  service_account_id = google_service_account.pipeline[each.value.account].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.environment/${each.value.env}"
}

# Refreshes the log metric and alert policy without access to log entries or notification channels.
resource "google_project_iam_custom_role" "monitoring_reader" {
  role_id     = "wsSharedMonitoringReader"
  title       = "ws-shared-monitoring-reader"
  permissions = ["logging.logMetrics.get", "monitoring.alertPolicies.get"]

  depends_on = [google_project_service.api]
}

resource "google_project_iam_member" "pipeline" {
  for_each = merge([
    for account, cfg in local.pipeline_accounts : {
      for role in cfg.project_roles : "${account}/${role}" => { account = account, role = role }
    }
  ]...)

  project = var.project_id
  role    = each.value.role
  member  = google_service_account.pipeline[each.value.account].member

  depends_on = [google_project_iam_custom_role.monitoring_reader]
}

resource "google_service_account_iam_member" "act_as" {
  for_each = merge([
    for account, cfg in local.pipeline_accounts : {
      for target in cfg.acts_as : "${account}/${target}" => { account = account, target = target }
    }
  ]...)

  service_account_id = google_service_account.runtime[each.value.target].name
  role               = "roles/iam.serviceAccountUser"
  member             = google_service_account.pipeline[each.value.account].member
}

resource "google_artifact_registry_repository_iam_member" "pipeline" {
  for_each = { for account, cfg in local.pipeline_accounts : account => cfg.registry if cfg.registry != null }

  location   = google_artifact_registry_repository.docker.location
  repository = google_artifact_registry_repository.docker.name
  role       = each.value
  member     = google_service_account.pipeline[each.key].member
}

resource "google_storage_bucket_iam_member" "state" {
  for_each = {
    shared-terraform = "roles/storage.objectAdmin"
    shared-planner   = "roles/storage.objectViewer"
  }

  bucket = google_storage_bucket.state.name
  role   = each.value
  member = google_service_account.pipeline[each.key].member
}
