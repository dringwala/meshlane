variable "org" {
  type = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,5}$", var.org))
    error_message = "org must be 2-6 lowercase letters or digits, starting with a letter."
  }
}

variable "domain" {
  type = string

  validation {
    condition = (
      length(var.domain) <= 20 &&
      can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.domain)) &&
      !contains(["governance", "platform"], var.domain)
    )
    error_message = "domain must be a slug of at most 20 characters, and not a reserved name."
  }
}

variable "environment" {
  type = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod (ADR 014)."
  }
}

variable "platform_account_id" {
  description = "Shared platform account of the same environment."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.platform_account_id))
    error_message = "platform_account_id must be 12 digits."
  }
}

variable "lake_admin_role_arns" {
  description = "Platform-controlled IAM roles that administer Lake Formation, including the one running Terraform. Name it <org>-shared-admin to match the example service control policy."
  type        = list(string)

  validation {
    condition     = length(var.lake_admin_role_arns) > 0 && alltrue([for a in var.lake_admin_role_arns : can(regex("^arn:[a-z-]+:iam::[0-9]{12}:role/.+$", a))])
    error_message = "lake_admin_role_arns must be a non-empty list of IAM role ARNs."
  }
}

variable "products" {
  description = "Product slugs that deploy into this domain."
  type        = set(string)
  default     = []

  validation {
    condition = alltrue([
      for p in var.products :
      length(p) <= 20 && can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", p)) && p != "shared"
    ])
    error_message = "Each product must be a slug of at most 20 characters, and not \"shared\"."
  }
}

variable "product_deploy_policy_arns" {
  description = "IAM policies attached to every product deploy role."
  type        = set(string)
  default     = []
}

variable "product_permissions_boundary_arn" {
  type    = string
  default = null
}

variable "manage_catalog_resource_policy" {
  description = "Create the Glue resource policy RAM needs. Set false if the account already has one you manage, and add the statement to it."
  type        = bool
  default     = true
}

variable "athena_results_retention_days" {
  type    = number
  default = 7
}
