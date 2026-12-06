locals {
  region          = "europe-central2"
  github_owner_id = "47903842"

  labels = {
    app        = "websec"
    env        = "shared"
    managed-by = "terraform"
  }

  apis = [
    "artifactregistry.googleapis.com",
    "certificatemanager.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "compute.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "run.googleapis.com",
    "secretmanager.googleapis.com",
    "servicenetworking.googleapis.com",
    "serviceusage.googleapis.com",
    "sqladmin.googleapis.com",
    "storage.googleapis.com",
    "sts.googleapis.com",
  ]

  network = {
    subnet_cidr      = "10.10.0.0/22"
    sql_range        = "10.20.0.0"
    sql_range_prefix = 20
  }

  runtime_accounts = ["stg-run", "stg-migrate", "prod-run", "prod-migrate"]

  pipeline_accounts = {
    stg-deployer = {
      environments  = ["staging"]
      project_roles = ["roles/run.viewer"]
      acts_as       = ["stg-run", "stg-migrate"]
      registry      = "roles/artifactregistry.writer"
    }
    prod-deployer = {
      environments  = ["production"]
      project_roles = ["roles/run.viewer"]
      acts_as       = ["prod-run", "prod-migrate"]
      registry      = "roles/artifactregistry.writer"
    }
    shared-planner = {
      environments = ["plan"]
      project_roles = [
        "roles/certificatemanager.viewer",
        "roles/cloudsql.viewer",
        "roles/compute.viewer",
        "roles/run.viewer",
        "roles/secretmanager.viewer",
        "projects/${var.project_id}/roles/wsSharedMonitoringReader",
      ]
      acts_as  = []
      registry = null
    }
    shared-terraform = {
      environments = ["infrastructure", "destroy"]
      project_roles = [
        "roles/certificatemanager.editor",
        "roles/cloudsql.admin",
        "roles/compute.loadBalancerAdmin",
        "roles/compute.networkUser",
        "roles/compute.securityAdmin",
        "roles/logging.configWriter",
        "roles/monitoring.alertPolicyEditor",
        "roles/run.admin",
        "roles/secretmanager.admin",
      ]
      acts_as  = local.runtime_accounts
      registry = "roles/artifactregistry.reader"
    }
  }

  push_or_dispatch = "assertion.event_name in [\"push\", \"workflow_dispatch\"]"

  provider_conditions = {
    github-app   = <<-EOT
      assertion.repository_owner_id == "${local.github_owner_id}" &&
      assertion.repository_id == "${var.github_app_repository_id}" &&
      ${local.push_or_dispatch} && (
        (assertion.environment == "staging" && assertion.ref == "refs/heads/staging") ||
        (assertion.environment == "production" && assertion.ref == "refs/heads/main")
      )
    EOT
    github-infra = <<-EOT
      assertion.repository_owner_id == "${local.github_owner_id}" &&
      assertion.repository_id == "${var.github_infra_repository_id}" && (
        (assertion.environment == "plan" && (
          assertion.event_name == "pull_request" ||
          (${local.push_or_dispatch} && assertion.ref == "refs/heads/main")
        )) ||
        (assertion.environment in ["infrastructure", "destroy"] &&
          ${local.push_or_dispatch} && assertion.ref == "refs/heads/main")
      )
    EOT
  }
}
