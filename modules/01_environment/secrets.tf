locals {
  accounts = {
    run     = "ws-${var.env}-run@${var.project_id}.iam.gserviceaccount.com"
    migrate = "ws-${var.env}-migrate@${var.project_id}.iam.gserviceaccount.com"
  }

  secret_readers = {
    db-owner-password = ["migrate"]
    db-app-password   = ["run", "migrate"]
    secret-key        = ["run"]
    totp-key          = ["run"]
    db-ca             = ["run", "migrate"]
  }

  generated = {
    db-app-password = { length = 32, version = var.secret_versions.db_app }
    secret-key      = { length = 64, version = var.secret_versions.secret_key }
    totp-key        = { length = 64, version = var.secret_versions.totp_key }
  }
}

ephemeral "random_password" "db_owner" {
  length  = 32
  special = false
}

ephemeral "random_password" "generated" {
  for_each = local.generated

  length  = each.value.length
  special = false
}

resource "google_secret_manager_secret" "this" {
  for_each = local.secret_readers

  secret_id = "ws-${var.env}-${each.key}"
  labels    = { env = var.env, component = "secrets" }

  replication {
    auto {}
  }
}

resource "google_secret_manager_secret_version" "generated" {
  for_each = local.generated

  secret                 = google_secret_manager_secret.this[each.key].id
  secret_data_wo         = ephemeral.random_password.generated[each.key].result
  secret_data_wo_version = tostring(each.value.version)

  lifecycle {
    create_before_destroy = true
  }
}

# Same ephemeral value as google_sql_user.owner; re-written whenever that user is re-created.
resource "google_secret_manager_secret_version" "db_owner" {
  secret                 = google_secret_manager_secret.this["db-owner-password"].id
  secret_data_wo         = ephemeral.random_password.db_owner.result
  secret_data_wo_version = tostring(var.secret_versions.db_owner)

  lifecycle {
    create_before_destroy = true
    replace_triggered_by  = [google_sql_user.owner.id]
  }
}

resource "google_secret_manager_secret_version" "db_ca" {
  secret                 = google_secret_manager_secret.this["db-ca"].id
  secret_data_wo         = google_sql_database_instance.this.server_ca_cert[0].cert
  secret_data_wo_version = "1"

  lifecycle {
    create_before_destroy = true
    replace_triggered_by  = [google_sql_database_instance.this.server_ca_cert]
  }
}

resource "google_secret_manager_secret_iam_member" "reader" {
  for_each = merge([
    for secret, readers in local.secret_readers : {
      for reader in readers : "${secret}/${reader}" => { secret = secret, reader = reader }
    }
  ]...)

  secret_id = google_secret_manager_secret.this[each.value.secret].id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${local.accounts[each.value.reader]}"
}
