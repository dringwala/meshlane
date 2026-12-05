variable "domain" {
  description = "Domain slug, or \"governance\" / \"platform\" for central accounts."
  type        = string

  validation {
    condition     = length(var.domain) <= 20 && can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.domain))
    error_message = "domain must be a slug of at most 20 characters (docs/reference/naming-and-tagging.md)."
  }
}

variable "product" {
  description = "Product slug, or \"shared\" for resources not owned by one product."
  type        = string
  default     = "shared"

  validation {
    condition     = length(var.product) <= 20 && can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.product))
    error_message = "product must be a slug of at most 20 characters."
  }
}

variable "cost_center" {
  type = string

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$", var.cost_center))
    error_message = "cost_center must match ^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$."
  }
}

variable "environment" {
  type = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod (ADR 014)."
  }
}

variable "repository" {
  description = "Optional <owner>/<repo> that manages the resources."
  type        = string
  default     = null
}
