variable "env" {
  description = "Short environment token used in names and labels (stg, prod)."
  type        = string
}

variable "name" {
  description = "Long environment name passed to the app as APP_ENV (staging, production)."
  type        = string
}

variable "host" {
  type = string
}

variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "network" {
  description = "Self link of the VPC created by the bootstrap."
  type        = string
}

variable "subnet" {
  type = string
}

variable "min_instances" {
  type = number
}

variable "max_instances" {
  type = number
}

variable "secret_versions" {
  description = "Bump a number to generate and write a new value."
  type = object({
    db_owner   = number
    db_app     = number
    secret_key = number
    totp_key   = number
  })
}

variable "placeholder_image" {
  type = string
}

variable "labels" {
  description = "Base labels for resources that do not receive the provider default labels."
  type        = map(string)
}
