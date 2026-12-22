variable "org" {
  type = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]{1,5}$", var.org))
    error_message = "org must be 2-6 lowercase letters or digits, starting with a letter."
  }
}

variable "environment" {
  type = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod (ADR 014)."
  }
}

variable "products" {
  description = "Products that deploy through GitHub Actions. github_subject_prefix is the repository's OIDC subject prefix, from: gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix"
  type = list(object({
    domain                = string
    product               = string
    domain_account_id     = string
    github_subject_prefix = string
  }))
  default = []

  validation {
    condition = alltrue([
      for p in var.products : alltrue([
        for s in [p.domain, p.product] : length(s) <= 20 && can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", s))
      ])
    ])
    error_message = "domain and product must be slugs of at most 20 characters."
  }

  validation {
    condition     = alltrue([for p in var.products : !contains(["governance", "platform"], p.domain) && p.product != "shared"])
    error_message = "products use a reserved domain or product name."
  }

  validation {
    condition     = alltrue([for p in var.products : can(regex("^[0-9]{12}$", p.domain_account_id))])
    error_message = "domain_account_id must be 12 digits."
  }

  # Both formats: repo:owner/name and repo:owner@id/name@id. No wildcards and no
  # trailing claim parts: the module appends the environment itself.
  validation {
    condition     = alltrue([for p in var.products : can(regex("^repo:[A-Za-z0-9_.-]+(@[0-9]+)?/[A-Za-z0-9_.-]+(@[0-9]+)?$", p.github_subject_prefix))])
    error_message = "github_subject_prefix must look like repo:owner/name or repo:owner@123/name@456."
  }

  validation {
    condition     = length(distinct([for p in var.products : "${p.domain}/${p.product}"])) == length(var.products)
    error_message = "Each domain and product pair may appear once."
  }
}

variable "governance_subject_prefix" {
  description = "OIDC subject prefix of the governance repository. Null creates no grants role."
  type        = string
  default     = null

  validation {
    condition     = var.governance_subject_prefix == null || can(regex("^repo:[A-Za-z0-9_.-]+(@[0-9]+)?/[A-Za-z0-9_.-]+(@[0-9]+)?$", var.governance_subject_prefix))
    error_message = "governance_subject_prefix must look like repo:owner/name or repo:owner@123/name@456."
  }
}

variable "domain_account_ids" {
  description = "Domain accounts of this environment that receive grants."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.domain_account_ids : can(regex("^[0-9]{12}$", id))])
    error_message = "domain_account_ids must be 12 digits each."
  }
}

variable "foundation_subject_prefix" {
  description = "OIDC subject prefix of the repository whose pipeline applies these baselines (ADR 018). Null creates no foundation deploy role."
  type        = string
  default     = null

  validation {
    condition     = var.foundation_subject_prefix == null || can(regex("^repo:[A-Za-z0-9_.-]+(@[0-9]+)?/[A-Za-z0-9_.-]+(@[0-9]+)?$", var.foundation_subject_prefix))
    error_message = "foundation_subject_prefix must look like repo:owner/name or repo:owner@123/name@456."
  }
}

variable "foundation_account_ids" {
  description = "Every account of this environment that the foundation pipeline deploys to, this one included."
  type        = set(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.foundation_account_ids : can(regex("^[0-9]{12}$", id))])
    error_message = "foundation_account_ids must be 12 digits each."
  }
}

variable "create_oidc_provider" {
  type    = bool
  default = true
}

variable "existing_oidc_provider_arn" {
  type    = string
  default = null
}
