locals {
  ca_dir   = "/secrets/db-ca"
  ca_file  = "server-ca.pem"
  deployer = "serviceAccount:ws-${var.env}-deployer@${var.project_id}.iam.gserviceaccount.com"

  db_env = {
    APP_ENV       = var.name
    PGHOST        = google_sql_database_instance.this.private_ip_address
    PGPORT        = "5432"
    PGDATABASE    = google_sql_database.forum.name
    PGSSLMODE     = "verify-ca"
    PGSSLROOTCERT = "${local.ca_dir}/${local.ca_file}"
  }

  run_env = merge(local.db_env, {
    PGUSER              = "forum_app"
    APP_HOST            = var.host
    BEHIND_CLOUDFLARE   = "1"
    FORWARDED_ALLOW_IPS = "*"
  })

  migrate_env = merge(local.db_env, {
    PGUSER      = google_sql_user.owner.name
    APP_DB_USER = "forum_app"
  })

  run_secrets = {
    PGPASSWORD          = "db-app-password"
    SECRET_KEY          = "secret-key"
    TOTP_ENCRYPTION_KEY = "totp-key"
  }

  migrate_secrets = {
    PGPASSWORD      = "db-owner-password"
    APP_DB_PASSWORD = "db-app-password"
  }
}

resource "google_cloud_run_v2_service" "app" {
  name                 = "ws-${var.env}-run"
  location             = var.region
  ingress              = "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER"
  default_uri_disabled = true
  invoker_iam_disabled = true
  deletion_protection  = false
  labels               = { env = var.env, component = "run" }

  template {
    service_account = local.accounts.run

    scaling {
      min_instance_count = var.min_instances
      max_instance_count = var.max_instances
    }

    vpc_access {
      network_interfaces {
        network    = var.network
        subnetwork = var.subnet
      }
      egress = "PRIVATE_RANGES_ONLY"
    }

    containers {
      image = var.placeholder_image

      ports {
        container_port = 8080
      }

      resources {
        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
        cpu_idle          = true
        startup_cpu_boost = true
      }

      dynamic "env" {
        for_each = local.run_env
        content {
          name  = env.key
          value = env.value
        }
      }

      dynamic "env" {
        for_each = local.run_secrets
        content {
          name = env.key
          value_source {
            secret_key_ref {
              secret  = google_secret_manager_secret.this[env.value].secret_id
              version = "latest"
            }
          }
        }
      }

      volume_mounts {
        name       = "db-ca"
        mount_path = local.ca_dir
      }
    }

    volumes {
      name = "db-ca"
      secret {
        secret = google_secret_manager_secret.this["db-ca"].secret_id
        items {
          version = "latest"
          path    = local.ca_file
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [
      template[0].containers[0].image,
      client,
      client_version,
    ]
  }

  depends_on = [
    google_secret_manager_secret_version.generated,
    google_secret_manager_secret_version.db_ca,
    google_secret_manager_secret_iam_member.reader,
  ]
}

resource "google_cloud_run_v2_job" "migrate" {
  name                = "ws-${var.env}-migrate"
  location            = var.region
  deletion_protection = false
  labels              = { env = var.env, component = "job" }

  template {
    task_count = 1

    template {
      service_account = local.accounts.migrate
      max_retries     = 0
      timeout         = "600s"

      vpc_access {
        network_interfaces {
          network    = var.network
          subnetwork = var.subnet
        }
        egress = "PRIVATE_RANGES_ONLY"
      }

      containers {
        image   = var.placeholder_image
        command = ["python", "-m", "app.manage"]
        args    = ["migrate"]

        resources {
          limits = {
            cpu    = "1"
            memory = "512Mi"
          }
        }

        dynamic "env" {
          for_each = local.migrate_env
          content {
            name  = env.key
            value = env.value
          }
        }

        dynamic "env" {
          for_each = local.migrate_secrets
          content {
            name = env.key
            value_source {
              secret_key_ref {
                secret  = google_secret_manager_secret.this[env.value].secret_id
                version = "latest"
              }
            }
          }
        }

        volume_mounts {
          name       = "db-ca"
          mount_path = local.ca_dir
        }
      }

      volumes {
        name = "db-ca"
        secret {
          secret = google_secret_manager_secret.this["db-ca"].secret_id
          items {
            version = "latest"
            path    = local.ca_file
          }
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [
      template[0].template[0].containers[0].image,
      client,
      client_version,
    ]
  }

  depends_on = [
    google_secret_manager_secret_version.generated,
    google_secret_manager_secret_version.db_owner,
    google_secret_manager_secret_version.db_ca,
    google_secret_manager_secret_iam_member.reader,
  ]
}

resource "google_cloud_run_v2_service_iam_member" "deployer" {
  name     = google_cloud_run_v2_service.app.name
  location = var.region
  role     = "roles/run.developer"
  member   = local.deployer
}

resource "google_cloud_run_v2_job_iam_member" "deployer" {
  name     = google_cloud_run_v2_job.migrate.name
  location = var.region
  role     = "roles/run.developer"
  member   = local.deployer
}
