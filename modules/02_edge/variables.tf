variable "region" {
  type = string
}

variable "backends" {
  description = "Per environment: public host name and Cloud Run service name."
  type = map(object({
    host    = string
    service = string
  }))
}

variable "default_env" {
  description = "Environment whose host receives requests for unknown host names (redirect)."
  type        = string
}

variable "allowed_ranges" {
  description = "Source ranges admitted by Cloud Armor after the WAF rules."
  type        = list(string)
}
