resource "google_compute_network" "vpc" {
  name                    = "ws-shared-vpc"
  auto_create_subnetworks = false

  depends_on = [google_project_service.api]
}

resource "google_compute_subnetwork" "run" {
  name          = "ws-shared-subnet"
  region        = local.region
  network       = google_compute_network.vpc.id
  ip_cidr_range = local.network.subnet_cidr

  private_ip_google_access = true
}

resource "google_compute_firewall" "deny_ingress" {
  name      = "ws-shared-deny-ingress"
  network   = google_compute_network.vpc.id
  direction = "INGRESS"
  priority  = 65534

  deny {
    protocol = "all"
  }

  source_ranges = ["0.0.0.0/0"]
}

resource "google_compute_global_address" "sql_range" {
  name          = "ws-shared-sql-range"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  address       = local.network.sql_range
  prefix_length = local.network.sql_range_prefix
  network       = google_compute_network.vpc.id
  labels        = { component = "network" }
}

resource "google_service_networking_connection" "sql" {
  network                 = google_compute_network.vpc.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.sql_range.name]
}
