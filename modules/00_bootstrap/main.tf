terraform {
  required_version = ">= 1.11, < 2.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
  }
}

provider "google" {
  project               = var.project_id
  region                = local.region
  billing_project       = var.project_id
  user_project_override = true
  default_labels        = local.labels
}

resource "google_project_service" "api" {
  for_each = toset(local.apis)

  service            = each.value
  disable_on_destroy = false
}

resource "google_storage_bucket" "state" {
  name     = "ws-shared-tfstate-${var.project_id}"
  location = local.region
  labels   = { component = "state" }

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    condition {
      num_newer_versions = 10
    }
    action {
      type = "Delete"
    }
  }

  lifecycle {
    prevent_destroy = true
  }

  depends_on = [google_project_service.api]
}

resource "google_artifact_registry_repository" "docker" {
  repository_id = "ws-shared-docker"
  location      = local.region
  format        = "DOCKER"
  labels        = { component = "registry" }

  docker_config {
    immutable_tags = true
  }

  cleanup_policy_dry_run = false

  # Tagged versions are protected by immutable tags; this only removes untagged leftovers.
  cleanup_policies {
    id     = "delete-untagged"
    action = "DELETE"
    condition {
      tag_state  = "UNTAGGED"
      older_than = "7d"
    }
  }

  depends_on = [google_project_service.api]
}
