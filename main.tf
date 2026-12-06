terraform {
  required_version = ">= 1.11, < 2.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }

  # bucket is passed at init: -backend-config="bucket=ws-shared-tfstate-<project_id>"
  backend "gcs" {
    prefix = "root"
  }
}

provider "google" {
  project        = var.project_id
  region         = local.region
  default_labels = local.labels
}

locals {
  region = "europe-central2"

  labels = {
    app        = "websec"
    managed-by = "terraform"
  }

  environments = {
    stg = {
      name          = "staging"
      host          = "forum-staging.cloudwarden.pl"
      min_instances = 0
      max_instances = 1
      secret_versions = {
        db_owner   = 1
        db_app     = 1
        secret_key = 1
        totp_key   = 1
      }
    }
    prod = {
      name          = "production"
      host          = "forum-prod.cloudwarden.pl"
      min_instances = 0
      max_instances = 2
      secret_versions = {
        db_owner   = 1
        db_app     = 1
        secret_key = 1
        totp_key   = 1
      }
    }
  }

  network                = "projects/${var.project_id}/global/networks/ws-shared-vpc"
  subnet                 = "projects/${var.project_id}/regions/${local.region}/subnetworks/ws-shared-subnet"
  placeholder_image      = "us-docker.pkg.dev/cloudrun/container/hello"
  failed_login_threshold = 5

  # https://www.cloudflare.com/ips/ as of 2026-12-06
  cloudflare_ranges = [
    "173.245.48.0/20",
    "103.21.244.0/22",
    "103.22.200.0/22",
    "103.31.4.0/22",
    "141.101.64.0/18",
    "108.162.192.0/18",
    "190.93.240.0/20",
    "188.114.96.0/20",
    "197.234.240.0/22",
    "198.41.128.0/17",
    "162.158.0.0/15",
    "104.16.0.0/13",
    "104.24.0.0/14",
    "172.64.0.0/13",
    "131.0.72.0/22",
    "2400:cb00::/32",
    "2606:4700::/32",
    "2803:f800::/32",
    "2405:b500::/32",
    "2405:8100::/32",
    "2a06:98c0::/29",
    "2c0f:f248::/32",
  ]
}

module "environment" {
  source   = "./modules/01_environment"
  for_each = local.environments

  env               = each.key
  name              = each.value.name
  host              = each.value.host
  min_instances     = each.value.min_instances
  max_instances     = each.value.max_instances
  secret_versions   = each.value.secret_versions
  project_id        = var.project_id
  region            = local.region
  network           = local.network
  subnet            = local.subnet
  placeholder_image = local.placeholder_image
  labels            = local.labels
}

module "edge" {
  source = "./modules/02_edge"

  region         = local.region
  default_env    = "prod"
  allowed_ranges = local.cloudflare_ranges
  backends = {
    for env, cfg in local.environments : env => {
      host    = cfg.host
      service = module.environment[env].service
    }
  }
}

module "monitoring" {
  source = "./modules/03_monitoring"

  alert_channel          = var.alert_channel
  failed_login_threshold = local.failed_login_threshold
  labels                 = local.labels
}
