variable "config" {
  description = "One environment's foundation configuration, in the form of platform/foundation/roots/example.tfvars.json."
  type = object({
    org                       = string
    environment               = string
    region                    = string
    foundation_subject_prefix = optional(string)

    platform = object({
      account_id  = string
      cost_center = string
    })

    governance = object({
      account_id     = string
      cost_center    = string
      subject_prefix = optional(string)
    })

    domains = optional(map(object({
      account_id  = string
      cost_center = string
      products = optional(map(object({
        subject_prefix = string
      })), {})
    })), {})
  })

  validation {
    condition = alltrue([
      for id in concat(
        [var.config.platform.account_id, var.config.governance.account_id],
        [for d in values(var.config.domains) : d.account_id],
      ) : can(regex("^[0-9]{12}$", id))
    ])
    error_message = "Every account_id must be 12 digits."
  }

  # Each account holds one baseline: two domains in one account would share
  # one set of Lake Formation settings (ADR 014, ADR 017).
  validation {
    condition = length(distinct(concat(
      [var.config.platform.account_id, var.config.governance.account_id],
      [for d in values(var.config.domains) : d.account_id],
    ))) == 2 + length(var.config.domains)
    error_message = "The platform, governance and each domain need an account of their own."
  }
}

variable "domain" {
  description = "The domain to select, for the domain root. Null in the other roots."
  type        = string
  default     = null

  validation {
    condition     = var.domain == null || contains(keys(var.config.domains), coalesce(var.domain, "-"))
    error_message = "domain is not in config.domains."
  }
}
