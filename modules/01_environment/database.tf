resource "random_id" "sql" {
  byte_length = 2
}

resource "google_sql_database_instance" "this" {
  name                = "ws-${var.env}-sql-${random_id.sql.hex}"
  region              = var.region
  database_version    = "POSTGRES_17"
  deletion_protection = false

  settings {
    edition                     = "ENTERPRISE"
    tier                        = "db-f1-micro"
    availability_type           = "ZONAL"
    disk_type                   = "PD_SSD"
    disk_size                   = 10
    disk_autoresize             = true
    disk_autoresize_limit       = 20
    deletion_protection_enabled = false
    user_labels                 = merge(var.labels, { env = var.env, component = "database" })

    backup_configuration {
      enabled = false
    }

    final_backup_config {
      enabled = false
    }

    ip_configuration {
      ipv4_enabled    = false
      private_network = var.network
      ssl_mode        = "ENCRYPTED_ONLY"
      server_ca_mode  = "GOOGLE_MANAGED_INTERNAL_CA"
    }

    database_flags {
      name  = "log_checkpoints"
      value = "on"
    }

    database_flags {
      name  = "log_connections"
      value = "on"
    }

    database_flags {
      name  = "log_disconnections"
      value = "on"
    }

    database_flags {
      name  = "log_lock_waits"
      value = "on"
    }

    database_flags {
      name  = "log_temp_files"
      value = "0"
    }
  }
}

# ABANDON: roles created by the migration job own objects, so DROP would fail; they go with the instance.
resource "google_sql_database" "forum" {
  name            = "forum"
  instance        = google_sql_database_instance.this.name
  deletion_policy = "ABANDON"
}

resource "google_sql_user" "owner" {
  name                = "forum_owner"
  instance            = google_sql_database_instance.this.name
  password_wo         = ephemeral.random_password.db_owner.result
  password_wo_version = var.secret_versions.db_owner
  deletion_policy     = "ABANDON"
}
